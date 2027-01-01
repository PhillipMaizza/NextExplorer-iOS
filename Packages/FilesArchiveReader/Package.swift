// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "FilesArchiveReader",
    platforms: [.iOS(.v18), .macOS(.v15)],
    products: [
        .library(name: "FilesArchiveReader", targets: ["FilesArchiveReader"]),
    ],
    dependencies: [
        .package(path: "../CoreModels"),
        .package(path: "../TestUtils"),
        .package(url: "https://github.com/weichsel/ZIPFoundation", from: "0.9.21"),
        .package(url: "https://github.com/mtgto/Unrar.swift", from: "0.5.4"),
    ],
    targets: [
        .target(
            name: "FilesArchiveReader",
            dependencies: [
                "CoreModels",
                // On device listing because the server has no listing only endpoint (`POST
                // /api/files/zip/extract` fully unpacks to disk).
                .product(name: "ZIPFoundation", package: "ZIPFoundation"),
                .product(name: "Unrar", package: "Unrar.swift"),
            ],
            swiftSettings: [.swiftLanguageMode(.v6)]
        ),
        .testTarget(
            name: "FilesArchiveReaderTests",
            dependencies: [
                "FilesArchiveReader",
                "TestUtils",
                .product(name: "ZIPFoundation", package: "ZIPFoundation"),
            ],
            swiftSettings: [.swiftLanguageMode(.v6)]
        ),
    ]
)
