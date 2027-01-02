// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "FilesTrash",
    platforms: [.iOS(.v18), .macOS(.v15)],
    products: [
        .library(name: "FilesTrash", targets: ["FilesTrash"]),
    ],
    dependencies: [
        .package(path: "../SampleData"),
        .package(path: "../NXTUtils"),
        .package(path: "../CoreModels"),
        .package(path: "../DesignSystem"),
        .package(path: "../FilesClient"),
        .package(path: "../FilesSupport"),
        .package(path: "../AppStorageKeys"),
        .package(path: "../FilesTextViewer"),
        .package(path: "../FolderPickerFeature"),
        .package(path: "../Localization"),
        .package(path: "../TestUtils"),
        .package(url: "https://github.com/pointfreeco/swift-composable-architecture", from: "1.17.0"),
    ],
    targets: [
        .target(
            name: "FilesTrash",
            dependencies: [
                "SampleData",
                .product(name: "NXTSwiftUI", package: "NXTUtils"),
                .product(name: "NXTFoundation", package: "NXTUtils"),
                "CoreModels",
                "DesignSystem",
                "FilesClient",
                "FilesSupport",
                "AppStorageKeys",
                "FilesTextViewer",
                "FolderPickerFeature",
                "Localization",
                .product(name: "ComposableArchitecture", package: "swift-composable-architecture"),
            ],
            swiftSettings: [.swiftLanguageMode(.v6)]
        ),
        .testTarget(
            name: "FilesTrashTests",
            dependencies: [
                "FilesTrash",
                .product(name: "NXTFoundation", package: "NXTUtils"),
                "CoreModels",
                "DesignSystem",
                "FilesClient",
                "FilesSupport",
                "FolderPickerFeature",
                .product(name: "FilesSupportTestSupport", package: "FilesSupport"),
                "Localization",
                "TestUtils",
                .product(name: "ReducerLaws", package: "TestUtils"),
                .product(name: "ComposableArchitecture", package: "swift-composable-architecture"),
            ],
            swiftSettings: [.swiftLanguageMode(.v6)]
        ),
    ]
)
