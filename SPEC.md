# MinNote — Spec (v1)

A minimalistic, Notion-like, **local-first** notes app. Private, offline, single-user.

## Direction
| Decision | Choice |
|---|---|
| Platforms | All eventually — v1 is an **offline PWA** (web + installable desktop/mobile from one codebase) |
| Storage | **Local-only** (IndexedDB, no server, no accounts) |
| Editor | **Block-based** (Notion-style movable blocks) |
| Users | Single user |

## Organization & navigation
- **Structure:** Folders (classic tree)
- **Sidebar:** Minimal — folders + auto **recent notes** list
- **Search:** Title-only
- **Recents:** Automatic (no manual pinning)

## Editor & content
- **Blocks:** paragraph, headings, bulleted/numbered lists, checkboxes/to-dos, code, quote, callout, simple table — **each toggleable from Settings**
- **Formatting:** Floating toolbar on text selection (inline format + block-type conversion)
- **Media:** Text-only (no images/embeds)
- **Tables:** Simple tables (rows/columns)

## Appearance & features
- **Theme:** One clean theme (max minimalism)
- **Linking:** None (standalone notes)
- **Tags:** Colored labels (per note)
- **Export:** PDF (via print stylesheet)

## Interaction & scope
- **Input:** Mouse-first (command palette optional/low priority)
- **Saving:** Auto-save (no versioning)
- **AI:** None
- **Trash:** Soft-delete recycle bin

## v1 scope: MVP + polish
Folders · block editor · recents · title search · PDF export · one clean theme · colored labels · settings-toggle blocks · trash · command palette (optional).

## Stack
- Vite + React + TypeScript
- Dexie (IndexedDB wrapper) + dexie-react-hooks for reactive local storage
- vite-plugin-pwa for offline/installable
- PDF export via `window.print()` + print CSS (zero extra deps)
