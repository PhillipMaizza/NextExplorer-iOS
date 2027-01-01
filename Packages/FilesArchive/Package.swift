// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "FilesArchive",
    platforms: [.iOS(.v18), .macOS(.v15)],
    products: [
        .library(name: "FilesArchive", targets: ["FilesArchive"]),
    ],
    dependencies: [
        .package(path: "../AppStorageKeys"),
        .package(path: "../SampleData"),
        .package(path: "../CoreModels"),
        .package(path: "../DesignSystem"),
        .package(path: "../FilesArchiveReader"),
        .package(path: "../FilesClient"),
        .package(path: "../FilesSupport"),
        .package(path: "../FilesTextViewer"),
        .package(path: "../Localization"),
        .package(path: "../NXTUtils"),
        .package(path: "../NetworkClient"),
        .package(path: "../ShareUploads"),
        .package(path: "../TestUtils"),
        .package(url: "https://github.com/pointfreeco/swift-composable-architecture", from: "1.17.0"),
        .package(url: "https://github.com/pointfreeco/swift-dependencies", from: "1.9.0"),
    ],
    targets: [
        .target(
            name: "FilesArchive",
            dependencies: [
                "SampleData",
                "CoreModels",
                "AppStorageKeys",
                "DesignSystem",
                "FilesArchiveReader",
                "FilesClient",
                "FilesSupport",
                "FilesTextViewer",
                "Localization",
                "NetworkClient",
                "ShareUploads",
                .product(name: "NXTFoundation", package: "NXTUtils"),
                .product(name: "ComposableArchitecture", package: "swift-composable-architecture"),
                .product(name: "Dependencies", package: "swift-dependencies"),
                .product(name: "DependenciesMacros", package: "swift-dependencies"),
            ],
            swiftSettings: [.swiftLanguageMode(.v6)]
        ),
        .testTarget(
            name: "FilesArchiveTests",
            dependencies: [
                "FilesArchive",
                "CoreModels",
                "FilesArchiveReader",
                "FilesClient",
                "Localization",
                "NetworkClient",
                "TestUtils",
                .product(name: "ComposableArchitecture", package: "swift-composable-architecture"),
            ],
            swiftSettings: [.swiftLanguageMode(.v6)]
        ),
    ]
)
