// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "FoundationUtils",
    platforms: [.iOS(.v18), .macOS(.v15)],
    products: [
        .library(name: "FoundationUtils", targets: ["FoundationUtils"]),
    ],
    targets: [
        .target(
            name: "FoundationUtils",
            swiftSettings: [.swiftLanguageMode(.v6)]
        ),
        .testTarget(
            name: "FoundationUtilsTests",
            dependencies: ["FoundationUtils"],
            swiftSettings: [.swiftLanguageMode(.v6)]
        ),
    ]
)
