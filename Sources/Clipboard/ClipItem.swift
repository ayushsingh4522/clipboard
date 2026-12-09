import Foundation

struct ClipItem: Codable, Identifiable, Equatable {
    var id = UUID()
    /// The copied text. For images and files, a label that is shown and searched.
    var text: String
    var rtf: Data?
    var date: Date
    var pinned = false
    var sourceApp: String?
    /// File name of a saved PNG, for image copies.
    var image: String?
    /// Paths, for file copies.
    var files: [String]?

    /// True when both hold the same clipboard content.
    func sameContent(as other: ClipItem) -> Bool {
        if image != nil || other.image != nil { return image == other.image }
        if files != nil || other.files != nil { return files == other.files }
        return text == other.text
    }
}
