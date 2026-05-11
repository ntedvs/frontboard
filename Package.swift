// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "Frontboard",
    platforms: [.macOS(.v13)],
    products: [
        .executable(name: "Frontboard", targets: ["Frontboard"])
    ],
    dependencies: [
        .package(url: "https://github.com/sindresorhus/KeyboardShortcuts", from: "2.0.0")
    ],
    targets: [
        .executableTarget(
            name: "Frontboard",
            dependencies: ["KeyboardShortcuts"]
        )
    ]
)
