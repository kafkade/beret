// swift-tools-version: 6.0
import PackageDescription

// macOS 27, Apple silicon. BeretFFI.xcframework and Sources/BeretKit/Generated come
// from scripts/build-beretkit.sh and aren't committed.
let package = Package(
    name: "BeretKit",
    platforms: [.macOS("27.0")],
    products: [.library(name: "BeretKit", targets: ["BeretKit"])],
    targets: [
        .binaryTarget(name: "BeretFFI", path: "BeretFFI.xcframework"),
        .target(
            name: "BeretKit",
            dependencies: ["BeretFFI"],
            exclude: ["Generated/BeretFFI.h", "Generated/BeretFFI.modulemap"]
        ),
        .testTarget(name: "BeretKitTests", dependencies: ["BeretKit"]),
    ]
)
