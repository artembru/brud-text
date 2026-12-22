# Fixtures

Sample files for tests and benchmarks.

| Path | Holds |
| --- | --- |
| `markdown/blocks.md` | Every Markdown block and inline type the editor handles |
| `markdown/line-endings-crlf.md` | CR LF line endings |
| `markdown/utf8-bom.md` | A UTF-8 byte-order mark |
| `markdown/no-final-newline.md` | No line break at the end |
| `markdown/empty.md` | An empty file |
| `latex/article.tex` | Every LaTeX construct the highlighter knows |
| `code/` | A short sample in every other highlighted language, for the colour tests and the benchmark |
| `generated/` | Large files made by `scripts/make-fixtures.sh` (not committed) |

The large files are generated so the repository stays small:

```bash
scripts/make-fixtures.sh
```

| Generated file | Size |
| --- | --- |
| `generated/large-10k-lines.md` | Exactly 10,000 lines of Markdown |
| `generated/large-10k-lines.tex` | Exactly 10,000 lines of LaTeX |
| `generated/large-10mb.md` | At least 10 MB of Markdown |

Byte-exact files (CR LF, byte-order mark, no final newline) are marked
`-text` in `.gitattributes` so git never rewrites them.
