// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "TestUtils",
    platforms: [.iOS(.v18), .macOS(.v15)],
    products: [
        .library(name: "TestUtils", targets: ["TestUtils"]),
        .library(name: "ReducerLaws", targets: ["ReducerLaws"]),
    ],
    dependencies: [
        .package(path: "../SampleData"),
        .package(url: "https://github.com/pointfreeco/swift-composable-architecture", from: "1.17.0"),
        .package(url: "https://github.com/pointfreeco/swift-dependencies", from: "1.9.0"),
        .package(url: "https://github.com/pointfreeco/swift-sharing", from: "2.0.0"),
    ],
    targets: [
        .target(
            name: "TestUtils",
            dependencies: [
                "SampleData",
                .product(name: "Dependencies", package: "swift-dependencies"),
                .product(name: "Sharing", package: "swift-sharing"),
            ],
            swiftSettings: [.swiftLanguageMode(.v6)]
        ),
        .target(
            name: "ReducerLaws",
            dependencies: [
                "TestUtils",
                .product(name: "ComposableArchitecture", package: "swift-composable-architecture"),
            ],
            swiftSettings: [.swiftLanguageMode(.v6)]
        ),
        .testTarget(
            name: "ReducerLawsTests",
            dependencies: ["ReducerLaws", "TestUtils"],
            swiftSettings: [.swiftLanguageMode(.v6)]
        ),
    ]
)
