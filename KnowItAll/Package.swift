// swift-tools-version:5.9
import PackageDescription

// A thin package around Engine/ and Models/ so the logic can be tested with `swift test`
// (no simulator needed). The Xcode project is still the real app build; this does not replace it.
let package = Package(
    name: "KnowItAllCore",
    platforms: [.macOS(.v14), .iOS(.v17)],
    products: [
        .library(name: "KnowItAllCore", targets: ["KnowItAllCore"]),
    ],
    targets: [
        .target(
            name: "KnowItAllCore",
            path: "KnowItAll",
            exclude: ["App", "Views", "Content", "Assets.xcassets"],
            sources: ["Engine", "Models"]
        ),
        .testTarget(
            name: "KnowItAllCoreTests",
            dependencies: ["KnowItAllCore"],
            path: "Tests/KnowItAllCoreTests"
        ),
    ]
)
