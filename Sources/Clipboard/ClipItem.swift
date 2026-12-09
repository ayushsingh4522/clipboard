import Foundation

struct ClipItem: Codable, Identifiable, Equatable {
    var id = UUID()
    var text: String
    var rtf: Data?
    var date: Date
    var pinned = false
    var sourceApp: String?
}
