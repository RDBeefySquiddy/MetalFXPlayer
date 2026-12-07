import AppKit
import AVFoundation
import MetalKit
import SwiftUI
import PlayerCore

struct PlayerSurface: NSViewRepresentable {
    @ObservedObject var model: PlayerModel
    func makeNSView(context: Context) -> VideoSurfaceView { VideoSurfaceView(model: model) }
    func updateNSView(_ view: VideoSurfaceView, context: Context) { view.update() }
}

@MainActor
final class VideoSurfaceView: NSView {
    let model: PlayerModel
    let nativeLayer = AVPlayerLayer()
    var metalView: MTKView?
    var renderer: VideoRenderer?

    init(model: PlayerModel) {
        self.model = model
        super.init(frame: .zero)
        wantsLayer = true
        layer?.backgroundColor = NSColor.black.cgColor
        layer?.addSublayer(nativeLayer)
        if let device = MTLCreateSystemDefaultDevice() {
            do {
                let renderer = try VideoRenderer(model: model, device: device)
                let metal = MTKView(frame: bounds, device: device)
                metal.colorPixelFormat = .bgra8Unorm
                metal.colorspace = CGColorSpace(name: CGColorSpace.sRGB)
                metal.clearColor = MTLClearColorMake(0, 0, 0, 1)
                metal.framebufferOnly = true
                metal.autoResizeDrawable = false
                metal.preferredFramesPerSecond = 60
                metal.delegate = renderer
                addSubview(metal)
                self.metalView = metal
                self.renderer = renderer
            } catch { setFailure(error.localizedDescription) }
        } else { setFailure("No Metal device; native playback") }
    }
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    private func setFailure(_ reason: String) {
        Task { @MainActor [weak model] in
            model?.rendererUnavailableReason = reason
            model?.updateNativeReason()
        }
    }
    func update() {
        let native = model.nativeReason != nil || metalView == nil
        nativeLayer.player = native ? model.player : nil
        nativeLayer.isHidden = !native
        metalView?.isHidden = native
        // Keep native crop and stretch behavior consistent. Manual encoded-bar trimming
        // is only supported by the SDR Metal path.
        switch model.aspect {
        case .fit: nativeLayer.videoGravity = .resizeAspect
        case .fill: nativeLayer.videoGravity = .resizeAspectFill
        case .stretch: nativeLayer.videoGravity = .resize
        }
        needsLayout = true
    }
    override func layout() {
        super.layout()
        CATransaction.begin(); CATransaction.setDisableActions(true)
        nativeLayer.frame = bounds
        CATransaction.commit()
        metalView?.frame = bounds
        updateDrawableSize()
    }
    override func viewDidMoveToWindow() { super.viewDidMoveToWindow(); updateDrawableSize() }
    override func viewDidChangeBackingProperties() { super.viewDidChangeBackingProperties(); updateDrawableSize() }
    private func updateDrawableSize() {
        // Screen modes are diagnostic information; the actual drawable follows view backing pixels.
        let pixels = convertToBacking(bounds).size
        if pixels.width > 0, pixels.height > 0, metalView?.drawableSize != pixels {
            metalView?.drawableSize = pixels
        }
    }
}
