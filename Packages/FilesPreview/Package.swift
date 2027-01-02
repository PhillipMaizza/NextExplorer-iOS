// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "FilesPreview",
    platforms: [.iOS(.v18), .macOS(.v15)],
    products: [
        .library(name: "FilesPreview", targets: ["FilesPreview"]),
    ],
    dependencies: [
        .package(path: "../SampleData"),
        .package(path: "../NXTUtils"),
        .package(path: "../AppStorageKeys"),
        .package(path: "../CoreModels"),
        .package(path: "../DesignSystem"),
        .package(path: "../FilesArchive"),
        .package(path: "../FilesClient"),
        .package(path: "../FilesMediaPlayer"),
        .package(path: "../FilesSettings"),
        .package(path: "../FilesSupport"),
        .package(path: "../FilesTextViewer"),
        .package(path: "../FolderPickerFeature"),
        .package(path: "../Localization"),
        .package(path: "../NetworkClient"),
        .package(path: "../TestUtils"),
        .package(url: "https://github.com/pointfreeco/swift-composable-architecture", from: "1.17.0"),
    ],
    targets: [
        .target(
            name: "FilesPreview",
            dependencies: [
                "SampleData",
                .product(name: "NXTSwiftUI", package: "NXTUtils"),
                .product(name: "NXTFoundation", package: "NXTUtils"),
                .product(name: "NXTAppKit", package: "NXTUtils", condition: .when(platforms: [.macOS])),
                "AppStorageKeys",
                "CoreModels",
                "DesignSystem",
                "FilesArchive",
                "FilesClient",
                "FilesMediaPlayer",
                "FilesSettings",
                "FilesSupport",
                "FilesTextViewer",
                "FolderPickerFeature",
                "Localization",
                "NetworkClient",
                .product(name: "ComposableArchitecture", package: "swift-composable-architecture"),
            ],
            swiftSettings: [.swiftLanguageMode(.v6)]
        ),
        .testTarget(
            name: "FilesPreviewTests",
            dependencies: [
                "FilesPreview",
                "CoreModels",
                "DesignSystem",
                "FilesClient",
                "FilesSupport",
                .product(name: "FilesSupportTestSupport", package: "FilesSupport"),
                "FilesTextViewer",
                "Localization",
                "NetworkClient",
                "TestUtils",
                .product(name: "ReducerLaws", package: "TestUtils"),
                .product(name: "ComposableArchitecture", package: "swift-composable-architecture"),
            ],
            swiftSettings: [.swiftLanguageMode(.v6)]
        ),
    ]
)
