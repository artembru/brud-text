# Workstreams

Each workstream is a long-lived line of work with its own directories and its
own coding session. A session reads its brief, takes the next open task from
`docs/roadmap.md` and opens one pull request per task.

| Workstream | Brief | Directories |
| --- | --- | --- |
| A. Foundation and CI | [a-foundation-ci.md](a-foundation-ci.md) | Root config, `.github/`, `scripts/`, `Fixtures/` |
| B. App shell | [b-app-shell.md](b-app-shell.md) | `App/Sources/AppMain`, `App/Sources/Windowing` |
| C. Editor core | [c-editor-core.md](c-editor-core.md) | `Packages/EditorKit` |
| D. Markdown rich mode | [d-markdown-rich-mode.md](d-markdown-rich-mode.md) | `Packages/MarkdownKit` |
| E. Files and workspace | [e-files-workspace.md](e-files-workspace.md) | `Packages/WorkspaceKit` |
| F. UI and themes | [f-ui-themes.md](f-ui-themes.md) | `Packages/ThemeKit`, `App/Sources/Settings` |
| G. Packaging and release | [g-packaging-release.md](g-packaging-release.md) | `scripts/release.sh`, release workflow |

Rules that keep sessions independent:

- Two sessions do not edit the same package in the same phase.
- Other workstreams use the editor only through `docs/architecture/editor-api.md`.
- A task that needs a change outside its workstream's directories says so in its plan first.
