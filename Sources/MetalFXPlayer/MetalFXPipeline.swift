import Foundation
import Metal
import MetalFX
import PlayerCore

enum RenderError: LocalizedError {
    case unavailable(String)
    var errorDescription: String? {
        switch self { case .unavailable(let reason): return reason }
    }
}

/// One command buffer at a time may use this pipeline's reusable textures.
final class MetalFXPipeline {
    let device: MTLDevice
    let renderState: MTLRenderPipelineState
    private(set) var scaler: MTLFXSpatialScaler?
    private var croppedTexture: MTLTexture?
    private var scaledTexture: MTLTexture?
    private var configuration: [Int] = []
    private var failedConfiguration: [Int] = []
    private var failedReason: String?

    init(device: MTLDevice) throws {
        self.device = device
        guard let url = Bundle.module.url(forResource: "Shaders", withExtension: "metal") else {
            throw RenderError.unavailable("Missing Metal shader resource")
        }
        let library = try device.makeLibrary(source: String(contentsOf: url), options: nil)
        let descriptor = MTLRenderPipelineDescriptor()
        descriptor.vertexFunction = library.makeFunction(name: "videoVertex")
        descriptor.fragmentFunction = library.makeFunction(name: "videoFragment")
        descriptor.colorAttachments[0].pixelFormat = .bgra8Unorm
        renderState = try device.makeRenderPipelineState(descriptor: descriptor)
    }

    func encodeDraw(source: MTLTexture, destination: MTLTexture, uv: CGRect,
                    viewport: CGRect? = nil, commandBuffer: MTLCommandBuffer, label: String) throws {
        let pass = MTLRenderPassDescriptor()
        pass.colorAttachments[0].texture = destination
        pass.colorAttachments[0].loadAction = .clear
        pass.colorAttachments[0].storeAction = .store
        pass.colorAttachments[0].clearColor = MTLClearColorMake(0, 0, 0, 1)
        guard let encoder = commandBuffer.makeRenderCommandEncoder(descriptor: pass) else {
            throw RenderError.unavailable("Cannot create Metal render encoder")
        }
        encoder.label = label
        encoder.setRenderPipelineState(renderState)
        if let v = viewport {
            encoder.setViewport(MTLViewport(originX: v.minX, originY: v.minY, width: v.width, height: v.height, znear: 0, zfar: 1))
        }
        var crop = SIMD4<Float>(Float(uv.minX), Float(uv.minY), Float(uv.width), Float(uv.height))
        encoder.setVertexBytes(&crop, length: MemoryLayout<SIMD4<Float>>.size, index: 0)
        encoder.setFragmentTexture(source, index: 0)
        encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
        encoder.endEncoding()
    }

    func upscale(source: MTLTexture, geometry: VideoGeometry, commandBuffer: MTLCommandBuffer) throws -> MTLTexture {
        guard MTLFXSpatialScalerDescriptor.supportsDevice(device) else {
            throw RenderError.unavailable("MetalFX Spatial unsupported by this device")
        }
        let key = [Int(geometry.inputSize.width), Int(geometry.inputSize.height),
                   Int(geometry.outputSize.width), Int(geometry.outputSize.height)]
        if failedConfiguration == key { throw RenderError.unavailable(failedReason ?? "Scaler configuration rejected") }
        if configuration != key {
            do {
                let descriptor = MTLFXSpatialScalerDescriptor()
                descriptor.inputWidth = key[0]; descriptor.inputHeight = key[1]
                descriptor.outputWidth = key[2]; descriptor.outputHeight = key[3]
                descriptor.colorTextureFormat = .bgra8Unorm
                descriptor.outputTextureFormat = .bgra8Unorm
                descriptor.colorProcessingMode = .perceptual
                guard let effect = descriptor.makeSpatialScaler(device: device) else {
                    throw RenderError.unavailable("MetalFX rejected \(key[0])×\(key[1]) → \(key[2])×\(key[3])")
                }
                let input = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .bgra8Unorm, width: key[0], height: key[1], mipmapped: false)
                input.storageMode = .private
                input.usage = effect.colorTextureUsage.union([.renderTarget, .shaderRead])
                let output = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .bgra8Unorm, width: key[2], height: key[3], mipmapped: false)
                output.storageMode = .private
                output.usage = effect.outputTextureUsage.union(.shaderRead)
                guard let cropTexture = device.makeTexture(descriptor: input), let result = device.makeTexture(descriptor: output) else {
                    throw RenderError.unavailable("MetalFX texture allocation failed")
                }
                cropTexture.label = "MetalFX source-resolution crop"
                result.label = "MetalFX output"
                scaler = effect; croppedTexture = cropTexture; scaledTexture = result
                configuration = key; failedConfiguration = []; failedReason = nil
            } catch {
                failedConfiguration = key; failedReason = error.localizedDescription
                throw error
            }
        }
        guard let scaler, let croppedTexture, let scaledTexture else {
            throw RenderError.unavailable("MetalFX resources missing")
        }
        try encodeDraw(source: source, destination: croppedTexture, uv: geometry.sourceUV,
                       commandBuffer: commandBuffer, label: "Crop video before MetalFX")
        scaler.colorTexture = croppedTexture
        scaler.inputContentWidth = croppedTexture.width
        scaler.inputContentHeight = croppedTexture.height
        scaler.outputTexture = scaledTexture
        scaler.encode(commandBuffer: commandBuffer)
        return scaledTexture
    }
}
