import AppKit
import AVFoundation
import CoreVideo
import MetalKit
import PlayerCore
import OSLog

// Immutable ownership only; the completion handler never reads/writes pixel contents.
private final class FrameLease: @unchecked Sendable {
    let buffer: CVPixelBuffer?
    let texture: CVMetalTexture?
    init(buffer: CVPixelBuffer?, texture: CVMetalTexture?) { self.buffer = buffer; self.texture = texture }
}

@MainActor
final class VideoRenderer: NSObject, MTKViewDelegate {
    private let model: PlayerModel
    private let pipeline: MetalFXPipeline
    private let queue: MTLCommandQueue
    private var cache: CVMetalTextureCache?
    private let inFlight = DispatchSemaphore(value: 1)
    private var pixelBuffer: CVPixelBuffer?
    private var cvTexture: CVMetalTexture?
    private var frameTexture: MTLTexture?
    private var generation = -1
    private var lastGeometry: VideoGeometry?
    private var lastEnabled = false
    private var lastActive = false
    private var lastReason: String?
    private var lastDiagnosticTime: CFTimeInterval = 0
    private var gpuMS: Double?
    private var submitted = 0
    private var skipped = 0
    private var slowFrames = 0
    private var performanceBypass = false
    private var lastFrameTime = CMTime.invalid

    init(model: PlayerModel, device: MTLDevice) throws {
        self.model = model
        pipeline = try MetalFXPipeline(device: device)
        guard let queue = device.makeCommandQueue() else { throw RenderError.unavailable("Metal command queue unavailable") }
        self.queue = queue
        super.init()
        guard CVMetalTextureCacheCreate(nil, nil, device, nil, &cache) == kCVReturnSuccess else {
            throw RenderError.unavailable("Core Video Metal texture cache unavailable")
        }
    }

    func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) { lastGeometry = nil }

    func draw(in view: MTKView) {
        if generation != model.generation {
            generation = model.generation
            pixelBuffer = nil; cvTexture = nil; frameTexture = nil
            lastGeometry = nil; lastFrameTime = .invalid; lastActive = false; lastReason = nil
            performanceBypass = false; slowFrames = 0; submitted = 0; skipped = 0; gpuMS = nil
        }
        guard model.nativeReason == nil else {
            report(view: view, geometry: nil, active: false, reason: model.nativeReason)
            return
        }
        guard let output = model.output, let cache else { return }
        // All allocation/encoding and cached frame state stay on the main actor.
        // The semaphore prevents mutable scaler/texture reuse while a buffer is executing.
        guard inFlight.wait(timeout: .now()) == .success else { skipped += 1; return }
        var committed = false
        defer { if !committed { inFlight.signal() } }
        let itemTime = output.itemTime(forHostTime: CACurrentMediaTime())
        var newFrame = false
        if output.hasNewPixelBuffer(forItemTime: itemTime) {
            var displayTime = CMTime.invalid
            if let buffer = output.copyPixelBuffer(forItemTime: itemTime, itemTimeForDisplay: &displayTime) {
                var image: CVMetalTexture?
                let result = CVMetalTextureCacheCreateTextureFromImage(nil, cache, buffer, nil, .bgra8Unorm,
                    CVPixelBufferGetWidth(buffer), CVPixelBufferGetHeight(buffer), 0, &image)
                guard result == kCVReturnSuccess, let image, let texture = CVMetalTextureGetTexture(image) else {
                    fail("Cannot map AVFoundation frame to Metal (\(result))"); return
                }
                pixelBuffer = buffer; cvTexture = image; frameTexture = texture
                lastFrameTime = displayTime; newFrame = true
            }
        }
        guard let source = frameTexture, let geometry = VideoGeometry.calculate(
            source: CGSize(width: source.width, height: source.height), drawable: view.drawableSize,
            mode: model.aspect, target: model.target, trimVertical: model.trimVertical) else { return }
        let changed = geometry != lastGeometry || model.metalFX != lastEnabled
        guard newFrame || changed else {
            report(view: view, geometry: geometry, active: lastActive,
                   reason: lastReason)
            return
        }
        guard let drawable = view.currentDrawable, let commands = queue.makeCommandBuffer() else { return }
        commands.label = "Video crop → MetalFX → drawable"
        var active = false
        var reason: String?
        var image = source
        var uv = geometry.sourceUV
        if model.metalFX && geometry.benefitsFromUpscaling && !performanceBypass {
            do {
                image = try pipeline.upscale(source: source, geometry: geometry, commandBuffer: commands)
                uv = CGRect(x: 0, y: 0, width: 1, height: 1)
                active = true
            } catch { reason = error.localizedDescription }
        } else if !model.metalFX { reason = "MetalFX disabled" }
        else if performanceBypass { reason = "GPU budget exceeded; conventional scaling" }
        else { reason = "Source already meets/exceeds internal output resolution" }
        do {
            try pipeline.encodeDraw(source: image, destination: drawable.texture, uv: uv,
                                    viewport: geometry.destination, commandBuffer: commands, label: "Compose video at output resolution")
        } catch { fail(error.localizedDescription); return }
        // Retain Core Video wrappers and buffers until the GPU finishes using their IOSurface.
        let lease = FrameLease(buffer: pixelBuffer, texture: cvTexture)
        let semaphore = inFlight
        let frameGeneration = generation
        let frameActive = active
        commands.addCompletedHandler { [weak self] result in
            withExtendedLifetime(lease) {}
            semaphore.signal()
            let milliseconds = result.gpuEndTime > result.gpuStartTime ? (result.gpuEndTime - result.gpuStartTime) * 1000 : nil
            let error = result.error?.localizedDescription
            Task { @MainActor in
                guard let self, self.model.generation == frameGeneration else { return }
                if let error { self.fail("GPU execution failed: \(error)") }
                self.gpuMS = milliseconds
                if frameActive, let milliseconds {
                    let budget = 1000 / Double(max(24, self.model.sourceFPS * self.model.speed))
                    self.slowFrames = milliseconds > budget * 0.85 ? self.slowFrames + 1 : max(0, self.slowFrames - 1)
                    if self.slowFrames >= 30 { self.performanceBypass = true; self.lastGeometry = nil }
                }
            }
        }
        commands.present(drawable)
        commands.commit()
        committed = true
        submitted += 1
        lastGeometry = geometry; lastEnabled = model.metalFX; lastActive = active; lastReason = reason
        report(view: view, geometry: geometry, active: active, reason: reason)
    }

    private func fail(_ reason: String) {
        model.log.error("Renderer fallback: \(reason, privacy: .public)")
        model.rendererFailure = reason
        model.updateNativeReason()
    }

    private func report(view: MTKView, geometry: VideoGeometry?, active: Bool, reason: String?) {
        let now = CACurrentMediaTime()
        guard now - lastDiagnosticTime > 0.5 else { return }
        lastDiagnosticTime = now
        let screen = view.window?.screen
        let displayID = (screen?.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value
        let display = displayID.flatMap { CGDisplayCopyDisplayMode($0) }
        let physical = display.map { "\($0.pixelWidth) × \($0.pixelHeight)" } ?? "Unavailable"
        let source = frameTexture.map { "\($0.width) × \($0.height)" } ?? "\(Int(model.sourceSize.width)) × \(Int(model.sourceSize.height))"
        let input = active ? geometry.map { "\(Int($0.inputSize.width)) × \(Int($0.inputSize.height))" } ?? "—" : "Bypassed"
        let output = active ? geometry.map { "\(Int($0.outputSize.width)) × \(Int($0.outputSize.height))" } ?? "—" : "Bypassed"
        let backend = model.nativeReason == nil ? "AVPlayerItemVideoOutput → Metal" : "AVPlayerLayer"
        let gpu = gpuMS.map { String(format: "%.2f ms (whole command buffer)", $0) } ?? "Unavailable"
        model.diagnostics = """
        \(active ? "Apple MetalFX Spatial ACTIVE" : "MetalFX bypassed")
        Source: \(source) · \(String(format: "%.3g", model.sourceFPS)) fps
        MetalFX input: \(input) → output: \(output)
        Drawable: \(Int(view.drawableSize.width)) × \(Int(view.drawableSize.height)) pixels
        Display mode: \(physical) pixels · backing: \(String(format: "%.1f", screen?.backingScaleFactor ?? 1))×
        Backend: \(backend) · \(model.hdr ? "HDR native" : "SDR")
        Hardware decoder: managed by AVFoundation; not exposed
        Dropped frames: \(model.droppedFrames)
        GPU busy display ticks skipped: \(skipped) · submissions: \(submitted)
        GPU: \(gpu)
        \(reason.map { "Reason: \($0)" } ?? "")
        """
    }
}
