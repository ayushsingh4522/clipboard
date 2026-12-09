import SwiftUI

final class PopupModel: ObservableObject {
    let store: HistoryStore
    @Published var query = ""
    @Published var selection = 0
    @Published var showingPreview = false
    /// The ⌘K menu. Empty when closed.
    @Published var actions: [QuickAction] = []
    @Published var actionSelection = 0
    /// Bumped each time the popup opens, so the search field takes focus again.
    @Published var openCount = 0
    /// Bumped to scroll the selection into view. Hovering doesn't, or the list would move under the mouse.
    @Published var scrollRequest = 0
    /// Hover is ignored while the mouse rests here, so rows sliding under it don't steal a keyboard selection.
    var restingMouse: NSPoint?

    func hover(_ index: Int) {
        if NSEvent.mouseLocation != restingMouse { selection = index }
    }

    init(store: HistoryStore) { self.store = store }

    var results: [ClipItem] {
        let all = store.display
        let q = query.trimmingCharacters(in: .whitespaces)
        guard !q.isEmpty else { return all }
        return all.filter { $0.text.localizedCaseInsensitiveContains(q) }
    }

    var selectedItem: ClipItem? {
        let list = results
        return list.indices.contains(selection) ? list[selection] : nil
    }
}

struct PopupView: View {
    @ObservedObject var store: HistoryStore
    @ObservedObject var model: PopupModel
    let onPick: (ClipItem) -> Void
    let onAction: (QuickAction) -> Void

    @FocusState private var searchFocused: Bool

    var body: some View {
        let results = model.results
        return VStack(spacing: 0) {
            TextField("Search clipboard", text: $model.query)
                .textFieldStyle(.plain)
                .font(.system(size: 15))
                .padding(12)
                .focused($searchFocused)

            Divider()

            if !model.actions.isEmpty {
                ActionList(actions: model.actions, selection: model.actionSelection,
                           onHover: { model.actionSelection = $0 }, onPick: onAction)
            } else if model.showingPreview, let item = model.selectedItem {
                Preview(item: item, imageURL: store.imageURL(for: item))
            } else if results.isEmpty {
                Spacer()
                Text(store.items.isEmpty ? "Copy something to get started" : "No matches")
                    .foregroundColor(.secondary)
                Spacer()
            } else {
                ScrollViewReader { proxy in
                    ScrollView {
                        LazyVStack(spacing: 2) {
                            ForEach(Array(results.enumerated()), id: \.element.id) { index, item in
                                Row(item: item, details: details(item), imageURL: store.imageURL(for: item),
                                    index: index, selected: index == model.selection)
                                    .id(item.id)
                                    .contentShape(Rectangle())
                                    .onTapGesture { onPick(item) }
                                    .onContinuousHover { phase in
                                        if case .active = phase { model.hover(index) }
                                    }
                            }
                        }
                        .padding(6)
                    }
                    .onAppear {
                        if let item = model.selectedItem { proxy.scrollTo(item.id) }
                    }
                    .onChange(of: model.scrollRequest) { _ in
                        if let item = model.selectedItem { proxy.scrollTo(item.id) }
                    }
                }
            }

            Divider()
            Text(hint)
                .font(.caption)
                .foregroundColor(.secondary)
                .padding(6)
        }
        .frame(width: 420, height: 460)
        .onAppear { searchFocused = true }
        .onChange(of: model.openCount) { _ in searchFocused = true }
        .onChange(of: model.query) { _ in
            model.selection = 0
            model.scrollRequest += 1
        }
    }

    private var hint: String {
        if !model.actions.isEmpty { return "⏎ apply and copy   ↑↓ choose   esc back" }
        if model.showingPreview { return "⏎ copy   ↑↓ browse   esc back" }
        return "⏎ copy   ⌥⏎ plain   → preview   ⌘K actions   ⌘P pin   ⌘⌫ delete"
    }

    private static let relativeTime: RelativeDateTimeFormatter = {
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .short
        return formatter
    }()

    /// For example "Safari · 5 min. ago".
    private func details(_ item: ClipItem) -> String {
        let time = Date().timeIntervalSince(item.date) < 60
            ? "just now"
            : Self.relativeTime.localizedString(for: item.date, relativeTo: Date())
        return [item.sourceApp, time].compactMap { $0 }.joined(separator: " · ")
    }
}

private struct ActionList: View {
    let actions: [QuickAction]
    let selection: Int
    let onHover: (Int) -> Void
    let onPick: (QuickAction) -> Void

    var body: some View {
        VStack(spacing: 2) {
            ForEach(Array(actions.enumerated()), id: \.element.name) { index, action in
                Text(action.name)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 6)
                    .foregroundColor(index == selection ? .white : .primary)
                    .background(
                        RoundedRectangle(cornerRadius: 6)
                            .fill(index == selection ? Color.accentColor : Color.clear)
                    )
                    .contentShape(Rectangle())
                    .onHover { if $0 { onHover(index) } }
                    .onTapGesture { onPick(action) }
            }
            Spacer(minLength: 0)
        }
        .padding(6)
    }
}

/// The full content of one item.
private struct Preview: View {
    let item: ClipItem
    let imageURL: URL?

    var body: some View {
        if let imageURL, let image = NSImage(contentsOf: imageURL) {
            Image(nsImage: image)
                .resizable()
                .scaledToFit()
                .padding(12)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            ScrollView {
                Text(content)
                    .font(.system(size: 12, design: .monospaced))
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(12)
            }
            .id(item.id) // start at the top for each item
        }
    }

    /// Capped, because laying out megabytes of text freezes the popup.
    private var content: String {
        item.files?.joined(separator: "\n") ?? String(item.text.prefix(20_000))
    }
}

private struct Row: View {
    let item: ClipItem
    let details: String
    let imageURL: URL?
    let index: Int
    let selected: Bool

    var body: some View {
        HStack(spacing: 8) {
            Text(index < 9 ? "\(index + 1)" : "")
                .font(.caption.monospacedDigit())
                .foregroundColor(dimmed)
                .frame(width: 14)
            if let imageURL, let image = NSImage(contentsOf: imageURL) {
                Image(nsImage: image)
                    .resizable()
                    .scaledToFit()
                    .frame(width: 44, height: 28)
            } else if item.files != nil {
                Image(systemName: "doc")
                    .foregroundColor(dimmed)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(preview)
                    .lineLimit(1)
                    .truncationMode(.tail)
                Text(details)
                    .font(.caption)
                    .foregroundColor(dimmed)
                    .lineLimit(1)
            }
            Spacer(minLength: 0)
            if item.pinned {
                Image(systemName: "pin.fill")
                    .font(.caption)
                    .foregroundColor(dimmed)
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .foregroundColor(selected ? .white : .primary)
        .background(
            RoundedRectangle(cornerRadius: 6)
                .fill(selected ? Color.accentColor : Color.clear)
        )
    }

    private var dimmed: Color { selected ? .white.opacity(0.8) : .secondary }

    private var preview: String {
        item.text
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "\n", with: " ⏎ ")
    }
}
