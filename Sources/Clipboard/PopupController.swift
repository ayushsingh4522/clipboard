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
    private let ai: AISettings
    private let openSettings: () -> Void
    private var keyMonitor: Any?
    private var previousApp: NSRunningApplication?

    init(store: HistoryStore, ai: AISettings, openSettings: @escaping () -> Void) {
        self.store = store
        self.ai = ai
        self.openSettings = openSettings
        model = PopupModel(store: store)
        panel = KeyPanel(
            contentRect: NSRect(origin: .zero, size: PopupRoot.windowSize(for: PopupRoot.listSize)),
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )
        super.init()
        // The view draws its own card and shadow.
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.appearance = NSAppearance(named: .aqua)
        panel.isMovableByWindowBackground = true
        panel.level = .floating
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.delegate = self
        let content = NSHostingView(rootView: PopupRoot(
            model: model,
            onPick: { [weak self] item in self?.copy(item, plainText: false) }
        ))
        content.sizingOptions = [] // the controller sizes the window
        panel.contentView = content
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
        closeActions()
        model.openCount += 1
        model.scrollRequest += 1
        model.restingMouse = NSEvent.mouseLocation
        positionNearMouse()
        NSApp.activate(ignoringOtherApps: true)
        panel.makeKeyAndOrderFront(nil)
        installKeyMonitor()
    }

    func hide() {
        model.actions?.cancel()
        removeKeyMonitor()
        panel.orderOut(nil)
    }

    func windowDidResignKey(_ notification: Notification) {
        hide()
    }

    /// Resizes the window for the list or the actions panel, keeping its top center in place.
    private func resize(to card: CGSize) {
        let size = PopupRoot.windowSize(for: card)
        let old = panel.frame
        var frame = NSRect(x: old.midX - size.width / 2, y: old.maxY - size.height, width: size.width, height: size.height)
        if let visible = panel.screen?.visibleFrame {
            frame.origin.x = min(max(frame.origin.x, visible.minX), visible.maxX - size.width)
            frame.origin.y = min(max(frame.origin.y, visible.minY), visible.maxY - size.height)
        }
        panel.setFrame(frame, display: true)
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
        let corner = NSPoint(x: panel.frame.maxX - 70, y: panel.frame.maxY - 24)
        hide()
        previousApp?.activate(options: [])
        toast.show(at: corner)
    }

    /// Opens the options screen (rephrase and so on) for the selected text.
    private func openActions() {
        guard let item = model.selectedItem, item.image == nil, item.files == nil else {
            NSSound.beep()
            return
        }
        let actions = ActionsModel(
            text: item.text,
            settings: ai,
            onCopy: { [weak self] result in
                // The watcher then saves the result as a new history item.
                self?.copy(ClipItem(text: result, date: Date()), plainText: true)
            },
            onSave: { [weak self] result in
                guard let self else { return }
                self.store.add(ClipItem(text: result, date: Date(), sourceApp: "Clipboard"))
                self.closeActions()
                self.model.query = ""
                self.model.selection = 0
                self.model.scrollRequest += 1
            },
            onOpenSettings: { [weak self] in
                self?.hide()
                self?.openSettings()
            },
            onBack: { [weak self] in self?.closeActions() }
        )
        model.showingPreview = false
        model.actions = actions
        resize(to: PopupRoot.actionsSize)
    }

    private func closeActions() {
        model.actions?.cancel()
        model.actions = nil
        resize(to: PopupRoot.listSize)
        model.openCount += 1 // focus the search field again
    }

    /// Keys while the ⌘K panel is open. Returns true when handled.
    private func handle(_ code: Int, command: Bool, in actions: ActionsModel) -> Bool {
        switch code {
        case kVK_DownArrow:
            actions.select(actions.selection + 1)
        case kVK_UpArrow:
            actions.select(actions.selection - 1)
        case kVK_LeftArrow:
            closeActions()
        case kVK_RightArrow:
            actions.nextOption()
        case kVK_Return, kVK_ANSI_KeypadEnter:
            actions.confirm()
        case kVK_Escape:
            closeActions()
        case kVK_ANSI_K where command:
            closeActions()
        case kVK_ANSI_R where command:
            actions.run(key: "R")
        case kVK_ANSI_S where command:
            actions.run(key: "S")
        case kVK_ANSI_T where command:
            actions.run(key: "T")
        default:
            return !command // let ⌘C copy selected text
        }
        return true
    }

    private func moveSelection(_ delta: Int) {
        let count = model.results.count
        guard count > 0 else { return }
        model.restingMouse = NSEvent.mouseLocation
        model.selection = min(max(model.selection + delta, 0), count - 1)
        model.scrollRequest += 1
    }

    /// Text gets the options screen; images and files can only be previewed.
    private func openItem() {
        guard let item = model.selectedItem else { return }
        if item.image == nil && item.files == nil {
            openActions()
        } else {
            model.showingPreview = true
        }
    }

    private var cursorIsAtEnd: Bool {
        guard let editor = panel.firstResponder as? NSTextView else { return true }
        return editor.selectedRange().location >= (editor.string as NSString).length
    }

    // MARK: - Keys

    private static let digitKeyCodes = [
        kVK_ANSI_1, kVK_ANSI_2, kVK_ANSI_3, kVK_ANSI_4, kVK_ANSI_5,
        kVK_ANSI_6, kVK_ANSI_7, kVK_ANSI_8, kVK_ANSI_9,
    ]

    private func installKeyMonitor() {
        removeKeyMonitor()
        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown, .scrollWheel, .rightMouseDown]) { [weak self] event in
            guard let self, self.panel.isKeyWindow else { return event }
            if event.type == .scrollWheel {
                self.model.restingMouse = nil // scrolling should highlight the row under the mouse
                return event
            }
            if event.type == .rightMouseDown {
                guard self.model.actions == nil else { return event }
                self.openItem() // hovering has already selected the row
                return nil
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

        if let actions = model.actions {
            return handle(code, command: flags.contains(.command), in: actions)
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
        // → opens the item, unless it is needed to move the cursor within a search.
        case kVK_RightArrow where cursorIsAtEnd:
            openItem()
        case kVK_LeftArrow where model.showingPreview:
            model.showingPreview = false
        case kVK_ANSI_Y where flags.contains(.command):
            model.showingPreview = !model.showingPreview && model.selectedItem != nil
        case kVK_ANSI_K where flags.contains(.command):
            openActions()
        case kVK_ANSI_Comma where flags.contains(.command):
            hide()
            openSettings()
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
