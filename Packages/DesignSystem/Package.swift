// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "DesignSystem",
    platforms: [.iOS(.v18), .macOS(.v15)],
    products: [
        .library(name: "DesignSystem", targets: ["DesignSystem"]),
    ],
    dependencies: [
        .package(path: "../TestUtils"),
        .package(path: "../NXTUtils"),
        .package(path: "../AppStorageKeys"),
        .package(path: "../Localization"),
        .package(path: "../CoreModels"),
    ],
    targets: [
        .target(
            name: "DesignSystem",
            dependencies: [
                "AppStorageKeys", "Localization", "CoreModels",
                .product(name: "NXTSwiftUI", package: "NXTUtils"),
                .product(name: "NXTAppKit", package: "NXTUtils", condition: .when(platforms: [.macOS])),
            ],
            resources: [
                .process("Resources/Colors.xcassets"),
                .process("Resources/Images.xcassets"),
                .copy("Resources/Fonts"),
            ],
            swiftSettings: [.swiftLanguageMode(.v6)]
        ),
        .testTarget(
            name: "DesignSystemTests",
            dependencies: ["TestUtils", "DesignSystem"],
            swiftSettings: [.swiftLanguageMode(.v6)]
        ),
    ]
)
