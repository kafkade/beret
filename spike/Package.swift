// swift-tools-version:6.0
import PackageDescription

let package = Package(
    name: "beret-spike",
    platforms: [.macOS("26.0")],
    targets: [
        .executableTarget(name: "probe", swiftSettings: [.swiftLanguageMode(.v5)]),
        .executableTarget(name: "helper", swiftSettings: [.swiftLanguageMode(.v5)]),
        .executableTarget(name: "privprobe", swiftSettings: [.swiftLanguageMode(.v5)]),
        .executableTarget(name: "agentswift", swiftSettings: [.swiftLanguageMode(.v5)]),
        .target(name: "CRustCore", linkerSettings: [.unsafeFlags(["-L", "rustcore/target/release", "-lberet_spike_core"])]),
        .executableTarget(name: "agentrust", dependencies: ["CRustCore"], swiftSettings: [.swiftLanguageMode(.v5)]),
    ]
)
