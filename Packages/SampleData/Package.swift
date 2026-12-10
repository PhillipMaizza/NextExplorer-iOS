// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "SampleData",
    platforms: [.iOS(.v18), .macOS(.v15)],
    products: [
        .library(name: "SampleData", targets: ["SampleData"]),
    ],
    targets: [
        .target(name: "SampleData", swiftSettings: [.swiftLanguageMode(.v6)]),
    ]
)
