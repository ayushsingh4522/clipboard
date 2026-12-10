# Clipboard

A free, open-source clipboard manager for macOS 13+, with optional AI actions (rephrase, summarize, translate) using the AI tool you already have: Claude Code, Codex, OpenCode, or an API key.

## Use

- **⇧⌘C** opens your history, including text, images, and files, with the app each came from and when. Type to search.
- **↑ / ↓** to move, **Enter** to copy, **⌥Enter** to copy as plain text, **⌘1–9** to copy one of the first nine. A “Copied” badge confirms it; paste with **⌘V** whenever you like.
- **→** or right-click on a text item opens its options (below); **←** or **Esc** goes back. On images and files it shows a preview. **⌘Y** previews any item.
- The options screen (also **⌘K**) is “make it better”: rephrase, summarize, translate, or write a LinkedIn post with AI, plus local tools to trim whitespace, change case, format JSON, or remove link tracking.\n- **⌘,** opens Settings.
- **⌘P** pins or unpins an item, **⌘⌫** deletes it, **Esc** closes.
- The menu bar icon has Pause, Clear history, Launch at login, and Settings.

## AI actions

Off until you turn them on in **Settings → AI**. Pick Claude Code, Codex, or OpenCode if you have one installed, or add an Anthropic, OpenAI, or OpenAI-compatible API key (kept in the Keychain). Text is sent only when you run an action.

Copies from password managers (marked as concealed) are never saved. History is stored only on your Mac in `~/Library/Application Support/Clipboard/` (`history.json`, plus copied images in `images/`).

## Build

Needs Xcode or the Swift toolchain (Swift 5.9+).

```bash
./build-app.sh
open build/Clipboard.app
```

See [PLAN.md](PLAN.md) for the roadmap.

## License

MIT
