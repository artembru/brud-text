# Third-party licenses

Each dependency or reused source file is listed here when it is added, with
its name, source URL, license and notice. Versions are pinned in
the packages' `Package.swift` files; see decisions 0005 and 0007.

| Component | Source | License | Used for |
| --- | --- | --- | --- |
| SwiftTreeSitter 0.10.0 | https://github.com/tree-sitter/swift-tree-sitter | BSD-3-Clause, Copyright (c) 2021, Chime | Parsing and queries for highlighting |
| tree-sitter 0.25.10 | https://github.com/tree-sitter/tree-sitter | MIT, Copyright (c) 2018 Max Brunsfeld | Parser runtime |
| tree-sitter-json 0.24.8 | https://github.com/tree-sitter/tree-sitter-json | MIT, Copyright (c) 2014 Max Brunsfeld | Highlighting |
| tree-sitter-html 0.23.2 | https://github.com/tree-sitter/tree-sitter-html | MIT, Copyright (c) 2014 Max Brunsfeld | Highlighting |
| tree-sitter-toml 0.7.0 | https://github.com/tree-sitter-grammars/tree-sitter-toml | MIT, Copyright (c) Ika <ikatyang@gmail.com> (https://github.com/ikatyang) | Highlighting |
| tree-sitter-css 0.23.2 | https://github.com/tree-sitter/tree-sitter-css | MIT, Copyright (c) 2018 Max Brunsfeld | Highlighting |
| tree-sitter-yaml 0.7.0 | https://github.com/tree-sitter-grammars/tree-sitter-yaml | MIT, Copyright (c) 2024 tree-sitter-grammars contributors | Highlighting |
| tree-sitter-javascript 0.23.1 | https://github.com/tree-sitter/tree-sitter-javascript | MIT, Copyright (c) 2014 Max Brunsfeld | Highlighting |
| tree-sitter-python 0.23.6 | https://github.com/tree-sitter/tree-sitter-python | MIT, Copyright (c) 2016 Max Brunsfeld | Highlighting |
| tree-sitter-typescript 0.23.2 | https://github.com/tree-sitter/tree-sitter-typescript | MIT, Copyright (c) 2017 Max Brunsfeld | Highlighting |
| tree-sitter-bash 0.25.1 | https://github.com/tree-sitter/tree-sitter-bash | MIT, Copyright (c) 2017 Max Brunsfeld | Highlighting |
| tree-sitter-swift 82bb3a5 | https://github.com/alex-pinkus/tree-sitter-swift | MIT, Copyright (c) 2021 alex-pinkus | Highlighting |
| tree-sitter-sql df94628 | https://github.com/DerekStride/tree-sitter-sql | MIT, Copyright (c) 2021 Derek Stride | Highlighting |
| tree-sitter-markdown 0.5.4 | https://github.com/tree-sitter-grammars/tree-sitter-markdown | MIT, Copyright (c) 2021 Matthias Deiml | Markdown grammars and highlight queries |

The full license texts ship with each package's source and must be included in
the app's acknowledgements before the first release (G5).
