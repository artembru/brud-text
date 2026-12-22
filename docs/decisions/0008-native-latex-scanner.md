# 0008: A native scanner for LaTeX

- Status: accepted
- Date: 2026-12-22

## Context

The owner asked for LaTeX colouring. Every other language uses a tree-sitter
grammar from its own Swift package, pinned exactly (decision 0007). The
available LaTeX grammar, `latex-lsp/tree-sitter-latex` (MIT), can't be used
that way: its repository contains neither the generated parser nor highlight
queries. Using it would mean generating the C ourselves and keeping it in this
repository, which decision 0007 avoided.

## Decision

`LatexSyntaxTree` in `EditorKit` highlights LaTeX with a small line scanner. It
conforms to `HighlightingTree`, like the grammar-backed trees, and returns
their capture names, so the theme, the minimap and code fences need nothing new.

- It covers comments, commands, brackets, `&`, inline and display math, the
  `amsmath` environments, `verbatim`, `Verbatim`, `lstlisting`, `minted`,
  `\verb` and `\lstinline`.
- It keeps one state per line (text, math or verbatim). An edit rescans from its
  line until a line ends in the state it had before.
- A blank line ends math, as in TeX, so a stray `$` colours one paragraph at most.

## Consequences

- No new dependency, and no grammar to load.
- It knows no macros: a user-defined math or verbatim environment is coloured as
  ordinary text.
- Opening a `verbatim` environment rescans to its end, or to the end of the file
  while it is unclosed. Ordinary typing rescans one line.
- `.bib` files stay plain text; BibTeX is a different format.
