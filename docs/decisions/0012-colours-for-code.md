# 0012: Code has colours; everything else stays monochrome

- Status: accepted
- Date: 2026-12-22
- Replaces: the grey-only highlighting described in decision 0007

## Context

Syntax was drawn in two greys, following the brand. The owner expected code to
be coloured as in other editors, and asked for an easy way to turn it on and off.
The greys were also uneven: each grammar names things its own way, so numbers
were dimmed in Swift but not in shell scripts.

## Decision

- Code is coloured by default in every highlighted language, in Markdown code
  blocks and in the Finder preview. The interface, Markdown's own marks and Live
  Preview text stay monochrome.
- `SyntaxRole` in ThemeKit lists what a piece of code can be (keyword, call,
  definition, string and so on) and holds its light and dark colour. A test keeps
  each at 4.5:1 or more on the editor background.
- `GrammarAdditions` in EditorKit adds a few query rules per language after the
  grammar's own, so all languages agree. The grammars' files are not edited.
- One stored setting, Syntax Colors, is in the title bar of code files (where
  Markdown has Live Preview), in the View menu (⌃⌘C) and in Settings. Off shows
  the greys. It applies at once to every open document.
- `SyntaxRoleTests` checks a sample of every language and fails for a language
  added without one.

## Consequences

- The Finder preview always shows colours: it runs in its own sandbox and can't
  read the app's settings.
- A new language needs a sample in `Fixtures/code` and usually a few rules.
- CSS and JavaScript inside an HTML file are not coloured, as before.
