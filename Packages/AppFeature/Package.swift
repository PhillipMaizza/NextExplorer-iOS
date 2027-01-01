// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "AppFeature",
    platforms: [.iOS(.v18), .macOS(.v15)],
    products: [
        .library(name: "AppFeature", targets: ["AppFeature"]),
    ],
    dependencies: [
        .package(path: "../TipJarFeature"),
        .package(path: "../SampleData"),
        .package(path: "../NXTUtils"),
        .package(path: "../FilesSupport"),
        .package(path: "../TestUtils"),
        .package(path: "../CoreModels"),
        .package(path: "../AppStorageKeys"),
        .package(path: "../AuthClient"),
        .package(path: "../AuthFeature"),
        .package(path: "../DesignSystem"),
        .package(path: "../FilesClient"),
        .package(path: "../FilesFeature"),
        .package(path: "../FilesServerSettings"),
        .package(path: "../FilesSettings"),
        .package(path: "../FilesTransfers"),
        .package(path: "../Keychain"),
        .package(path: "../Localization"),
        .package(path: "../NetworkClient"),
        .package(path: "../ShareUploads"),
        .package(path: "../ShareExtensionFeature"),
        .package(url: "https://github.com/pointfreeco/swift-composable-architecture", from: "1.17.0"),
    ],
    targets: [
        .target(
            name: "AppFeature",
            dependencies: [
                "TipJarFeature",
                "SampleData",
                .product(name: "NXTFoundation", package: "NXTUtils"),
                "FilesSupport",
                "FilesSettings",
                "CoreModels",
                "AppStorageKeys",
                "AuthClient",
                "AuthFeature",
                "DesignSystem",
                "FilesClient",
                "FilesFeature",
                "FilesTransfers",
                "Keychain",
                "Localization",
                "NetworkClient",
                "ShareUploads",
                .product(name: "ShareExtensionFeature", package: "ShareExtensionFeature"),
                .product(name: "ComposableArchitecture", package: "swift-composable-architecture"),
            ],
            swiftSettings: [.swiftLanguageMode(.v6)]
        ),
        .testTarget(
            name: "AppFeatureTests",
            dependencies: [
                .product(name: "ShareExtensionFeature", package: "ShareExtensionFeature"),
                "TipJarFeature",
                "FilesSupport",
                "TestUtils",
                "AppFeature",
                .product(name: "AuthFeature", package: "AuthFeature"),
                .product(name: "FilesClient", package: "FilesClient"),
                .product(name: "FilesFeature", package: "FilesFeature"),
                .product(name: "FilesServerSettings", package: "FilesServerSettings"),
                .product(name: "FilesSettings", package: "FilesSettings"),
                .product(name: "FilesTransfers", package: "FilesTransfers"),
                .product(name: "NetworkClient", package: "NetworkClient"),
                .product(name: "ComposableArchitecture", package: "swift-composable-architecture"),
            ],
            swiftSettings: [.swiftLanguageMode(.v6)]
        ),
    ]
)
