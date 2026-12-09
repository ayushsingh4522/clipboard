import AppKit

enum Copier {
    static func copy(_ item: ClipItem, plainText: Bool, to pb: NSPasteboard = .general) {
        pb.clearContents()
        if !plainText, let rtf = item.rtf {
            pb.setData(rtf, forType: .rtf)
        }
        pb.setString(item.text, forType: .string)
    }
}
