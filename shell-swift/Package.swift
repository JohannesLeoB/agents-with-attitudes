// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "DrawsShell",
    platforms: [.macOS(.v15)],
    targets: [.executableTarget(name: "DrawsShell", path: "Sources/DrawsShell")]
)
