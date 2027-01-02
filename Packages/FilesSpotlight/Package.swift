// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "FilesSpotlight",
    platforms: [.iOS(.v18), .macOS(.v15)],
    products: [
        .library(name: "FilesSpotlight", targets: ["FilesSpotlight"]),
    ],
    dependencies: [
        .package(path: "../SampleData"),
        .package(path: "../NXTUtils"),
        .package(path: "../CoreModels"),
        .package(path: "../DesignSystem"),
        .package(path: "../FilesClient"),
        .package(path: "../FilesSupport"),
        .package(path: "../FolderPickerFeature"),
        .package(path: "../Localization"),
        .package(path: "../TestUtils"),
        .package(url: "https://github.com/pointfreeco/swift-composable-architecture", from: "1.17.0"),
    ],
    targets: [
        .target(
            name: "FilesSpotlight",
            dependencies: [
                "SampleData",
                .product(name: "NXTFoundation", package: "NXTUtils"),
                "CoreModels",
                "DesignSystem",
                "FilesClient",
                "FilesSupport",
                "FolderPickerFeature",
                "Localization",
                .product(name: "ComposableArchitecture", package: "swift-composable-architecture"),
            ],
            swiftSettings: [.swiftLanguageMode(.v6)]
        ),
        .testTarget(
            name: "FilesSpotlightTests",
            dependencies: [
                "FilesSpotlight",
                "CoreModels",
                "FilesClient",
                "FilesSupport",
                "FolderPickerFeature",
                "Localization",
                "TestUtils",
                .product(name: "ReducerLaws", package: "TestUtils"),
                .product(name: "ComposableArchitecture", package: "swift-composable-architecture"),
            ],
            swiftSettings: [.swiftLanguageMode(.v6)]
        ),
    ]
)
