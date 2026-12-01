// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "NaverDict",
    platforms: [.macOS(.v14)],
    targets: [
        // Everything the app does lives here so that tests can reach it.
        .target(name: "DictKit"),
        // The executable only starts the run loop.
        .executableTarget(name: "NaverDict", dependencies: ["DictKit"]),
        .testTarget(name: "DictKitTests", dependencies: ["DictKit"]),
    ]
)
