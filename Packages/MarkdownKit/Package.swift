// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "MarkdownKit",
    platforms: [.macOS(.v15)],
    products: [
        .library(name: "MarkdownKit", targets: ["MarkdownKit"]),
    ],
    dependencies: [
        .package(path: "../ThemeKit"),
        // Parsing for highlighting and rich mode; see docs/decisions/0005-tree-sitter-highlighting.md.
        .package(url: "https://github.com/tree-sitter/swift-tree-sitter", exact: "0.10.0"),
        .package(url: "https://github.com/tree-sitter-grammars/tree-sitter-markdown", exact: "0.5.4"),
    ],
    targets: [
        .target(
            name: "MarkdownKit",
            dependencies: [
                "ThemeKit",
                .product(name: "SwiftTreeSitter", package: "swift-tree-sitter"),
                .product(name: "TreeSitterMarkdown", package: "tree-sitter-markdown"),
            ]
        ),
        .testTarget(name: "MarkdownKitTests", dependencies: ["MarkdownKit"]),
    ]
)
