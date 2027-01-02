// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "FilesMediaPlayer",
    platforms: [.iOS(.v18), .macOS(.v15)],
    products: [
        .library(name: "FilesMediaPlayer", targets: ["FilesMediaPlayer"]),
    ],
    dependencies: [
        .package(path: "../DesignSystem"),
        .package(path: "../Localization"),
        .package(path: "../NXTUtils"),
        // libvlc (VideoLAN) as a binary xcframework, for the video/audio containers and codecs
        // AVFoundation can't decode (avi, webm, mkv, wmv, flv, mpg, mpeg; ogg, opus, wma):
        // parity with the web client's player.
        .package(url: "https://github.com/tylerjonesio/vlckit-spm", exact: "3.6.0"),
    ],
    targets: [
        .target(
            name: "FilesMediaPlayer",
            dependencies: [
                "DesignSystem",
                "Localization",
                .product(name: "NXTSwiftUI", package: "NXTUtils"),
                .product(name: "VLCKitSPM", package: "vlckit-spm"),
            ],
            swiftSettings: [.swiftLanguageMode(.v6)],
            // SwiftUI's VideoPlayer wraps AVKit's player view, but on macOS 27 its overlay no
            // longer loads AVKit itself and nothing links it automatically: opening a video
            // crashed unless something else had loaded AVKit first.
            linkerSettings: [.linkedFramework("AVKit")]
        ),
        .testTarget(
            name: "FilesMediaPlayerTests",
            dependencies: ["FilesMediaPlayer", "Localization"],
            swiftSettings: [.swiftLanguageMode(.v6)]
        ),
    ]
)
