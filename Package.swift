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
        .systemLibrary(name: "CSQLite"),
        .target(
            name: "WeatherCore",
            dependencies: ["CSQLite"],
            // Copy the directory intact so Swift Build preserves the runtime Swift script.
            resources: [.copy("Resources")]
        ),
        .executableTarget(
            name: "WeatherCLI",
            dependencies: [
                "WeatherCore",
                .product(name: "ArgumentParser", package: "swift-argument-parser"),
            ],
            resources: [.copy("Resources/schema-v4.json")]
        ),
        .testTarget(name: "WeatherCoreTests", dependencies: ["WeatherCore", "CSQLite"]),
    ],
    swiftLanguageModes: [.v6]
)

// Linux CI can build the CLI and run the offline tests without CoreLocation.
#if os(macOS)
    package.products.append(
        .executable(name: "apple-weather-location", targets: ["LocationHelper"])
    )
    package.targets.append(
        .executableTarget(
            name: "LocationHelper",
            linkerSettings: [.linkedFramework("CoreLocation")]
        )
    )
#endif
