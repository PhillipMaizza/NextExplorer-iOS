// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "TipJarFeature",
    platforms: [.iOS(.v18), .macOS(.v15)],
    products: [
        .library(name: "TipJarFeature", targets: ["TipJarFeature"]),
    ],
    dependencies: [
        .package(path: "../AppStorageKeys"),
        .package(path: "../CoreModels"),
        .package(path: "../DesignSystem"),
        .package(path: "../Localization"),
        .package(path: "../TestUtils"),
        .package(url: "https://github.com/pointfreeco/swift-composable-architecture", from: "1.17.0"),
        .package(url: "https://github.com/pointfreeco/swift-dependencies", from: "1.9.0"),
    ],
    targets: [
        .target(
            name: "TipJarFeature",
            dependencies: [
                "AppStorageKeys",
                "CoreModels",
                "DesignSystem",
                "Localization",
                .product(name: "ComposableArchitecture", package: "swift-composable-architecture"),
                .product(name: "DependenciesMacros", package: "swift-dependencies"),
            ],
            swiftSettings: [.swiftLanguageMode(.v6)]
        ),
        .testTarget(
            name: "TipJarFeatureTests",
            dependencies: [
                "TipJarFeature",
                "AppStorageKeys",
                "Localization",
                "TestUtils",
                .product(name: "ReducerLaws", package: "TestUtils"),
                .product(name: "ComposableArchitecture", package: "swift-composable-architecture"),
            ],
            swiftSettings: [.swiftLanguageMode(.v6)]
        ),
    ]
)
