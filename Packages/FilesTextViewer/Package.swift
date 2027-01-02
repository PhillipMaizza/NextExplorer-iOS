// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "FilesTextViewer",
    platforms: [.iOS(.v18), .macOS(.v15)],
    products: [
        .library(name: "FilesTextViewer", targets: ["FilesTextViewer"]),
    ],
    dependencies: [
        .package(path: "../DesignSystem"),
        .package(path: "../NXTUtils"),
        .package(path: "../TestUtils"),
        .package(url: "https://github.com/pointfreeco/swift-dependencies", from: "1.9.0"),
        .package(url: "https://github.com/simonbs/Runestone", from: "0.5.2"),
        .package(url: "https://github.com/simonbs/TreeSitterLanguages", from: "0.1.10"),
        // Runestone's own tree sitter; the macOS editor drives it directly (Runestone is UIKit only).
        // Releases follow the Swift toolchain (0.9 shipped with Swift 6.4), cut on a release
        // branch with a proper semver tag.
        .package(url: "https://github.com/tree-sitter/tree-sitter", .upToNextMinor(from: "0.20.9")),
        .package(url: "https://github.com/apple/swift-markdown", from: "0.9.0"),
    ],
    targets: [
        .target(
            name: "FilesTextViewer",
            dependencies: [
                "DesignSystem",
                .product(name: "NXTFoundation", package: "NXTUtils"),
                .product(name: "Dependencies", package: "swift-dependencies"),
                .product(name: "Markdown", package: "swift-markdown"),
                .product(name: "Runestone", package: "Runestone", condition: .when(platforms: [.iOS])),
                // Curated to the code/text kinds `FileTypeIcon`'s badge table already covers:
                // TreeSitterLanguages has 70+, most of which this app never encounters.
                .product(
                    name: "TreeSitterJSONRunestone",
                    package: "TreeSitterLanguages",
                    condition: .when(platforms: [.iOS])
                ),
                .product(
                    name: "TreeSitterJavaScriptRunestone",
                    package: "TreeSitterLanguages",
                    condition: .when(platforms: [.iOS])
                ),
                .product(
                    name: "TreeSitterTypeScriptRunestone",
                    package: "TreeSitterLanguages",
                    condition: .when(platforms: [.iOS])
                ),
                .product(
                    name: "TreeSitterTSXRunestone",
                    package: "TreeSitterLanguages",
                    condition: .when(platforms: [.iOS])
                ),
                .product(
                    name: "TreeSitterHTMLRunestone",
                    package: "TreeSitterLanguages",
                    condition: .when(platforms: [.iOS])
                ),
                .product(
                    name: "TreeSitterCSSRunestone",
                    package: "TreeSitterLanguages",
                    condition: .when(platforms: [.iOS])
                ),
                .product(
                    name: "TreeSitterSCSSRunestone",
                    package: "TreeSitterLanguages",
                    condition: .when(platforms: [.iOS])
                ),
                .product(
                    name: "TreeSitterPythonRunestone",
                    package: "TreeSitterLanguages",
                    condition: .when(platforms: [.iOS])
                ),
                .product(
                    name: "TreeSitterRubyRunestone",
                    package: "TreeSitterLanguages",
                    condition: .when(platforms: [.iOS])
                ),
                .product(
                    name: "TreeSitterPHPRunestone",
                    package: "TreeSitterLanguages",
                    condition: .when(platforms: [.iOS])
                ),
                .product(
                    name: "TreeSitterGoRunestone",
                    package: "TreeSitterLanguages",
                    condition: .when(platforms: [.iOS])
                ),
                .product(
                    name: "TreeSitterRustRunestone",
                    package: "TreeSitterLanguages",
                    condition: .when(platforms: [.iOS])
                ),
                .product(
                    name: "TreeSitterJavaRunestone",
                    package: "TreeSitterLanguages",
                    condition: .when(platforms: [.iOS])
                ),
                .product(
                    name: "TreeSitterCRunestone",
                    package: "TreeSitterLanguages",
                    condition: .when(platforms: [.iOS])
                ),
                .product(
                    name: "TreeSitterCPPRunestone",
                    package: "TreeSitterLanguages",
                    condition: .when(platforms: [.iOS])
                ),
                .product(
                    name: "TreeSitterCSharpRunestone",
                    package: "TreeSitterLanguages",
                    condition: .when(platforms: [.iOS])
                ),
                .product(
                    name: "TreeSitterSQLRunestone",
                    package: "TreeSitterLanguages",
                    condition: .when(platforms: [.iOS])
                ),
                .product(
                    name: "TreeSitterYAMLRunestone",
                    package: "TreeSitterLanguages",
                    condition: .when(platforms: [.iOS])
                ),
                .product(
                    name: "TreeSitterTOMLRunestone",
                    package: "TreeSitterLanguages",
                    condition: .when(platforms: [.iOS])
                ),
                .product(
                    name: "TreeSitterMarkdownRunestone",
                    package: "TreeSitterLanguages",
                    condition: .when(platforms: [.iOS])
                ),
                .product(
                    name: "TreeSitterBashRunestone",
                    package: "TreeSitterLanguages",
                    condition: .when(platforms: [.iOS])
                ),
                .product(
                    name: "TreeSitterSwiftRunestone",
                    package: "TreeSitterLanguages",
                    condition: .when(platforms: [.iOS])
                ),
                .product(name: "TreeSitter", package: "tree-sitter", condition: .when(platforms: [.macOS])),
                .product(name: "TreeSitterJSON", package: "TreeSitterLanguages", condition: .when(platforms: [.macOS])),
                .product(
                    name: "TreeSitterJSONQueries",
                    package: "TreeSitterLanguages",
                    condition: .when(platforms: [.macOS])
                ),
                .product(
                    name: "TreeSitterJavaScript",
                    package: "TreeSitterLanguages",
                    condition: .when(platforms: [.macOS])
                ),
                .product(
                    name: "TreeSitterJavaScriptQueries",
                    package: "TreeSitterLanguages",
                    condition: .when(platforms: [.macOS])
                ),
                .product(
                    name: "TreeSitterTypeScript",
                    package: "TreeSitterLanguages",
                    condition: .when(platforms: [.macOS])
                ),
                .product(
                    name: "TreeSitterTypeScriptQueries",
                    package: "TreeSitterLanguages",
                    condition: .when(platforms: [.macOS])
                ),
                .product(name: "TreeSitterTSX", package: "TreeSitterLanguages", condition: .when(platforms: [.macOS])),
                .product(
                    name: "TreeSitterTSXQueries",
                    package: "TreeSitterLanguages",
                    condition: .when(platforms: [.macOS])
                ),
                .product(name: "TreeSitterHTML", package: "TreeSitterLanguages", condition: .when(platforms: [.macOS])),
                .product(
                    name: "TreeSitterHTMLQueries",
                    package: "TreeSitterLanguages",
                    condition: .when(platforms: [.macOS])
                ),
                .product(name: "TreeSitterCSS", package: "TreeSitterLanguages", condition: .when(platforms: [.macOS])),
                .product(
                    name: "TreeSitterCSSQueries",
                    package: "TreeSitterLanguages",
                    condition: .when(platforms: [.macOS])
                ),
                .product(name: "TreeSitterSCSS", package: "TreeSitterLanguages", condition: .when(platforms: [.macOS])),
                .product(
                    name: "TreeSitterSCSSQueries",
                    package: "TreeSitterLanguages",
                    condition: .when(platforms: [.macOS])
                ),
                .product(
                    name: "TreeSitterPython",
                    package: "TreeSitterLanguages",
                    condition: .when(platforms: [.macOS])
                ),
                .product(
                    name: "TreeSitterPythonQueries",
                    package: "TreeSitterLanguages",
                    condition: .when(platforms: [.macOS])
                ),
                .product(name: "TreeSitterRuby", package: "TreeSitterLanguages", condition: .when(platforms: [.macOS])),
                .product(
                    name: "TreeSitterRubyQueries",
                    package: "TreeSitterLanguages",
                    condition: .when(platforms: [.macOS])
                ),
                .product(name: "TreeSitterPHP", package: "TreeSitterLanguages", condition: .when(platforms: [.macOS])),
                .product(
                    name: "TreeSitterPHPQueries",
                    package: "TreeSitterLanguages",
                    condition: .when(platforms: [.macOS])
                ),
                .product(name: "TreeSitterGo", package: "TreeSitterLanguages", condition: .when(platforms: [.macOS])),
                .product(
                    name: "TreeSitterGoQueries",
                    package: "TreeSitterLanguages",
                    condition: .when(platforms: [.macOS])
                ),
                .product(name: "TreeSitterRust", package: "TreeSitterLanguages", condition: .when(platforms: [.macOS])),
                .product(
                    name: "TreeSitterRustQueries",
                    package: "TreeSitterLanguages",
                    condition: .when(platforms: [.macOS])
                ),
                .product(name: "TreeSitterJava", package: "TreeSitterLanguages", condition: .when(platforms: [.macOS])),
                .product(
                    name: "TreeSitterJavaQueries",
                    package: "TreeSitterLanguages",
                    condition: .when(platforms: [.macOS])
                ),
                .product(name: "TreeSitterC", package: "TreeSitterLanguages", condition: .when(platforms: [.macOS])),
                .product(
                    name: "TreeSitterCQueries",
                    package: "TreeSitterLanguages",
                    condition: .when(platforms: [.macOS])
                ),
                .product(name: "TreeSitterCPP", package: "TreeSitterLanguages", condition: .when(platforms: [.macOS])),
                .product(
                    name: "TreeSitterCPPQueries",
                    package: "TreeSitterLanguages",
                    condition: .when(platforms: [.macOS])
                ),
                .product(
                    name: "TreeSitterCSharp",
                    package: "TreeSitterLanguages",
                    condition: .when(platforms: [.macOS])
                ),
                .product(
                    name: "TreeSitterCSharpQueries",
                    package: "TreeSitterLanguages",
                    condition: .when(platforms: [.macOS])
                ),
                .product(name: "TreeSitterSQL", package: "TreeSitterLanguages", condition: .when(platforms: [.macOS])),
                .product(
                    name: "TreeSitterSQLQueries",
                    package: "TreeSitterLanguages",
                    condition: .when(platforms: [.macOS])
                ),
                .product(name: "TreeSitterYAML", package: "TreeSitterLanguages", condition: .when(platforms: [.macOS])),
                .product(
                    name: "TreeSitterYAMLQueries",
                    package: "TreeSitterLanguages",
                    condition: .when(platforms: [.macOS])
                ),
                .product(name: "TreeSitterTOML", package: "TreeSitterLanguages", condition: .when(platforms: [.macOS])),
                .product(
                    name: "TreeSitterTOMLQueries",
                    package: "TreeSitterLanguages",
                    condition: .when(platforms: [.macOS])
                ),
                .product(
                    name: "TreeSitterMarkdown",
                    package: "TreeSitterLanguages",
                    condition: .when(platforms: [.macOS])
                ),
                .product(
                    name: "TreeSitterMarkdownQueries",
                    package: "TreeSitterLanguages",
                    condition: .when(platforms: [.macOS])
                ),
                .product(name: "TreeSitterBash", package: "TreeSitterLanguages", condition: .when(platforms: [.macOS])),
                .product(
                    name: "TreeSitterBashQueries",
                    package: "TreeSitterLanguages",
                    condition: .when(platforms: [.macOS])
                ),
                .product(
                    name: "TreeSitterSwift",
                    package: "TreeSitterLanguages",
                    condition: .when(platforms: [.macOS])
                ),
                .product(
                    name: "TreeSitterSwiftQueries",
                    package: "TreeSitterLanguages",
                    condition: .when(platforms: [.macOS])
                ),
            ],
            swiftSettings: [.swiftLanguageMode(.v6)]
        ),
        .testTarget(
            name: "FilesTextViewerTests",
            dependencies: [
                "DesignSystem",
                "FilesTextViewer",
                "TestUtils",
                .product(name: "Dependencies", package: "swift-dependencies"),
            ],
            resources: [.copy("Fixtures")],
            swiftSettings: [.swiftLanguageMode(.v6)]
        ),
    ]
)
