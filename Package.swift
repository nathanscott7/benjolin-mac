// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "BenjolinMac",
    platforms: [
        .macOS(.v13)
    ],
    products: [
        .executable(name: "Benjolin", targets: ["BenjolinMac"])
    ],
    targets: [
        .executableTarget(
            name: "BenjolinMac",
            path: "Sources/BenjolinMac"
        )
    ]
)
