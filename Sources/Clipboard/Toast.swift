import AppKit
import SwiftUI

/// A brief "Copied" badge that never takes focus from the app you're in.
final class Toast {
    private let panel: NSPanel
    private var dismissal: DispatchWorkItem?

    init() {
        let view = NSHostingView(rootView: Label("Copied", systemImage: "checkmark.circle.fill")
            .font(.system(size: 14, weight: .medium))
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .background(.regularMaterial, in: Capsule()))
        panel = NSPanel(
            contentRect: NSRect(origin: .zero, size: view.fittingSize),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.contentView = view
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.level = .statusBar
        panel.ignoresMouseEvents = true
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
    }

    /// Shows the badge centered on `point` for about a second.
    func show(at point: NSPoint) {
        dismissal?.cancel()
        let size = panel.frame.size
        panel.setFrameOrigin(NSPoint(x: point.x - size.width / 2, y: point.y - size.height / 2))
        panel.orderFrontRegardless()
        let work = DispatchWorkItem { [panel] in panel.orderOut(nil) }
        dismissal = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.9, execute: work)
    }
}
