// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "CoreModels",
    platforms: [.iOS(.v18), .macOS(.v15)],
    products: [
        .library(name: "CoreModels", targets: ["CoreModels"]),
    ],
    dependencies: [
        .package(path: "../NXTUtils"),
        .package(path: "../Localization"),
        .package(path: "../SampleData"),
        .package(path: "../TestUtils"),
    ],
    targets: [
        .target(
            name: "CoreModels",
            dependencies: [
                .product(name: "NXTFoundation", package: "NXTUtils"),
                "Localization",
            ],
            swiftSettings: [.swiftLanguageMode(.v6)]
        ),
        .testTarget(
            name: "CoreModelsTests",
            dependencies: ["SampleData", "CoreModels", "Localization", "TestUtils"],
            resources: [.copy("Fixtures")],
            swiftSettings: [.swiftLanguageMode(.v6)]
        ),
    ]
)
