// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "MetalFXPlayer",
    platforms: [.macOS(.v14)],
    products: [.executable(name: "MetalFXPlayer", targets: ["MetalFXPlayer"])],
    targets: [
        .target(name: "PlayerCore"),
        .executableTarget(name: "MetalFXPlayer", dependencies: ["PlayerCore"],
            resources: [.copy("Shaders.metal")],
            linkerSettings: [.linkedFramework("MetalFX"), .linkedFramework("MetalKit"),
                             .linkedFramework("AVFoundation"), .linkedFramework("CoreVideo")]),
        .testTarget(name: "PlayerCoreTests", dependencies: ["PlayerCore"])
    ]
)
