import Foundation

/// Clipboard history, newest first, saved as JSON in Application Support.
final class HistoryStore: ObservableObject {
    @Published private(set) var items: [ClipItem] = []
    var limit = 500

    private let fileURL: URL

    init() {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Clipboard", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        fileURL = dir.appendingPathComponent("history.json")
        if let data = try? Data(contentsOf: fileURL),
           let saved = try? JSONDecoder().decode([ClipItem].self, from: data) {
            items = saved
        }
    }

    /// Pinned items first, then the rest, each newest first.
    var display: [ClipItem] {
        items.filter(\.pinned) + items.filter { !$0.pinned }
    }

    func add(text: String, rtf: Data?, sourceApp: String?) {
        if let i = items.firstIndex(where: { $0.text == text }) {
            var item = items.remove(at: i)
            item.date = Date()
            if rtf != nil { item.rtf = rtf }
            items.insert(item, at: 0)
        } else {
            items.insert(ClipItem(text: text, rtf: rtf, date: Date(), sourceApp: sourceApp), at: 0)
        }
        trim()
        save()
    }

    func togglePin(_ item: ClipItem) {
        guard let i = items.firstIndex(where: { $0.id == item.id }) else { return }
        items[i].pinned.toggle()
        save()
    }

    func delete(_ item: ClipItem) {
        items.removeAll { $0.id == item.id }
        save()
    }

    func clearUnpinned() {
        items.removeAll { !$0.pinned }
        save()
    }

    private func trim() {
        var unpinned = 0
        items.removeAll { item in
            guard !item.pinned else { return false }
            unpinned += 1
            return unpinned > limit
        }
    }

    private func save() {
        guard let data = try? JSONEncoder().encode(items) else { return }
        try? data.write(to: fileURL, options: .atomic)
    }
}
