// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "FilesTransfers",
    platforms: [.iOS(.v18), .macOS(.v15)],
    products: [
        .library(name: "FilesTransfers", targets: ["FilesTransfers"]),
    ],
    dependencies: [
        .package(path: "../SampleData"),
        .package(path: "../NXTUtils"),
        .package(path: "../CoreModels"),
        .package(path: "../DesignSystem"),
        .package(path: "../FilesClient"),
        .package(path: "../NetworkClient"),
        .package(path: "../FilesSettings"),
        .package(path: "../FilesSupport"),
        .package(path: "../FolderPickerFeature"),
        .package(path: "../ShareUploads"),
        .package(path: "../Localization"),
        .package(path: "../TestUtils"),
        .package(url: "https://github.com/pointfreeco/swift-composable-architecture", from: "1.17.0"),
    ],
    targets: [
        .target(
            name: "FilesTransfers",
            dependencies: [
                "SampleData",
                .product(name: "NXTFoundation", package: "NXTUtils"),
                .product(name: "NXTSwiftUI", package: "NXTUtils"),
                "CoreModels",
                "DesignSystem",
                "FilesClient",
                "NetworkClient",
                "FilesSettings",
                "FilesSupport",
                "FolderPickerFeature",
                "Localization",
                "ShareUploads",
                .product(name: "ComposableArchitecture", package: "swift-composable-architecture"),
            ],
            swiftSettings: [.swiftLanguageMode(.v6)]
        ),
        .testTarget(
            name: "FilesTransfersTests",
            dependencies: [
                "FilesTransfers",
                "CoreModels",
                "DesignSystem",
                "NetworkClient",
                "FilesClient",
                "FilesSettings",
                "FilesSupport",
                .product(name: "FilesSupportTestSupport", package: "FilesSupport"),
                "Localization",
                "ShareUploads",
                "TestUtils",
                .product(name: "ComposableArchitecture", package: "swift-composable-architecture"),
            ],
            swiftSettings: [.swiftLanguageMode(.v6)]
        ),
    ]
)
