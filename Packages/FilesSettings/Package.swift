// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "FilesSettings",
    platforms: [.iOS(.v18), .macOS(.v15)],
    products: [
        .library(name: "FilesSettings", targets: ["FilesSettings"]),
        .library(name: "FilesSettingsTestSupport", targets: ["FilesSettingsTestSupport"]),
    ],
    dependencies: [
        .package(path: "../SampleData"),
        .package(path: "../NXTUtils"),
        .package(path: "../AppStorageKeys"),
        .package(path: "../ClientCertificateFeature"),
        .package(path: "../CoreModels"),
        .package(path: "../DesignSystem"),
        .package(path: "../FilesClient"),
        .package(path: "../FilesServerSettings"),
        .package(path: "../FilesSupport"),
        .package(path: "../FolderPickerFeature"),
        .package(path: "../Localization"),
        .package(path: "../NetworkClient"),
        .package(path: "../ShareUploads"),
        .package(path: "../TestUtils"),
        .package(path: "../TipJarFeature"),
        .package(url: "https://github.com/pointfreeco/swift-composable-architecture", from: "1.17.0"),
        .package(url: "https://github.com/pointfreeco/swift-dependencies", from: "1.9.0"),
    ],
    targets: [
        .target(
            name: "FilesSettings",
            dependencies: [
                "SampleData",
                .product(name: "NXTSwiftUI", package: "NXTUtils"),
                .product(name: "NXTFoundation", package: "NXTUtils"),
                .product(name: "NXTAppKit", package: "NXTUtils", condition: .when(platforms: [.macOS])),
                "AppStorageKeys",
                "ClientCertificateFeature",
                "CoreModels",
                "DesignSystem",
                "FilesClient",
                "FilesServerSettings",
                "FilesSupport",
                "FolderPickerFeature",
                "Localization",
                "NetworkClient",
                "ShareUploads",
                "TipJarFeature",
                .product(name: "ComposableArchitecture", package: "swift-composable-architecture"),
            ],
            swiftSettings: [.swiftLanguageMode(.v6)]
        ),
        .target(
            name: "FilesSettingsTestSupport",
            dependencies: [
                "ClientCertificateFeature",
                "CoreModels",
                "FilesClient",
                "FilesServerSettings",
                "FilesSettings",
                "Localization",
                "NetworkClient",
                "TestUtils",
                .product(name: "FilesSupportTestSupport", package: "FilesSupport"),
                .product(name: "ComposableArchitecture", package: "swift-composable-architecture"),
            ],
            swiftSettings: [.swiftLanguageMode(.v6)]
        ),
        .testTarget(
            name: "FilesSettingsTests",
            dependencies: [
                "DesignSystem",
                "TipJarFeature",
                "FilesSupport",
                "FilesServerSettings",
                "FilesSettings",
                "FilesSettingsTestSupport",
                "TestUtils",
                .product(name: "ReducerLaws", package: "TestUtils"),
                .product(name: "FilesSupportTestSupport", package: "FilesSupport"),
                .product(name: "ComposableArchitecture", package: "swift-composable-architecture"),
                .product(name: "DependenciesTestSupport", package: "swift-dependencies"),
            ],
            swiftSettings: [.swiftLanguageMode(.v6)]
        ),
    ]
)
