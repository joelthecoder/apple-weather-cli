// swift-tools-version: 6.3

import PackageDescription

let package = Package(
    name: "apple-weather-cli",
    platforms: [.macOS(.v13)],
    products: [
        .executable(name: "apple-weather", targets: ["WeatherCLI"])
    ],
    dependencies: [
        .package(
            url: "https://github.com/apple/swift-argument-parser.git",
            exact: "1.8.2"
        )
    ],
    targets: [
        .target(name: "WeatherCore"),
        .executableTarget(
            name: "WeatherCLI",
            dependencies: [
                "WeatherCore",
                .product(name: "ArgumentParser", package: "swift-argument-parser"),
            ],
            resources: [.copy("Resources/AppleWeatherCLI.shortcut")]
        ),
        .testTarget(name: "WeatherCoreTests", dependencies: ["WeatherCore"]),
    ],
    swiftLanguageModes: [.v6]
)
