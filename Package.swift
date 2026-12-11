// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "LazyDock",
    platforms: [.macOS(.v14)],
    targets: [
        .target(name: "LazyDockCore", path: "src/Core"),
        .executableTarget(name: "LazyDock", dependencies: ["LazyDockCore"], path: "src/App"),
        // Plain check runner: Swift Testing / XCTest need full Xcode, not just the Command Line Tools.
        .executableTarget(name: "LazyDockChecks", dependencies: ["LazyDockCore"], path: "src/Checks"),
    ],
    swiftLanguageModes: [.v5]
)
