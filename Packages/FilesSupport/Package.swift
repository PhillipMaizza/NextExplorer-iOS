// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "FilesSupport",
    platforms: [.iOS(.v18), .macOS(.v15)],
    products: [
        .library(name: "FilesSupport", targets: ["FilesSupport"]),
        .library(name: "FilesSupportTestSupport", targets: ["FilesSupportTestSupport"]),
    ],
    dependencies: [
        .package(path: "../SampleData"),
        .package(path: "../NXTUtils"),
        .package(path: "../AppStorageKeys"),
        .package(path: "../ClientCertificateFeature"),
        .package(path: "../CoreModels"),
        .package(path: "../DesignSystem"),
        .package(path: "../FilesClient"),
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
            name: "FilesSupport",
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
                "FolderPickerFeature",
                "Localization",
                "NetworkClient",
                "ShareUploads",
                .product(name: "ComposableArchitecture", package: "swift-composable-architecture"),
            ],
            swiftSettings: [.swiftLanguageMode(.v6)]
        ),
        .target(
            name: "FilesSupportTestSupport",
            dependencies: [
                "CoreModels",
                "FilesClient",
                "TestUtils",
                .product(name: "ReducerLaws", package: "TestUtils"),
            ],
            swiftSettings: [.swiftLanguageMode(.v6)]
        ),
        .testTarget(
            name: "FilesSupportTests",
            dependencies: [
                "FilesSupport",
                "TestUtils",
                .product(name: "ComposableArchitecture", package: "swift-composable-architecture"),
                .product(name: "DependenciesTestSupport", package: "swift-dependencies"),
            ],
            swiftSettings: [.swiftLanguageMode(.v6)]
        ),
    ]
)
