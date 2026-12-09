import AppKit
import Carbon.HIToolbox

enum Paster {
    /// Asks for Accessibility access (shows the system prompt the first time).
    @discardableResult
    static func ensureAccessibility(prompt: Bool) -> Bool {
        let key = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String
        return AXIsProcessTrustedWithOptions([key: prompt] as CFDictionary)
    }

    static func copy(_ item: ClipItem, plainText: Bool) {
        let pb = NSPasteboard.general
        pb.clearContents()
        if !plainText, let rtf = item.rtf {
            pb.setData(rtf, forType: .rtf)
        }
        pb.setString(item.text, forType: .string)
    }

    /// Sends ⌘V to the frontmost app.
    static func sendPasteKeystroke() {
        guard ensureAccessibility(prompt: false) else { return }
        let source = CGEventSource(stateID: .combinedSessionState)
        let vKey = CGKeyCode(kVK_ANSI_V)
        let down = CGEvent(keyboardEventSource: source, virtualKey: vKey, keyDown: true)
        let up = CGEvent(keyboardEventSource: source, virtualKey: vKey, keyDown: false)
        down?.flags = .maskCommand
        up?.flags = .maskCommand
        down?.post(tap: .cghidEventTap)
        up?.post(tap: .cghidEventTap)
    }
}
