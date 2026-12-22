# 0006: Quick Look preview works with an ad-hoc signed build

- Status: accepted (first Mac); a second Mac still to confirm
- Date: 2026-12-21
- Answers roadmap Q1.

## Context

The owner wants a rich preview when pressing Space on a Markdown file in
Finder. That needs a Quick Look preview extension inside the app. The project
ships without a paid Apple developer account, so builds are ad-hoc signed, and
it was not known whether macOS loads an extension from such an app.

## What was tried

Branch `q/quicklook-spike` adds a minimal extension (`BrudTextQuickLook.appex`,
extension point `com.apple.quicklook.preview`, `QLSupportedContentTypes`
`net.daringfireball.markdown`) showing a fixed label. Built with the project's
settings: ad-hoc signature, app sandbox entitlement on the extension only, the
main app unsandboxed. Run on an Apple M2 with macOS 27.3, from the build folder
(not `/Applications`).

## Result

- `pluginkit -m -p com.apple.quicklook.preview -A` listed
  `com.brudastov.brudtext.quicklook` after one launch of the app.
- `qlmanage -p` on a Markdown file started the extension's process.
- Removing the extension and re-registering the app unregistered it again.

## Decision

Build the preview extension (Q2) on this basis, after rich mode exists to
render it (D9-QL). Keep the extension sandboxed with no extra entitlements.

## Follow-up (same day)

The real extension (`QuickLook/`, rendering through
`MarkdownKit.MarkdownPreview`) was shown by Finder's Quick Look on a Markdown
file on this Mac, with Obsidian installed as the default Markdown app.

## Code files (2026-12-22)

- The preview is the editor itself, read-only (`TextViewEngine.showPreview`), so
  code has the editor's colours. They are always on: the sandbox can't read the
  Syntax Colors setting, and no entitlement is added for it.
- `QLSupportedContentTypes` lists exact types, because Quick Look ignores what a
  type conforms to. HTML and SVG stay with the system, `.ts` is a video type, and
  broad types such as `public.text` are never claimed. `.jsx`, `.cjs`, `.mts`,
  `.pyi` and `.jsonc` have no type of their own in macOS, so they have no preview.
- When several apps preview a type, macOS chooses; there is no supported way to
  ask for priority. On the owner's Mac it chose Brud Text for Markdown, Swift,
  Python, JavaScript, shell, YAML, JSON, CSS and LaTeX, and itself for plain text.
- Only the first 200,000 characters are read and shown, with a note.
- `scripts/check-preview.sh` runs a packed app's preview in Quick Look under
  another identity, because the installed copy wins for the usual types.

## First open (2026-12-22)

macOS turns the preview on when the app is first opened, not when it is copied.
Replacing the app by hand turns the old preview off until then: Finder shows
code without colours, and YAML and CSS as a bare file card. The app can't run
before it is opened, so the installer window, the README and the release notes
say to open it once. `scripts/install.sh`, which Update Now runs too, opens the
app itself. `check-preview.sh` relies on the first open alone to turn it on.

## Still to check

- A second Mac that installs the build the way friends will (the developer's
  own Mac can be more permissive).
- Signing order in the release script: extension first, then the app, never
  `--deep`.
