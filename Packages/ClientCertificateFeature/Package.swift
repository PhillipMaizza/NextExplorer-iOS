// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "ClientCertificateFeature",
    platforms: [.iOS(.v18), .macOS(.v15)],
    products: [
        .library(name: "ClientCertificateFeature", targets: ["ClientCertificateFeature"]),
    ],
    dependencies: [
        .package(path: "../CoreModels"),
        .package(path: "../TestUtils"),
        .package(path: "../NetworkClient"),
        .package(path: "../FilesClient"),
        .package(path: "../DesignSystem"),
        .package(path: "../Localization"),
        .package(url: "https://github.com/pointfreeco/swift-composable-architecture", from: "1.17.0"),
    ],
    targets: [
        .target(
            name: "ClientCertificateFeature",
            dependencies: [
                "CoreModels",
                "NetworkClient",
                "FilesClient",
                "DesignSystem",
                "Localization",
                .product(name: "ComposableArchitecture", package: "swift-composable-architecture"),
            ],
            swiftSettings: [.swiftLanguageMode(.v6)]
        ),
        .testTarget(
            name: "ClientCertificateFeatureTests",
            dependencies: [
                "CoreModels",
                "TestUtils",
                .product(name: "ReducerLaws", package: "TestUtils"),
                "ClientCertificateFeature",
                "FilesClient",
                .product(name: "ComposableArchitecture", package: "swift-composable-architecture"),
            ],
            swiftSettings: [.swiftLanguageMode(.v6)]
        ),
    ]
)
