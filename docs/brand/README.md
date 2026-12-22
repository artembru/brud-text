# Brand

Brud Text is part of the Brud family of projects: "Brud" plus one word.

## Logo

- `logo-b-transparent.png`: the B mark on a transparent background.
- `logo-b-white.png`: the B mark on white.

The app icon is the white B mark on a dark (`#1f1f1f`) plate, moved slightly right
so it looks centred, with "TEXT" in light grey, wide-spaced capitals under it,
spanning the width of the B.

The B mark is Artem Brudastov's own artwork (confirmed by him, 2026-12-21).
The Brud name and the B mark identify Artem Brudastov's projects. The Apache 2.0
license covers the source code, not the name or the mark. Forks should use their
own name and icon.

## Design tokens

| Token | Value | Use |
| --- | --- | --- |
| ink | `#1f1f1f` | Main text |
| ink2 | `#3d3d41` | Secondary text |
| ink3 | `#6b6b70` | Tertiary text, line numbers |
| dark | `#38373c` | Dark surfaces, selection emphasis |
| light | `#e8e8e8` | Light surfaces, rules |
| background | `#ffffff` | Window background (light theme) |

In the app these are `ColorToken` cases in ThemeKit, each with a light and a
dark value. ThemeKit tests check the contrast: at least 7:1 for text, 3:1 for
line numbers.

| ColorToken | Light | Dark |
| --- | --- | --- |
| `ink` | `#1f1f1f` | `#e8e8e8` |
| `ink2` | `#3d3d41` | `#b4b4b9` |
| `ink3` | `#6b6b70` | `#8e8e93` |
| `background` | `#ffffff` | `#1f1f1f` |
| `selection` | `#e8e8e8` | `#38373c` |

Rules: monochrome, no accent colour, no gradients, no shadows. Emphasis comes
from darkness, weight and italics. Code is the one exception: it has syntax
colours (`SyntaxRole` in ThemeKit, decision 0012), at least 4.5:1 on the editor
background, which View ▸ Syntax Colors turns off. The app interface uses the system font and
bundles no fonts; Quicksand is used only in the icon and wordmark.

## App icon

`scripts/make-app-icon.swift` draws every size of the icon into
`App/Resources/Assets.xcassets/AppIcon.appiconset` from the transparent B mark.
Run it from the repository root after changing the mark or the layout. It sets
"TEXT" in Quicksand Regular, loaded from `docs/brand/fonts/` (unmodified, SIL
Open Font License 1.1, license in `Quicksand-OFL.txt`), so the icon never falls
back to the system font, whose license covers interface text, not artwork. The
font is used to draw the icon only; the app does not ship it.
