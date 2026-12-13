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
        .package(path: "../AppKitUtils"),
        .package(path: "../SwiftUIUtils"),
        .package(path: "../AppStorageKeys"),
        .package(path: "../Localization"),
        .package(path: "../CoreModels"),
    ],
    targets: [
        .target(
            name: "DesignSystem",
            dependencies: [
                "AppStorageKeys", "Localization", "CoreModels", "SwiftUIUtils",
                .product(name: "AppKitUtils", package: "AppKitUtils", condition: .when(platforms: [.macOS])),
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
