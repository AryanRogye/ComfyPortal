# Notes editor

React + CodeMirror 6 editor embedded in the macOS notes WKWebView.

- Markdown emphasis is styled inline, including inside indented bullets; headings keep the same 15px size. Source markers remain visible while editing. Indentation is treated as prose; use fenced blocks for code.
- Edit / Preview switches to rendered Markdown with tables, task lists, and strikethrough via react-markdown and remark-gfm. The editor remains mounted, preserving undo, cursor position, and autosave. ⌘S works in both views.
- Type `/` for bold, italic, heading, list, checklist, quote, or inline code commands. Enter/Tab chooses the highlighted command; Escape dismisses the menu. Command placeholders are selected for replacement.
- Editor, command menu, and preview follow light/dark appearance automatically and update live.
- The writing font picker offers Modern (Avenir Next), Book (Iowan Old Style), Mono, and System. It applies to Edit and Preview, remembers the choice locally, and remeasures hanging indentation when changed.
- Optional Vim mode supports motions, registers, undo, and a status bar. In normal mode, press Ctrl+Q to enter visual block mode, extend with `j`/`k` (or the arrow keys), then press `I` or `A` to insert at each selected row. Esc returns to one cursor.
- Vim yanks (such as `yy` or `yw`) also copy to the macOS clipboard, except for the black-hole register (`"_`).
- Tab/Shift-Tab indent/outdent four spaces. Enter continues a bullet; Enter or Backspace on an empty nested bullet outdents one level, then exits the list at the root. Vim Escape does not make the next Tab leave the editor.
- `p`/`P` reads the system clipboard through the native notes bridge. A fresh internal yank/delete takes precedence until focus returns from another app. Explicit named registers keep normal Vim behavior. Standard ⌘V is also supported.
- Offline English spellcheck includes supplemental biology vocabulary and skips code and URLs. Hover a valid flagged term and choose Learn to remember it locally across notes and reloads. Hover an underlined word to choose a correction; ⌘ShiftM opens the diagnostics panel.
- ⌘S saves immediately. Every 10 seconds, changed content is sent to Swift. Only `noteSaved` acknowledges a successful write; unacknowledged saves are retried. Nothing is saved until `loadNote` arrives.

The bridge accepts `{ action, content }` messages:

| Direction | Message/event | Purpose |
| --- | --- | --- |
| JS → Swift | `ready` | Request initial note |
| Swift → JS | `loadNote`, `{ content }` | Replace document and clear undo history |
| JS → Swift | `save` | Write Markdown content |
| Swift → JS | `noteSaved`, `{ content }` | Confirm the exact text written |
| Swift → JS | `requestSave`, mutable `{ content: null }` | Synchronously retrieve current text |
| JS → Swift | `readClipboard`, request ID in `content` | Read macOS pasteboard |
| Swift → JS | `clipboardRead`, `{ requestId, content }` | Return clipboard text |
| JS → Swift | `writeClipboard` | Copy yanked text to the macOS pasteboard |

## Build and verification

Use Node 22.12+ (verified with 22.23.1):

```sh
npm ci
npm run build
npm run lint
npx playwright install chromium webkit
npm test
```

Build writes the self-contained HTML bundle to `ComfyPortalMacOS/Resources/NotesEditorDist/index.html`. Tests load that actual file in Chromium and WebKit with a simulated native bridge and clipboard. They cover formatting, correction actions, exact text round trips, autosave retries/acknowledgements, Vim, clipboard handling, undo isolation between notes, preview switching/saving, slash commands, and live light/dark changes. The clipboard bridge itself requires the updated native app build.
