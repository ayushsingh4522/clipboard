import Foundation

/// Clipboard history, newest first, saved as JSON in Application Support.
final class HistoryStore: ObservableObject {
    @Published private(set) var items: [ClipItem] = []
    var limit = UserDefaults.standard.object(forKey: "historyLimit") as? Int ?? 500 {
        didSet { UserDefaults.standard.set(limit, forKey: "historyLimit") }
    }

    private let fileURL: URL
    private let imagesURL: URL

    static var defaultDirectory: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Clipboard", isDirectory: true)
    }

    init(directory dir: URL = HistoryStore.defaultDirectory) {
        imagesURL = dir.appendingPathComponent("images", isDirectory: true)
        try? FileManager.default.createDirectory(at: imagesURL, withIntermediateDirectories: true)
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

    func imageURL(for item: ClipItem) -> URL? {
        item.image.map { imagesURL.appendingPathComponent($0) }
    }

    func add(_ new: ClipItem, imageData: Data? = nil) {
        if let url = imageURL(for: new), let imageData {
            do {
                try imageData.write(to: url, options: .atomic)
            } catch {
                NSLog("Saving copied image failed: \(error)")
                return
            }
        }
        if let i = items.firstIndex(where: { $0.sameContent(as: new) }) {
            var item = items.remove(at: i)
            item.date = new.date
            if new.rtf != nil { item.rtf = new.rtf }
            items.insert(item, at: 0)
        } else {
            items.insert(new, at: 0)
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
        remove { $0.id == item.id }
        save()
    }

    func clearUnpinned() {
        remove { !$0.pinned }
        save()
    }

    private func trim() {
        var unpinned = 0
        remove { item in
            guard !item.pinned else { return false }
            unpinned += 1
            return unpinned > limit
        }
    }

    /// Removes matching items along with their saved images.
    private func remove(where shouldRemove: (ClipItem) -> Bool) {
        items.removeAll { item in
            guard shouldRemove(item) else { return false }
            if let url = imageURL(for: item) { try? FileManager.default.removeItem(at: url) }
            return true
        }
    }

    private func save() {
        guard let data = try? JSONEncoder().encode(items) else { return }
        try? data.write(to: fileURL, options: .atomic)
    }
}
