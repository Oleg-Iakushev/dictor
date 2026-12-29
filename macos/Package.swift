// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Dictor",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .library(name: "DictorCore", targets: ["DictorCore"]),
        .executable(name: "Dictor", targets: ["Dictor"])
    ],
    targets: [
        .target(
            name: "CTinyASR",
            path: "Sources/CTinyASR",
            publicHeadersPath: "include"
        ),
        .target(
            name: "DictorCore",
            dependencies: ["CTinyASR"],
            path: "Sources/DictorCore",
            linkerSettings: [
                .unsafeFlags(["-LVendor", "-ltinyasr"])
            ]
        ),
        .executableTarget(
            name: "Dictor",
            dependencies: ["DictorCore"],
            path: "Sources/Dictor"
        ),
        .executableTarget(
            name: "DictorTests",
            dependencies: ["DictorCore"],
            path: "Tests/DictorTests"
        )
    ]
)
