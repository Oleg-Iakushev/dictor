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
    dependencies: [
        .package(url: "https://github.com/sparkle-project/Sparkle", from: "2.11.1")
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
            dependencies: [
                "DictorCore",
                .product(name: "Sparkle", package: "Sparkle")
            ],
            path: "Sources/Dictor",
            linkerSettings: [
                .unsafeFlags(["-Xlinker", "-rpath", "-Xlinker", "@executable_path/../Frameworks"])
            ]
        ),
        .executableTarget(
            name: "DictorTests",
            dependencies: ["DictorCore"],
            path: "Tests/DictorTests"
        )
    ]
)
