// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "AppStorageKeys",
    platforms: [.iOS(.v18), .macOS(.v15)],
    products: [
        .library(name: "AppStorageKeys", targets: ["AppStorageKeys"]),
    ],
    dependencies: [
        .package(path: "../TestUtils"),
    ],
    targets: [
        .target(name: "AppStorageKeys", swiftSettings: [.swiftLanguageMode(.v6)]),
        .testTarget(
            name: "AppStorageKeysTests",
            dependencies: ["AppStorageKeys", "TestUtils"],
            swiftSettings: [.swiftLanguageMode(.v6)]
        ),
    ]
)
