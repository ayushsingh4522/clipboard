import AppKit

enum Copier {
    static func copy(_ item: ClipItem, imageURL: URL?, plainText: Bool, to pb: NSPasteboard = .general) {
        // Read the image before clearing, so a missing file leaves the clipboard alone.
        if item.image != nil {
            guard let imageURL, let png = try? Data(contentsOf: imageURL) else { return }
            pb.clearContents()
            pb.setData(png, forType: .png)
            return
        }
        pb.clearContents()
        if let files = item.files {
            if plainText {
                pb.setString(files.joined(separator: "\n"), forType: .string)
            } else {
                pb.writeObjects(files.map { URL(fileURLWithPath: $0) as NSURL })
            }
            return
        }
        if !plainText, let rtf = item.rtf {
            pb.setData(rtf, forType: .rtf)
        }
        pb.setString(item.text, forType: .string)
    }
}
