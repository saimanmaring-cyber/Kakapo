// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Kakapo",
    platforms: [
        .macOS(.v14)
    ],
    targets: [
        .executableTarget(
            name: "Kakapo",
            path: "Sources/Kakapo"
        )
    ]
)
