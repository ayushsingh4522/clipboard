# Clipboard

A free, open-source clipboard manager for macOS 13+, with optional AI actions (rephrase, summarize, translate) using the AI tool you already have: Claude Code, Codex, OpenCode, or an API key.

## Use

- **⇧⌘C** opens your history. Type to search.
- **↑ / ↓** to move, **Enter** to paste, **⌥Enter** to paste as plain text, **⌘1–9** to paste one of the first nine.
- **⌘P** pins or unpins an item, **⌘⌫** deletes it, **Esc** closes.
- The menu bar icon has Pause, Clear history, and Launch at login.

Copies from password managers (marked as concealed) are never saved. History is stored only on your Mac in `~/Library/Application Support/Clipboard/history.json`.

## Build

Needs Xcode or the Swift toolchain (Swift 5.9+).

```bash
./build-app.sh
open build/Clipboard.app
```

On first launch macOS asks for **Accessibility** access (System Settings → Privacy & Security → Accessibility). It is needed to paste into other apps. Without it, picking an item only copies it.

Each local rebuild is ad-hoc signed, so macOS may ask for Accessibility again after rebuilding. Remove the old entry and add it again.

See [PLAN.md](PLAN.md) for the roadmap.

## License

MIT
