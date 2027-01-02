// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "FilesServerSettings",
    platforms: [.iOS(.v18), .macOS(.v15)],
    products: [
        .library(name: "FilesServerSettings", targets: ["FilesServerSettings"]),
    ],
    dependencies: [
        .package(path: "../SampleData"),
        .package(path: "../NXTUtils"),
        .package(path: "../ClientCertificateFeature"),
        .package(path: "../CoreModels"),
        .package(path: "../DesignSystem"),
        .package(path: "../FilesClient"),
        .package(path: "../FilesSupport"),
        .package(path: "../FolderPickerFeature"),
        .package(path: "../Localization"),
        .package(path: "../NetworkClient"),
        .package(path: "../ShareUploads"),
        .package(path: "../TestUtils"),
        .package(url: "https://github.com/pointfreeco/swift-composable-architecture", from: "1.17.0"),
        .package(url: "https://github.com/pointfreeco/swift-dependencies", from: "1.9.0"),
    ],
    targets: [
        .target(
            name: "FilesServerSettings",
            dependencies: [
                "SampleData",
                .product(name: "NXTSwiftUI", package: "NXTUtils"),
                .product(name: "NXTFoundation", package: "NXTUtils"),
                "ClientCertificateFeature",
                "CoreModels",
                "DesignSystem",
                "FilesClient",
                "FilesSupport",
                "FolderPickerFeature",
                "Localization",
                "NetworkClient",
                "ShareUploads",
                .product(name: "ComposableArchitecture", package: "swift-composable-architecture"),
            ],
            swiftSettings: [.swiftLanguageMode(.v6)]
        ),
        .testTarget(
            name: "FilesServerSettingsTests",
            dependencies: [
                "ClientCertificateFeature",
                "CoreModels",
                "DesignSystem",
                "FilesClient",
                "FilesServerSettings",
                "FilesSupport",
                "Localization",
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
