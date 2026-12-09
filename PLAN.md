# Clipboard — plan

A free, native macOS clipboard manager in the spirit of Maccy, with optional AI actions on top. Open-source (MIT). Works on macOS 13 Ventura and later.

## 1. Core features (v1, no AI)

- **History**: watches the clipboard and keeps text, links, images, and file copies. Default 500 items, configurable.
- **Quick popup**: global hotkey (default ⇧⌘C) opens a small search window near the cursor. Type to filter, ↑/↓ to move, Enter to copy and return to the app you were in, ⌘1–9 for the first nine items.
- **Pin**: pin items so they never expire and stay at the top (snippets, addresses, email templates).
- **Copy as plain text**: ⌥Enter strips formatting.
- **Privacy**: ignore password-manager copies (1Password, Bitwarden, Keychain mark these as concealed), plus a per-app ignore list. Pause capture from the menu bar.
- **Menu bar app**: no Dock icon, launch at login, small settings window.
- **Storage**: local only, on your Mac. Nothing leaves the machine unless you use an AI action.

## 2. AI features (v2)

All are opt-in actions on a selected item, triggered from the popup (e.g. ⌘K opens an action menu). The result can be pasted directly or saved as a new history item.

| Feature | What it does |
|---|---|
| Rephrase | Rewrite clearer, with tone presets: professional, friendly, shorter, fix grammar |
| Summarize | Shorten long copied text to a few lines |
| Translate | To a language you pick |
| Smart save | Auto-tag items (code, link, email, address, phone, OTP, todo) and suggest pinning useful ones |
| Smart search | Search by meaning ("that Stripe key thing from yesterday") not just exact words |
| Custom prompts | Your own one-click actions, e.g. "turn into a LinkedIn post", "convert to JSON" |
| Code helpers | Explain / format / convert a copied code snippet |

Auto-tagging and OTP/link detection run locally with simple rules first; AI is only called when you ask for it.

## 3. AI backends (user picks one in Settings)

AI is off until the user turns it on and picks a backend. Two kinds:

**Use a CLI you already have** (no API key, uses your existing subscription; the app runs the tool in the background):
- **Claude Code**: `claude -p "<prompt>"`
- **Codex**: `codex exec "<prompt>"`
- **OpenCode**: `opencode run "<prompt>"`

**Use an API key** (stored in the macOS Keychain):
- **Anthropic (Claude)**: Haiku 5.5 default for speed, model is editable
- **OpenAI**
- **OpenAI-compatible URL**: covers Ollama, LM Studio, OpenRouter, Groq, etc.
- **Apple on-device** (macOS 26+ on Apple Silicon only): free, offline, shown only when available

All backends sit behind one small `AIProvider` interface (`complete(prompt) -> text`), so adding a new one is a single file. Your setup: Claude.

## 4. Tech stack

- **Swift + SwiftUI**, AppKit where needed (menu bar, floating panel). Native, small (~10 MB), low memory, which is the whole point of a clipboard app.
- **Clipboard watching**: poll `NSPasteboard.changeCount` every ~0.5s (the standard approach; macOS has no clipboard change event).
- **Pasting**: the app only copies; you paste with ⌘V. No Accessibility permission needed.
- **Global hotkey**: Carbon `RegisterEventHotKey` (no dependencies). Rebinding UI in M3.
- **Storage**: a JSON file in Application Support for M2 (simple, no dependencies; SwiftData would force macOS 14+). Move to SQLite in M3 if images or very large histories make it slow.
- **Launch at login**: `SMAppService`.
- **Build**: Swift Package in `clipboard/` plus a `build-app.sh` script that makes `Clipboard.app`, so contributors can build with `swift build` or open it in Xcode. Target macOS 13+.
- **Distribution**: run from Xcode for yourself first; later a signed + notarized DMG, or Homebrew cask.

Why not Electron/Tauri: a clipboard manager is always running, so native Swift keeps it light and gives proper paste/hotkey/accessibility support.

## 5. Milestones

1. **M1 — Skeleton (½ day):** menu bar app, clipboard watcher, in-memory history list.
2. **M2 — Usable daily driver (1–2 days):** popup with search + keyboard nav, paste-back, persistence, pin, plain-text paste, password-manager ignore, launch at login.
3. **M3 — Polish (1 day):** images & files, settings window, history limit, app ignore list, rebindable hotkey.
4. **M4 — AI actions (1–2 days):** provider layer (Claude Code / Codex / OpenCode CLIs, Anthropic / OpenAI / OpenAI-compatible APIs, Apple on-device), Rephrase / Summarize / Translate / custom prompts, Keychain key storage.
5. **M5 — Smart save & search (1–2 days):** auto-tags, smart pin suggestions, semantic search.
6. **M6 — Ship:** app icon, README, MIT license, GitHub repo, signed + notarized DMG, Homebrew cask.

After M2 you can uninstall Maccy and use this every day.

## 6. Decisions (2026-12-08)

- Open-source, MIT.
- Support macOS 13+; on-device Apple AI only where available.
- AI backend is the user's choice; Claude Code / Codex / OpenCode CLIs plus API options. Owner uses Claude.
