// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "FilesShared",
    platforms: [.iOS(.v18), .macOS(.v15)],
    products: [
        .library(name: "FilesShared", targets: ["FilesShared"]),
    ],
    dependencies: [
        .package(path: "../SampleData"),
        .package(path: "../NXTUtils"),
        .package(path: "../AppStorageKeys"),
        .package(path: "../CoreModels"),
        .package(path: "../DesignSystem"),
        .package(path: "../FilesClient"),
        .package(path: "../FilesShareLinks"),
        .package(path: "../FilesSupport"),
        .package(path: "../Localization"),
        .package(path: "../TestUtils"),
        .package(url: "https://github.com/pointfreeco/swift-composable-architecture", from: "1.17.0"),
        .package(url: "https://github.com/pointfreeco/swift-dependencies", from: "1.9.0"),
    ],
    targets: [
        .target(
            name: "FilesShared",
            dependencies: [
                "SampleData",
                .product(name: "NXTSwiftUI", package: "NXTUtils"),
                .product(name: "NXTFoundation", package: "NXTUtils"),
                "AppStorageKeys",
                "CoreModels",
                "DesignSystem",
                "FilesClient",
                "FilesShareLinks",
                "FilesSupport",
                "Localization",
                .product(name: "ComposableArchitecture", package: "swift-composable-architecture"),
            ],
            swiftSettings: [.swiftLanguageMode(.v6)]
        ),
        .testTarget(
            name: "FilesSharedTests",
            dependencies: [
                "FilesShared",
                "CoreModels",
                "DesignSystem",
                "FilesClient",
                "FilesShareLinks",
                "FilesSupport",
                .product(name: "FilesSupportTestSupport", package: "FilesSupport"),
                "Localization",
                "TestUtils",
                .product(name: "ReducerLaws", package: "TestUtils"),
                .product(name: "ComposableArchitecture", package: "swift-composable-architecture"),
                .product(name: "DependenciesTestSupport", package: "swift-dependencies"),
            ],
            swiftSettings: [.swiftLanguageMode(.v6)]
        ),
    ]
)
