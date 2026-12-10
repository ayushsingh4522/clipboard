import SwiftUI

final class PopupModel: ObservableObject {
    let store: HistoryStore
    @Published var query = ""
    @Published var selection = 0
    @Published var showingPreview = false
    /// The ⌘K panel. Nil while the history list is showing.
    @Published var actions: ActionsModel?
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

/// The window's content: the history list or the actions panel, with room for the shadow and stickers.
struct PopupRoot: View {
    static let listSize = CGSize(width: 456, height: 540)
    static let actionsSize = CGSize(width: 716, height: 470)
    /// Space around the card.
    static let margin = EdgeInsets(top: 18, leading: 10, bottom: 12, trailing: 12)

    static func windowSize(for card: CGSize) -> CGSize {
        CGSize(width: card.width + margin.leading + margin.trailing,
               height: card.height + margin.top + margin.bottom)
    }

    @ObservedObject var model: PopupModel
    let onPick: (ClipItem) -> Void
    /// Opens the actions panel, optionally running one of its actions right away.
    let onOpenActions: (String?) -> Void

    var body: some View {
        Group {
            if let actions = model.actions {
                ActionsView(model: actions)
            } else {
                PopupView(store: model.store, model: model, onPick: onPick, onOpenActions: onOpenActions)
            }
        }
        .padding(Self.margin)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}

struct PopupView: View {
    @ObservedObject var store: HistoryStore
    @ObservedObject var model: PopupModel
    let onPick: (ClipItem) -> Void
    let onOpenActions: (String?) -> Void

    @FocusState private var searchFocused: Bool

    var body: some View {
        VStack(spacing: 0) {
            header
            line
            content.frame(maxWidth: .infinity, maxHeight: .infinity)
            line
            footer
        }
        .frame(width: PopupRoot.listSize.width, height: PopupRoot.listSize.height)
        .foregroundColor(Theme.ink)
        .signBox(radius: 16, line: 2.5, shadow: 9)
        .onAppear { searchFocused = true }
        .onChange(of: model.openCount) { _ in searchFocused = true }
        .onChange(of: model.query) { _ in
            model.selection = 0
            model.scrollRequest += 1
        }
    }

    private var line: some View { Theme.ink.frame(height: 2) }

    private var header: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("clipboard")
                    .font(.system(size: 28, weight: .black))
                    .kerning(-0.8)
                Spacer()
                Text("⇧⌘C").font(.system(size: 12, weight: .bold))
            }
            TextField("", text: $model.query, prompt: Text("Search").foregroundColor(.gray))
                .textFieldStyle(.plain)
                .font(.system(size: 15))
                .padding(.horizontal, 14)
                .frame(height: 40)
                .signBox(radius: 9)
                .focused($searchFocused)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 16)
    }

    @ViewBuilder private var content: some View {
        let results = model.results
        if model.showingPreview, let item = model.selectedItem {
            Preview(item: item, imageURL: store.imageURL(for: item))
        } else if results.isEmpty {
            Text(store.items.isEmpty ? "Copy something to get started" : "No matches")
                .foregroundColor(Theme.grey)
        } else {
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(spacing: 0) {
                        ForEach(Array(results.enumerated()), id: \.element.id) { index, item in
                            VStack(spacing: 0) {
                                Row(item: item, details: details(item), imageURL: store.imageURL(for: item),
                                    index: index, selected: index == model.selection)
                                Theme.ink.frame(height: 1.5)
                            }
                            .id(item.id)
                            .contentShape(Rectangle())
                            .onTapGesture { onPick(item) }
                            .onContinuousHover { phase in
                                if case .active = phase { model.hover(index) }
                            }
                        }
                    }
                }
                .onAppear {
                    if let item = model.selectedItem { proxy.scrollTo(item.id) }
                }
                .onChange(of: model.scrollRequest) { _ in
                    if let item = model.selectedItem { proxy.scrollTo(item.id) }
                }
            }
        }
    }

    private var footer: some View {
        HStack(spacing: 8) {
            if model.showingPreview {
                Text("↵ copy   ↑↓ browse   esc back").font(.system(size: 12, weight: .bold))
                Spacer()
            } else {
                Pill(title: "✦ Rephrase") { onOpenActions("Rephrase") }
                Pill(title: "Summarize") { onOpenActions("Summarize") }
                Spacer()
                Button("⌘K more") { onOpenActions(nil) }
                    .buttonStyle(.plain)
                    .font(.system(size: 12, weight: .bold))
                    .help("→ preview · ⌥↵ copy as plain text · ⌘P pin · ⌘⌫ delete")
            }
        }
        .padding(.horizontal, 20)
        .frame(height: 50)
        .background(Theme.yellow)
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

/// The full content of one item.
private struct Preview: View {
    let item: ClipItem
    let imageURL: URL?

    var body: some View {
        if let imageURL, let image = NSImage(contentsOf: imageURL) {
            Image(nsImage: image)
                .resizable()
                .scaledToFit()
                .padding(16)
        } else {
            ScrollView {
                Text(content)
                    .font(.system(size: 12, design: .monospaced))
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(20)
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
        HStack(spacing: 0) {
            Text(index < 9 ? "\(index + 1)" : "")
                .font(.system(size: 17, weight: .heavy))
                .foregroundColor(selected ? Theme.yellow : Theme.ink)
                .frame(width: 38, alignment: .leading)
            VStack(alignment: .leading, spacing: 3) {
                Text(preview)
                    .font(.system(size: 14, weight: selected ? .bold : .regular,
                                  design: looksLikeToken ? .monospaced : .default))
                    .lineLimit(1)
                    .truncationMode(looksLikeToken ? .middle : .tail)
                Text(details)
                    .font(.system(size: 12))
                    .foregroundColor(selected ? .white.opacity(0.75) : Theme.grey)
                    .lineLimit(1)
            }
            Spacer(minLength: 10)
            accessory
        }
        .padding(.horizontal, 20)
        .frame(height: 60)
        .foregroundColor(selected ? .white : Theme.ink)
        .background(selected ? Theme.ink : .white)
    }

    @ViewBuilder private var accessory: some View {
        if let imageURL, let image = NSImage(contentsOf: imageURL) {
            Image(nsImage: image)
                .resizable()
                .scaledToFill()
                .frame(width: 54, height: 34)
                .clipShape(RoundedRectangle(cornerRadius: 6))
                .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(Theme.ink, lineWidth: 1.5))
        } else if item.files != nil {
            Image(systemName: "doc")
        }
        if selected {
            Text("↵ copy")
                .font(.system(size: 12, weight: .bold))
                .foregroundColor(Theme.yellow)
                .padding(.leading, 8)
        } else if item.pinned {
            Text("PINNED")
                .font(.system(size: 10, weight: .heavy))
                .foregroundColor(Theme.ink)
                .padding(.horizontal, 6)
                .padding(.vertical, 4)
                .signBox(Theme.yellow, radius: 4, line: 1.5)
                .rotationEffect(.degrees(-4))
                .padding(.leading, 8)
        }
    }

    /// Keys, hashes, and the like: one long word that isn't a link.
    private var looksLikeToken: Bool {
        item.image == nil && item.files == nil && item.text.count >= 16
            && !item.text.contains(where: \.isWhitespace) && !item.text.contains("/")
    }

    private var preview: String {
        item.text
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "\n", with: " ⏎ ")
    }
}
