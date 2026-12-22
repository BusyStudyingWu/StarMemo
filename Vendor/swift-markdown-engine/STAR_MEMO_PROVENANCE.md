# MarkdownEngine snapshot provenance

- Source: `Vendor/swift-markdown-engine` from a local snapshot of https://github.com/oil-oil/NotchNotes.
- Imported: 2026-08-24
- Upstream repository named by the source project: `nodes-app/swift-markdown-engine`
- Source snapshot has no Git commit metadata.
- License in the source snapshot: MIT, Copyright (c) 2026 Luca Chen.
- StarMemo packages only the core `MarkdownEngine` target. The optional code-highlighting and LaTeX adapter targets were not imported because they are outside the approved feature scope and require unrelated network dependencies.
- StarMemo modifications: Swift 6 warning cleanup; host notification hooks for strikethrough, inline-code, and link commands; read-only focus presentation support; GitHub-style `~~strikethrough~~` parsing and styling.
- 2026-08-31: configurable unchecked checkbox fill/stroke and stroke width, preserving upstream defaults.
- 2026-09-07: equatable editor themes; refresh coordinator and native view theme together and restyle existing content on theme changes, preserving selection, scroll position and undo history.
- 2026-09-08: preserve selection and viewport on font-only updates; defer host updates during marked-text composition and notify on unmark; synchronize native undo/redo results back to the document Binding, scoped to the text view's own undo manager.
- 2026-09-14: configurable completed checkbox fill and checkmark colors, retaining the historical mint fill and dark checkmark as engine defaults. StarMemo supplies theme-specific pale fills; checkbox geometry and interaction are unchanged.
- 2026-09-15: standalone hyphen rules are parsed outside code and rendered as a one-point full-width overlay with clipped hidden source. Active rules reveal editable source; replaces wrapped thick text strikethrough rendering.
- 2026-09-15: active horizontal-rule paragraphs also use single-row clipping, keeping the original source and undo behavior without expanding the body vertically.
- 2026-09-28: active rules draw width-adaptive whole hyphens with right-side caret space; transparent native glyph spacing preserves source-index selection, copy and undo. Viewport resize restyles rule geometry without rewriting Markdown.
- 2026-10-13: fix wrapped-line hit testing by using TextKit's element-relative character index once and the actual line bounds. Checkbox hit testing and drawing share pixel-aligned geometry; clicks outside the painted box or on selected source no longer toggle a task. Added a headless `MarkdownEngineHitChecks` regression executable (debug build, no extra dependencies).
- 2026-10-13: checkbox hit testing now searches painted checkbox bounds directly instead of requiring the nearest insertion index to carry a checkbox attribute. Added interior-edge regression coverage; native caret hit testing remains the fallback only when no visible checkbox is hit.
