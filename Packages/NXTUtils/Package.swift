// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "NXTUtils",
    platforms: [.iOS(.v18), .macOS(.v15)],
    products: [
        .library(name: "NXTFoundation", targets: ["NXTFoundation"]),
        .library(name: "NXTSwiftUI", targets: ["NXTSwiftUI"]),
        .library(name: "NXTAppKit", targets: ["NXTAppKit"]),
    ],
    targets: [
        .target(
            name: "NXTFoundation",
            swiftSettings: [.swiftLanguageMode(.v6)]
        ),
        .target(
            name: "NXTSwiftUI",
            dependencies: ["NXTFoundation"],
            swiftSettings: [.swiftLanguageMode(.v6)]
        ),
        .target(
            name: "NXTAppKit",
            swiftSettings: [.swiftLanguageMode(.v6)]
        ),
        .testTarget(
            name: "NXTFoundationTests",
            dependencies: ["NXTFoundation"],
            swiftSettings: [.swiftLanguageMode(.v6)]
        ),
        .testTarget(
            name: "NXTSwiftUITests",
            dependencies: ["NXTSwiftUI"],
            swiftSettings: [.swiftLanguageMode(.v6)]
        ),
    ]
)
