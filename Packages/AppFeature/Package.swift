// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "AppFeature",
    platforms: [.iOS(.v18), .macOS(.v15)],
    products: [
        .library(name: "AppFeature", targets: ["AppFeature"]),
    ],
    dependencies: [
        .package(path: "../TestUtils"),
        .package(path: "../CoreModels"),
        .package(path: "../AppStorageKeys"),
        .package(path: "../AuthClient"),
        .package(path: "../AuthFeature"),
        .package(path: "../DesignSystem"),
        .package(path: "../FilesClient"),
        .package(path: "../FilesFeature"),
        .package(path: "../FilesSettings"),
        .package(path: "../Keychain"),
        .package(path: "../Localization"),
        .package(path: "../NetworkClient"),
        .package(path: "../ShareUploads"),
        .package(url: "https://github.com/pointfreeco/swift-composable-architecture", from: "1.17.0"),
    ],
    targets: [
        .target(
            name: "AppFeature",
            dependencies: [
                "CoreModels",
                "AppStorageKeys",
                "AuthClient",
                "AuthFeature",
                "DesignSystem",
                "FilesClient",
                "FilesFeature",
                "Keychain",
                "Localization",
                "NetworkClient",
                "ShareUploads",
                .product(name: "ComposableArchitecture", package: "swift-composable-architecture"),
            ],
            swiftSettings: [.swiftLanguageMode(.v6)]
        ),
        .testTarget(
            name: "AppFeatureTests",
            dependencies: [
                "TestUtils",
                "AppFeature",
                .product(name: "AuthFeature", package: "AuthFeature"),
                .product(name: "FilesClient", package: "FilesClient"),
                .product(name: "FilesFeature", package: "FilesFeature"),
                .product(name: "FilesSettings", package: "FilesSettings"),
                .product(name: "NetworkClient", package: "NetworkClient"),
                .product(name: "ComposableArchitecture", package: "swift-composable-architecture"),
            ],
            swiftSettings: [.swiftLanguageMode(.v6)]
        ),
    ]
)
