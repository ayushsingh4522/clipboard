import AppKit
import Carbon.HIToolbox
import ServiceManagement
import SwiftUI

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private let store = HistoryStore()
    private let ai = AISettings()
    private var settingsWindow: NSWindow?
    private var watcher: ClipboardWatcher!
    private var popup: PopupController!
    private var hotKey: HotKey?
    private var statusItem: NSStatusItem!

    private var pauseItem: NSMenuItem!
    private var loginItem: NSMenuItem!

    func applicationDidFinishLaunching(_ notification: Notification) {
        watcher = ClipboardWatcher { [store] item, imageData in
            store.add(item, imageData: imageData)
        }
        watcher.start()

        popup = PopupController(store: store, ai: ai) { [weak self] in self?.openSettings() }
        hotKey = HotKey(keyCode: kVK_ANSI_C, modifiers: cmdKey | shiftKey) { [weak self] in
            self?.popup.toggle()
        }

        setUpMenuBar()
        setUpEditMenu()
    }

    /// Never visible in a menu bar app, but needed for ⌘V and friends to work in text fields.
    private func setUpEditMenu() {
        let edit = NSMenu(title: "Edit")
        edit.addItem(withTitle: "Cut", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        edit.addItem(withTitle: "Copy", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        edit.addItem(withTitle: "Paste", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        edit.addItem(withTitle: "Select All", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        edit.addItem(withTitle: "Close Window", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")
        let item = NSMenuItem()
        item.submenu = edit
        NSApp.mainMenu = NSMenu()
        NSApp.mainMenu?.addItem(item)
    }

    @objc private func openSettings() {
        let window = settingsWindow ?? NSWindow(
            contentRect: NSRect(origin: .zero, size: SettingsView.size),
            styleMask: [.titled, .closable, .miniaturizable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        if !window.isVisible {
            window.title = "Settings"
            window.titleVisibility = .hidden
            window.titlebarAppearsTransparent = true
            window.appearance = NSAppearance(named: .aqua)
            window.isReleasedWhenClosed = false
            // A fresh view each time, so it shows current values.
            window.contentView = NSHostingView(rootView: SettingsView(ai: ai, store: store, watcher: watcher))
            window.center()
        }
        settingsWindow = window
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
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
        menu.addItem(item("Settings…", #selector(openSettings)))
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
