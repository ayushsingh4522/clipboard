import AppKit
import Carbon.HIToolbox
import ServiceManagement

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private let store = HistoryStore()
    private var watcher: ClipboardWatcher!
    private var popup: PopupController!
    private var hotKey: HotKey?
    private var statusItem: NSStatusItem!

    private var pauseItem: NSMenuItem!
    private var loginItem: NSMenuItem!

    func applicationDidFinishLaunching(_ notification: Notification) {
        watcher = ClipboardWatcher { [store] text, rtf, sourceApp in
            store.add(text: text, rtf: rtf, sourceApp: sourceApp)
        }
        watcher.start()

        popup = PopupController(store: store)
        hotKey = HotKey(keyCode: kVK_ANSI_C, modifiers: cmdKey | shiftKey) { [weak self] in
            self?.popup.toggle()
        }

        setUpMenuBar()
        Paster.ensureAccessibility(prompt: true)
    }

    private func setUpMenuBar() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        statusItem.button?.image = NSImage(systemSymbolName: "doc.on.clipboard", accessibilityDescription: "Clipboard")

        let menu = NSMenu()
        menu.delegate = self
        menu.addItem(item("Open Clipboard  ⇧⌘C", #selector(openPopup)))
        menu.addItem(.separator())
        pauseItem = item("Pause Capture", #selector(togglePause))
        menu.addItem(pauseItem)
        menu.addItem(item("Clear History (keeps pinned)", #selector(clearHistory)))
        loginItem = item("Launch at Login", #selector(toggleLaunchAtLogin))
        menu.addItem(loginItem)
        menu.addItem(.separator())
        menu.addItem(item("Quit Clipboard", #selector(quit)))
        statusItem.menu = menu
    }

    private func item(_ title: String, _ action: Selector) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: "")
        item.target = self
        return item
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        pauseItem.state = watcher.isPaused ? .on : .off
        loginItem.state = SMAppService.mainApp.status == .enabled ? .on : .off
    }

    @objc private func openPopup() { popup.show() }

    @objc private func togglePause() { watcher.isPaused.toggle() }

    @objc private func clearHistory() { store.clearUnpinned() }

    @objc private func toggleLaunchAtLogin() {
        do {
            if SMAppService.mainApp.status == .enabled {
                try SMAppService.mainApp.unregister()
            } else {
                try SMAppService.mainApp.register()
            }
        } catch {
            NSLog("Launch at login failed: \(error)")
        }
    }

    @objc private func quit() { NSApp.terminate(nil) }
}
