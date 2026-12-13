// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "AppKitUtils",
    platforms: [.iOS(.v18), .macOS(.v15)],
    products: [
        .library(name: "AppKitUtils", targets: ["AppKitUtils"]),
    ],
    targets: [
        .target(
            name: "AppKitUtils",
            swiftSettings: [.swiftLanguageMode(.v6)]
        ),
    ]
)
