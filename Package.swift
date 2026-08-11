// swift-tools-version: 6.3

import PackageDescription

let package = Package(
    name: "apple-weather-cli",
    platforms: [.macOS(.v13)],
    products: [
        .executable(name: "apple-weather", targets: ["WeatherCLI"]),
        .executable(name: "apple-weather-location", targets: ["LocationHelper"]),
    ],
    dependencies: [
        .package(
            url: "https://github.com/apple/swift-argument-parser.git",
            exact: "1.8.2"
        )
    ],
    targets: [
        .systemLibrary(name: "CSQLite"),
        .target(
            name: "WeatherCore",
            dependencies: ["CSQLite"],
            resources: [.process("Resources")]
        ),
        .executableTarget(
            name: "WeatherCLI",
            dependencies: [
                "WeatherCore",
                .product(name: "ArgumentParser", package: "swift-argument-parser"),
            ],
            exclude: ["Resources/schema-v2.json", "Resources/schema-v3.json"],
            resources: [
                .copy("Resources/apple-weather-cli.shortcut"),
                .copy("Resources/schema-v4.json"),
            ]
        ),
        .executableTarget(
            name: "LocationHelper",
            linkerSettings: [.linkedFramework("CoreLocation")]
        ),
        .testTarget(name: "WeatherCoreTests", dependencies: ["WeatherCore"]),
    ],
    swiftLanguageModes: [.v6]
)
