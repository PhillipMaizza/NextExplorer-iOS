// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "SwiftUIUtils",
    platforms: [.iOS(.v18), .macOS(.v15)],
    products: [
        .library(name: "SwiftUIUtils", targets: ["SwiftUIUtils"]),
    ],
    dependencies: [
        .package(path: "../FoundationUtils"),
    ],
    targets: [
        .target(
            name: "SwiftUIUtils",
            dependencies: ["FoundationUtils"],
            swiftSettings: [.swiftLanguageMode(.v6)]
        ),
        .testTarget(
            name: "SwiftUIUtilsTests",
            dependencies: ["SwiftUIUtils"],
            swiftSettings: [.swiftLanguageMode(.v6)]
        ),
    ]
)
