// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "FilesFeature",
    platforms: [.iOS(.v18), .macOS(.v15)],
    products: [
        .library(name: "FilesFeature", targets: ["FilesFeature"]),
    ],
    dependencies: [
        .package(path: "../SampleData"),
        .package(path: "../NXTUtils"),
        .package(path: "../TestUtils"),
        .package(path: "../AppStorageKeys"),
        .package(path: "../ClientCertificateFeature"),
        .package(path: "../CoreModels"),
        .package(path: "../FilesArchiveReader"),
        .package(path: "../FilesClient"),
        .package(path: "../FilesSettings"),
        .package(path: "../FilesSupport"),
        .package(path: "../FilesTextViewer"),
        .package(path: "../FolderPickerFeature"),
        .package(path: "../ShareUploads"),
        .package(path: "../NetworkClient"),
        .package(path: "../DesignSystem"),
        .package(path: "../Localization"),
        .package(url: "https://github.com/pointfreeco/swift-composable-architecture", from: "1.17.0"),
        // Direct pin so the test target can reach `DependenciesTestSupport` (the `.dependencies`
        // test trait): it ships in swift-dependencies, which TCA already pulls in transitively.
        .package(url: "https://github.com/pointfreeco/swift-dependencies", from: "1.9.0"),
        // libvlc (VideoLAN) as a binary xcframework, for the video/audio containers and codecs
        // AVFoundation can't decode (avi, webm, mkv, wmv, flv, mpg, mpeg; ogg, opus, wma):
        // parity with the web client's player.
        .package(url: "https://github.com/tylerjonesio/vlckit-spm", exact: "3.6.0"),
    ],
    targets: [
        .target(
            name: "FilesPermissions",
            dependencies: [
                "SampleData",
                .product(name: "NXTFoundation", package: "NXTUtils"),
                "CoreModels",
                "FilesClient",
                "NetworkClient",
                "DesignSystem",
                "Localization",
                .product(name: "ComposableArchitecture", package: "swift-composable-architecture"),
            ],
            swiftSettings: [.swiftLanguageMode(.v6)]
        ),
        .target(
            name: "FilesFeature",
            dependencies: [
                "SampleData",
                .product(name: "NXTSwiftUI", package: "NXTUtils"),
                .product(name: "NXTFoundation", package: "NXTUtils"),
                .product(name: "NXTAppKit", package: "NXTUtils", condition: .when(platforms: [.macOS])),
                "FilesArchiveReader",
                "FilesPermissions",
                "FilesSettings",
                "FilesSupport",
                "FilesTextViewer",
                "AppStorageKeys",
                "ClientCertificateFeature",
                "CoreModels",
                "FilesClient",
                "FolderPickerFeature",
                "ShareUploads",
                "NetworkClient",
                "DesignSystem",
                "Localization",
                .product(name: "ComposableArchitecture", package: "swift-composable-architecture"),
                .product(name: "VLCKitSPM", package: "vlckit-spm"),
            ],
            swiftSettings: [.swiftLanguageMode(.v6)],
            // SwiftUI's VideoPlayer wraps AVKit's player view, but on macOS 27 its overlay no
            // longer loads AVKit itself and nothing links it automatically: opening a video
            // crashed unless something else had loaded AVKit first.
            linkerSettings: [.linkedFramework("AVKit")]
        ),
        .testTarget(
            name: "FilesFeatureTests",
            dependencies: [
                .product(name: "NXTFoundation", package: "NXTUtils"),
                "SampleData",
                .product(name: "NXTSwiftUI", package: "NXTUtils"),
                .product(name: "NXTAppKit", package: "NXTUtils", condition: .when(platforms: [.macOS])),
                "FilesPermissions",
                "TestUtils",
                "FilesFeature",
                .product(name: "FilesArchiveReader", package: "FilesArchiveReader"),
                .product(name: "FilesSettings", package: "FilesSettings"),
                .product(name: "FilesSupport", package: "FilesSupport"),
                .product(name: "FilesTextViewer", package: "FilesTextViewer"),
                .product(name: "FilesSupportTestSupport", package: "FilesSupport"),
                .product(name: "ClientCertificateFeature", package: "ClientCertificateFeature"),
                .product(name: "DesignSystem", package: "DesignSystem"),
                .product(name: "Localization", package: "Localization"),
                .product(name: "FilesClient", package: "FilesClient"),
                .product(name: "FolderPickerFeature", package: "FolderPickerFeature"),
                .product(name: "NetworkClient", package: "NetworkClient"),
                .product(name: "ShareUploads", package: "ShareUploads"),
                .product(name: "ComposableArchitecture", package: "swift-composable-architecture"),
                .product(name: "DependenciesTestSupport", package: "swift-dependencies"),
            ],
            resources: [.copy("Fixtures")],
            swiftSettings: [.swiftLanguageMode(.v6)]
        ),
    ]
)
