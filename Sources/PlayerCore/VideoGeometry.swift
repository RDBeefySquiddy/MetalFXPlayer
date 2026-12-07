import Foundation
import CoreGraphics

public enum AspectMode: String, CaseIterable, Identifiable {
    case fit = "Fit", fill = "Fill (crop)", stretch = "Stretch"
    public var id: String { rawValue }
}

public enum OutputTarget: String, CaseIterable, Identifiable {
    case auto = "Auto", hd = "1080p cap", qhd = "1440p cap", uhd = "2160p cap", ultrawide = "5120 × 2160 cap"
    public var id: String { rawValue }
    public var canvas: CGSize? {
        switch self {
        case .auto: return nil
        case .hd: return CGSize(width: 1920, height: 1080)
        case .qhd: return CGSize(width: 2560, height: 1440)
        case .uhd: return CGSize(width: 3840, height: 2160)
        case .ultrawide: return CGSize(width: 5120, height: 2160)
        }
    }
}

public struct VideoGeometry: Equatable {
    /// Normalized source coordinates, after any manual removal of encoded black bars.
    public let sourceUV: CGRect
    /// Source-resolution crop; never pre-upscale before MetalFX.
    public let inputSize: CGSize
    public let outputSize: CGSize
    /// Destination rectangle in drawable pixels, including pillar/letterboxing.
    public let destination: CGRect
    public var benefitsFromUpscaling: Bool {
        outputSize.width >= inputSize.width && outputSize.height >= inputSize.height &&
        (outputSize.width > inputSize.width || outputSize.height > inputSize.height)
    }

    public static func calculate(source: CGSize, drawable: CGSize, mode: AspectMode,
                                 target: OutputTarget = .auto, trimVertical: Double = 0) -> Self? {
        guard source.width.isFinite, source.height.isFinite, drawable.width.isFinite,
              drawable.height.isFinite, source.width > 0, source.height > 0,
              drawable.width >= 1, drawable.height >= 1 else { return nil }
        let trim = min(0.4, max(0, trimVertical.isFinite ? trimVertical : 0))
        var uv = CGRect(x: 0, y: trim, width: 1, height: 1 - 2 * trim)
        let cropped = CGSize(width: source.width, height: source.height * uv.height)
        let sourceAspect = cropped.width / cropped.height
        let displayAspect = drawable.width / drawable.height
        var destination = CGRect(origin: .zero, size: drawable)
        if mode == .fit {
            let scale = min(drawable.width / cropped.width, drawable.height / cropped.height)
            let size = CGSize(width: (cropped.width * scale).rounded(.down),
                              height: (cropped.height * scale).rounded(.down))
            destination = CGRect(x: ((drawable.width - size.width) / 2).rounded(.down),
                                 y: ((drawable.height - size.height) / 2).rounded(.down),
                                 width: size.width, height: size.height)
        } else if mode == .fill {
            if sourceAspect > displayAspect {
                let width = displayAspect / sourceAspect
                uv.origin.x = (1 - width) / 2
                uv.size.width = width
            } else {
                let height = sourceAspect / displayAspect
                uv.origin.y += uv.height * (1 - height) / 2
                uv.size.height *= height
            }
        }
        let input = CGSize(width: max(1, (source.width * uv.width).rounded(.down)),
                           height: max(1, (source.height * uv.height).rounded(.down)))
        var output = destination.size
        if let cap = target.canvas {
            let factor = min(1, min(cap.width / output.width, cap.height / output.height))
            output = CGSize(width: max(1, (output.width * factor).rounded(.down)),
                            height: max(1, (output.height * factor).rounded(.down)))
        }
        return Self(sourceUV: uv, inputSize: input, outputSize: output, destination: destination)
    }
}
