// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "PRBar",
    platforms: [.macOS(.v14)],
    targets: [
        .executableTarget(name: "PRBar", resources: [.copy("Assets")]),
        .testTarget(name: "PRBarTests", dependencies: ["PRBar"])
    ]
)
