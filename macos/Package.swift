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
        .binaryTarget(
            name: "Sparkle",
            url: "https://github.com/sparkle-project/Sparkle/releases/download/2.11.1/Sparkle-for-Swift-Package-Manager.zip",
            checksum: "a2117a9371eae8058cee212525e16c0613b553ab068e66e70642e3b0a3ef9628"
        ),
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
                "Sparkle"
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
