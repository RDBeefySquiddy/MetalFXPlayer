import Foundation
import Metal
import MetalFX
import VideoToolbox
import PlayerCore

/// Explicit test-only CPU texture upload/readback; playback never uses this path.
enum GPUSelfTest {
    static func run() throws {
        guard let device = MTLCreateSystemDefaultDevice(), let queue = device.makeCommandQueue() else {
            throw RenderError.unavailable("No Metal GPU exposed to this process")
        }
        print("GPU: \(device.name)")
        print("MetalFX Spatial support: \(MTLFXSpatialScalerDescriptor.supportsDevice(device))")
        if #available(macOS 26.0, *) {
            print("VT low-latency super resolution support: \(VTLowLatencySuperResolutionScalerConfiguration.isSupported)")
        }
        let pipeline = try MetalFXPipeline(device: device)
        let descriptor = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .bgra8Unorm, width: 640, height: 360, mipmapped: false)
        descriptor.storageMode = .shared; descriptor.usage = .shaderRead
        guard let source = device.makeTexture(descriptor: descriptor) else { throw RenderError.unavailable("Test source allocation failed") }
        // Solid red makes channel order / blank output errors visible and machine-checkable.
        var bytes = [UInt8](repeating: 0, count: 640 * 360 * 4)
        for offset in stride(from: 0, to: bytes.count, by: 4) { bytes[offset + 2] = 255; bytes[offset + 3] = 255 }
        bytes.withUnsafeBytes { raw in
            source.replace(region: MTLRegionMake2D(0, 0, 640, 360), mipmapLevel: 0, withBytes: raw.baseAddress!, bytesPerRow: 640 * 4)
        }
        for mode in [AspectMode.fit, .fill] {
            guard let g = VideoGeometry.calculate(source: CGSize(width: 640, height: 360), drawable: CGSize(width: 2560, height: 1080), mode: mode),
                  let commands = queue.makeCommandBuffer() else { throw RenderError.unavailable("Test setup failed") }
            let output = try pipeline.upscale(source: source, geometry: g, commandBuffer: commands)
            guard let readback = device.makeBuffer(length: output.width * output.height * 4, options: .storageModeShared),
                  let blit = commands.makeBlitCommandEncoder() else { throw RenderError.unavailable("Test readback allocation failed") }
            blit.copy(from: output, sourceSlice: 0, sourceLevel: 0, sourceOrigin: MTLOrigin(x: 0, y: 0, z: 0),
                      sourceSize: MTLSize(width: output.width, height: output.height, depth: 1), to: readback,
                      destinationOffset: 0, destinationBytesPerRow: output.width * 4, destinationBytesPerImage: output.width * output.height * 4)
            blit.endEncoding(); commands.commit(); commands.waitUntilCompleted()
            guard commands.status == .completed else { throw commands.error ?? RenderError.unavailable("GPU execution did not complete") }
            let center = ((output.height / 2) * output.width + output.width / 2) * 4
            let pointer = readback.contents().assumingMemoryBound(to: UInt8.self)
            guard pointer[center + 2] > 200, pointer[center] < 30, pointer[center + 1] < 30 else {
                throw RenderError.unavailable("MetalFX output pixel validation failed")
            }
            print("PASS \(mode.rawValue): \(Int(g.inputSize.width))×\(Int(g.inputSize.height)) → \(output.width)×\(output.height); GPU \((commands.gpuEndTime - commands.gpuStartTime) * 1000) ms (synthetic test only)")
        }
        print("GPU SELF TEST PASSED")
    }
}
