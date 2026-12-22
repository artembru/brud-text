# 0011: Becoming the default app is always the person's choice, per group

- Status: accepted
- Date: 2026-12-22

## Context

The owner wants Brud Text to open most text and code files. Since macOS 26.4,
macOS asks the person to confirm each file type an app wants to open by default,
so covering every format means one question per type: 32 on the owner's Mac.

## Decision

- Installing or opening Brud Text changes no default. The handler ranks in
  `project.yml` stay as they were: Default for Markdown only, Alternate for
  text, None for everything else.
- One command, Make Default for Text and Code Files…, lists the formats in five
  groups with checkboxes and says how many questions to expect. The questions
  come one after another and can be stopped part-way. macOS's confirmation is
  never bypassed.
- Types are looked up by extension on the Mac it runs on, and checked again
  there: only declared text types are set. The result is read back from macOS.
- Left out: HTML and SVG (browser), `.ts` (macOS takes it for MPEG video), CSV
  and TSV (spreadsheets), RTF, property lists, and `.command` and `.tool`, which
  run when opened. Broad parents such as `public.text` are never set.
- Left out as well: extensions macOS has no type for (`.go`, `.rs`, `.kt`,
  `.lua`, `.cs`, `.scss`, `.jsx`, `.cjs`, `.conf`). Declaring invented types for
  other people's formats would affect every app on the Mac.

## Consequences

- Some left-out types are subtypes of ones that are set: CSV and `.command` are
  kinds of plain text. macOS should keep them with their own apps, which claim
  them directly, but that wasn't tested. The command compares their default apps
  before and after, and says so if one changed.
- What macOS reports after a refusal isn't documented, so refused and failed
  types are listed together as not changed.
