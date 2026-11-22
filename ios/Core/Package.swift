// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "VoicebridgeCore",
    platforms: [.iOS("26.0"), .macOS("26.0")],
    products: [.library(name: "VoicebridgeCore", targets: ["VoicebridgeCore"])],
    targets: [
        .target(name: "VoicebridgeCore"),
        .testTarget(name: "VoicebridgeCoreTests", dependencies: ["VoicebridgeCore"]),
    ]
)
