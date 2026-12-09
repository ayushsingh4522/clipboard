import AppKit
import Carbon.HIToolbox
import SwiftUI

private final class KeyPanel: NSPanel {
    override var canBecomeKey: Bool { true }
}

/// Shows the history popup near the mouse and handles its keyboard shortcuts.
final class PopupController: NSObject, NSWindowDelegate {
    private let store: HistoryStore
    private let model: PopupModel
    private let panel: KeyPanel
    private let toast = Toast()
    private var keyMonitor: Any?
    private var previousApp: NSRunningApplication?

    init(store: HistoryStore) {
        self.store = store
        model = PopupModel(store: store)
        panel = KeyPanel(
            contentRect: NSRect(x: 0, y: 0, width: 420, height: 460),
            styleMask: [.titled, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        super.init()
        panel.titleVisibility = .hidden
        panel.titlebarAppearsTransparent = true
        panel.standardWindowButton(.closeButton)?.isHidden = true
        panel.standardWindowButton(.miniaturizeButton)?.isHidden = true
        panel.standardWindowButton(.zoomButton)?.isHidden = true
        panel.isMovableByWindowBackground = true
        panel.level = .floating
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.delegate = self
        panel.contentView = NSHostingView(rootView: PopupView(
            store: store,
            model: model,
            onPick: { [weak self] item in self?.copy(item, plainText: false) },
            onAction: { [weak self] action in self?.run(action) }
        ))
    }

    var isShown: Bool { panel.isVisible }

    func toggle() {
        isShown ? hide() : show()
    }

    func show() {
        previousApp = NSWorkspace.shared.frontmostApplication
        model.query = ""
        model.selection = 0
        model.showingPreview = false
        model.actions = []
        model.openCount += 1
        model.scrollRequest += 1
        model.restingMouse = NSEvent.mouseLocation
        positionNearMouse()
        NSApp.activate(ignoringOtherApps: true)
        panel.makeKeyAndOrderFront(nil)
        installKeyMonitor()
    }

    func hide() {
        removeKeyMonitor()
        panel.orderOut(nil)
    }

    func windowDidResignKey(_ notification: Notification) {
        hide()
    }

    private func positionNearMouse() {
        let mouse = NSEvent.mouseLocation
        let screen = NSScreen.screens.first { $0.frame.contains(mouse) } ?? NSScreen.main
        guard let visible = screen?.visibleFrame else { return }
        let size = panel.frame.size
        var origin = NSPoint(x: mouse.x - size.width / 2, y: mouse.y - size.height - 8)
        origin.x = min(max(origin.x, visible.minX), visible.maxX - size.width)
        origin.y = min(max(origin.y, visible.minY), visible.maxY - size.height)
        panel.setFrameOrigin(origin)
    }

    // MARK: - Actions

    /// Puts the item on the clipboard and returns to the previous app. The user pastes with ⌘V.
    private func copy(_ item: ClipItem, plainText: Bool) {
        Copier.copy(item, imageURL: store.imageURL(for: item), plainText: plainText)
        let center = NSPoint(x: panel.frame.midX, y: panel.frame.midY)
        hide()
        previousApp?.activate(options: [])
        toast.show(at: center)
    }

    /// Copies the transformed text. The watcher then saves it as a new history item.
    private func run(_ action: QuickAction) {
        guard let item = model.selectedItem, let result = action.apply(item.text) else { return }
        copy(ClipItem(text: result, date: Date()), plainText: true)
    }

    private func openActions() {
        guard let item = model.selectedItem else { return }
        model.actionSelection = 0
        model.actions = QuickAction.available(for: item)
        if model.actions.isEmpty { NSSound.beep() }
    }

    /// While the ⌘K menu is open it takes every key, so nothing reaches the search field.
    private func handleActionKey(_ code: Int) {
        switch code {
        case kVK_DownArrow:
            model.actionSelection = min(model.actionSelection + 1, model.actions.count - 1)
        case kVK_UpArrow:
            model.actionSelection = max(model.actionSelection - 1, 0)
        case kVK_Return, kVK_ANSI_KeypadEnter:
            run(model.actions[model.actionSelection])
        case kVK_Escape, kVK_ANSI_K:
            model.actions = []
        default:
            break
        }
    }

    private func moveSelection(_ delta: Int) {
        let count = model.results.count
        guard count > 0 else { return }
        model.restingMouse = NSEvent.mouseLocation
        model.selection = min(max(model.selection + delta, 0), count - 1)
        model.scrollRequest += 1
    }

    // MARK: - Keys

    private static let digitKeyCodes = [
        kVK_ANSI_1, kVK_ANSI_2, kVK_ANSI_3, kVK_ANSI_4, kVK_ANSI_5,
        kVK_ANSI_6, kVK_ANSI_7, kVK_ANSI_8, kVK_ANSI_9,
    ]

    private func installKeyMonitor() {
        removeKeyMonitor()
        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown, .scrollWheel]) { [weak self] event in
            guard let self, self.panel.isKeyWindow else { return event }
            if event.type == .scrollWheel {
                self.model.restingMouse = nil // scrolling should highlight the row under the mouse
                return event
            }
            return self.handle(event) ? nil : event
        }
    }

    private func removeKeyMonitor() {
        if let keyMonitor { NSEvent.removeMonitor(keyMonitor) }
        keyMonitor = nil
    }

    /// Returns true when the key was handled here.
    private func handle(_ event: NSEvent) -> Bool {
        let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
        let code = Int(event.keyCode)

        if !model.actions.isEmpty {
            handleActionKey(code)
            return true
        }

        switch code {
        case kVK_DownArrow:
            moveSelection(1)
        case kVK_UpArrow:
            moveSelection(-1)
        case kVK_Return, kVK_ANSI_KeypadEnter:
            if let item = model.selectedItem { copy(item, plainText: flags.contains(.option)) }
        case kVK_Escape:
            if model.showingPreview { model.showingPreview = false } else { hide() }
        // → and ← move the text cursor while there is a search, so ⌘Y also toggles the preview.
        case kVK_RightArrow where model.query.isEmpty:
            model.showingPreview = model.selectedItem != nil
        case kVK_LeftArrow where model.showingPreview:
            model.showingPreview = false
        case kVK_ANSI_Y where flags.contains(.command):
            model.showingPreview = !model.showingPreview && model.selectedItem != nil
        case kVK_ANSI_K where flags.contains(.command):
            openActions()
        case kVK_ANSI_P where flags.contains(.command):
            if let item = model.selectedItem { store.togglePin(item) }
        case kVK_Delete where flags.contains(.command):
            if let item = model.selectedItem {
                store.delete(item)
                model.selection = min(model.selection, max(model.results.count - 1, 0))
            }
        default:
            if flags.contains(.command), let n = Self.digitKeyCodes.firstIndex(of: code) {
                let list = model.results
                if list.indices.contains(n) { copy(list[n], plainText: flags.contains(.option)) }
                return true
            }
            return false // typing goes to the search field
        }
        return true
    }
}
