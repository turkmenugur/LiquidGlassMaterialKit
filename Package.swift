// swift-tools-version: 5.10
import PackageDescription

let package = Package(
    name: "LiquidGlassMaterialKit",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [
        .library(name: "LiquidGlassMaterialKit", targets: ["LiquidGlassMaterialKit"]),
    ],
    targets: [
        // Google's color algorithms (HCT, palettes, image quantizer).
        .target(name: "MaterialColorUtilities", exclude: ["LICENSE"]),
        // Springs, layout math and tokens. No SwiftUI, so it's testable anywhere.
        .target(name: "LiquidGlassMaterialKitCore", dependencies: ["MaterialColorUtilities"]),
        // The theme, the glass and the components.
        .target(
            name: "LiquidGlassMaterialKit",
            dependencies: ["LiquidGlassMaterialKitCore"],
            resources: [.process("Glass/GlassShader.metal"), .process("Resources")]
        ),
        .testTarget(name: "LiquidGlassMaterialKitCoreTests", dependencies: ["LiquidGlassMaterialKitCore"], resources: [.copy("Fixtures")]),
    ]
)
