// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "FilesClient",
    platforms: [.iOS(.v18), .macOS(.v15)],
    products: [
        .library(name: "FilesClient", targets: ["FilesClient"]),
    ],
    dependencies: [
        .package(path: "../SampleData"),
        .package(path: "../NXTUtils"),
        .package(path: "../TestUtils"),
        .package(path: "../CoreModels"),
        .package(path: "../NetworkClient"),
        .package(path: "../Localization"),
        .package(url: "https://github.com/pointfreeco/swift-dependencies", from: "1.5.0"),
        .package(url: "https://github.com/pointfreeco/swift-sharing", from: "2.0.0"),
    ],
    targets: [
        .target(
            name: "FilesClient",
            dependencies: [
                "SampleData",
                .product(name: "NXTFoundation", package: "NXTUtils"),
                "CoreModels",
                "NetworkClient",
                "Localization",
                .product(name: "Sharing", package: "swift-sharing"),
                .product(name: "Dependencies", package: "swift-dependencies"),
                .product(name: "DependenciesMacros", package: "swift-dependencies"),
            ],
            swiftSettings: [.swiftLanguageMode(.v6)]
        ),
        .testTarget(
            name: "FilesClientTests",
            dependencies: [
                "SampleData",
                "TestUtils",
                "FilesClient",
                "NetworkClient",
                "Localization",
                .product(name: "Dependencies", package: "swift-dependencies"),
            ],
            resources: [.copy("Fixtures")],
            swiftSettings: [.swiftLanguageMode(.v6)]
        ),
    ]
)
