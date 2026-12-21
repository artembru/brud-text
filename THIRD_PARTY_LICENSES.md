# Third-party licenses

Each dependency or reused source file is listed here when it is added, with
its name, source URL, license and notice. Versions are pinned in
`Packages/EditorKit/Package.swift`; see decision 0005.

| Component | Source | License | Used for |
| --- | --- | --- | --- |
| SwiftTreeSitter 0.10.0 | https://github.com/tree-sitter/swift-tree-sitter | BSD-3-Clause, Copyright (c) 2021, Chime | Parsing and queries for highlighting |
| tree-sitter 0.25.10 | https://github.com/tree-sitter/tree-sitter | MIT, Copyright (c) 2018 Max Brunsfeld | Parser runtime |
| tree-sitter-markdown 0.5.4 | https://github.com/tree-sitter-grammars/tree-sitter-markdown | MIT, Copyright (c) 2021 Matthias Deiml | Markdown grammars and highlight queries |

The full license texts ship with each package's source and must be included in
the app's acknowledgements before the first release (G5).
