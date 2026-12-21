// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "EditorKit",
    platforms: [.macOS(.v15)],
    products: [
        .library(name: "EditorKit", targets: ["EditorKit"]),
        .executable(name: "EditorBenchmarks", targets: ["EditorBenchmarks"]),
    ],
    dependencies: [
        .package(path: "../ThemeKit"),
        .package(path: "../MarkdownKit"),
        .package(url: "https://github.com/tree-sitter/swift-tree-sitter", exact: "0.10.0"),
        // Grammars for highlighting other languages (C7; decision 0007). Their
        // packages refer to the runtime under an old address only in tests, so
        // no second copy of it is pulled in.
        .package(url: "https://github.com/tree-sitter/tree-sitter-json", exact: "0.24.8"),
        .package(url: "https://github.com/tree-sitter/tree-sitter-html", exact: "0.23.2"),
        .package(url: "https://github.com/tree-sitter-grammars/tree-sitter-toml", exact: "0.7.0"),
        .package(url: "https://github.com/tree-sitter/tree-sitter-css", exact: "0.23.2"),
        .package(url: "https://github.com/tree-sitter-grammars/tree-sitter-yaml", exact: "0.7.0"),
        .package(url: "https://github.com/tree-sitter/tree-sitter-javascript", exact: "0.23.1"),
        .package(url: "https://github.com/tree-sitter/tree-sitter-python", exact: "0.23.6"),
        .package(url: "https://github.com/tree-sitter/tree-sitter-typescript", exact: "0.23.2"),
        .package(url: "https://github.com/tree-sitter/tree-sitter-bash", exact: "0.25.1"),
        // Tag 0.7.4-with-generated-files is the release that includes the generated parser.
        .package(
            url: "https://github.com/alex-pinkus/tree-sitter-swift",
            revision: "82bb3a533e0801fd2bbaa11dc49676e10bf41948"
        ),
        // The generated SQL parser is published only on the gh-pages branch; pinned to one commit.
        .package(
            url: "https://github.com/DerekStride/tree-sitter-sql",
            revision: "df94628d6880d4850573bd8e632959b118c457de"
        ),
    ],
    targets: [
        .target(
            name: "EditorKit",
            dependencies: [
                "ThemeKit",
                "MarkdownKit",
                .product(name: "SwiftTreeSitter", package: "swift-tree-sitter"),
                .product(name: "TreeSitterJSON", package: "tree-sitter-json"),
                .product(name: "TreeSitterHTML", package: "tree-sitter-html"),
                .product(name: "TreeSitterTOML", package: "tree-sitter-toml"),
                .product(name: "TreeSitterCSS", package: "tree-sitter-css"),
                .product(name: "TreeSitterYAML", package: "tree-sitter-yaml"),
                .product(name: "TreeSitterJavaScript", package: "tree-sitter-javascript"),
                .product(name: "TreeSitterPython", package: "tree-sitter-python"),
                .product(name: "TreeSitterTypeScript", package: "tree-sitter-typescript"),
                .product(name: "TreeSitterBash", package: "tree-sitter-bash"),
                .product(name: "TreeSitterSwift", package: "tree-sitter-swift"),
                .product(name: "TreeSitterSql", package: "tree-sitter-sql"),
            ]
        ),
        .executableTarget(name: "EditorBenchmarks", dependencies: ["EditorKit", "ThemeKit"]),
        .testTarget(name: "EditorKitTests", dependencies: ["EditorKit"]),
    ]
)
