// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "FilesSupport",
    platforms: [.iOS(.v18), .macOS(.v15)],
    products: [
        .library(name: "FilesSupport", targets: ["FilesSupport"]),
    ],
    dependencies: [
        .package(path: "../AppStorageKeys"),
        .package(path: "../ClientCertificateFeature"),
        .package(path: "../CoreModels"),
        .package(path: "../DesignSystem"),
        .package(path: "../FilesClient"),
        .package(path: "../FolderPickerFeature"),
        .package(path: "../Localization"),
        .package(path: "../NetworkClient"),
        .package(path: "../ShareUploads"),
        .package(url: "https://github.com/pointfreeco/swift-composable-architecture", from: "1.17.0"),
    ],
    targets: [
        .target(
            name: "FilesSupport",
            dependencies: [
                "AppStorageKeys",
                "ClientCertificateFeature",
                "CoreModels",
                "DesignSystem",
                "FilesClient",
                "FolderPickerFeature",
                "Localization",
                "NetworkClient",
                "ShareUploads",
                .product(name: "ComposableArchitecture", package: "swift-composable-architecture"),
            ],
            swiftSettings: [.swiftLanguageMode(.v6)]
        ),
    ]
)
