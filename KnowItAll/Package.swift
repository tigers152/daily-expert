// swift-tools-version:5.9
import PackageDescription

// A thin package around Engine/ and Models/ so the logic can be tested with `swift test`
// (no simulator needed). The Xcode project is still the real app build; this does not replace it.
let package = Package(
    name: "KnowItAllCore",
    platforms: [.macOS(.v14), .iOS(.v17)],
    products: [
        .library(name: "KnowItAllCore", targets: ["KnowItAllCore"]),
        .executable(name: "kia-merge", targets: ["kia-merge"]),
    ],
    targets: [
        .target(
            name: "KnowItAllCore",
            path: "KnowItAll",
            exclude: ["App", "Views", "Content", "Assets.xcassets"],
            sources: ["Engine", "Models"]
        ),
        // The Mac mini's merge step. Build with: swift build -c release --product kia-merge -Xswiftc -enable-testing
        // (-enable-testing because the engine types are internal and the tool imports them with @testable).
        .executableTarget(
            name: "kia-merge",
            dependencies: ["KnowItAllCore"],
            path: "Tools/kia-merge"
        ),
        .testTarget(
            name: "KnowItAllCoreTests",
            dependencies: ["KnowItAllCore"],
            path: "Tests/KnowItAllCoreTests"
        ),
    ]
)
