// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "mic-fixer",
    platforms: [.macOS(.v13)],
    targets: [
        .executableTarget(
            name: "mic-fixer",
            path: "Sources/mic-fixer"
        ),
    ]
)
