import Foundation

/// A local text transform, applied to an item before copying it.
struct QuickAction {
    let name: String
    /// Returns nil when the action doesn't apply to this text.
    let apply: (String) -> String?

    static let all = [
        QuickAction(name: "Trim whitespace") { $0.trimmingCharacters(in: .whitespacesAndNewlines) },
        QuickAction(name: "UPPERCASE") { $0.uppercased() },
        QuickAction(name: "lowercase") { $0.lowercased() },
        QuickAction(name: "Title Case") { $0.capitalized },
        QuickAction(name: "Format JSON", apply: formatJSON),
        QuickAction(name: "Remove link tracking", apply: removeTracking),
    ]

    /// The actions that would change this item. Images and files have none.
    static func available(for item: ClipItem) -> [QuickAction] {
        guard item.image == nil, item.files == nil else { return [] }
        return all.filter { action in
            guard let result = action.apply(item.text) else { return false }
            return result != item.text
        }
    }

    /// Re-indents without re-encoding, so key order and numbers stay exactly as written.
    private static func formatJSON(_ text: String) -> String? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.hasPrefix("{") || trimmed.hasPrefix("["),
              (try? JSONSerialization.jsonObject(with: Data(trimmed.utf8))) != nil else { return nil }

        var out = ""
        var depth = 0
        var inString = false
        var escaped = false
        var justOpened = false
        func newline() { out += "\n" + String(repeating: "  ", count: depth) }

        for c in trimmed.unicodeScalars {
            if inString {
                out.unicodeScalars.append(c)
                if escaped { escaped = false }
                else if c == "\\" { escaped = true }
                else if c == "\"" { inString = false }
                continue
            }
            if c == " " || c == "\n" || c == "\r" || c == "\t" { continue }
            let closing = c == "}" || c == "]"
            if justOpened && !closing { newline() }
            if closing {
                depth -= 1
                if !justOpened { newline() }
            }
            justOpened = c == "{" || c == "["
            out.unicodeScalars.append(c)
            if justOpened { depth += 1 }
            if c == "," { newline() }
            if c == ":" { out += " " }
            if c == "\"" { inString = true }
        }
        return out
    }

    private static func removeTracking(_ text: String) -> String? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard var url = URLComponents(string: trimmed), url.scheme?.hasPrefix("http") == true,
              let query = url.percentEncodedQueryItems else { return nil }
        let trackers: Set = ["fbclid", "gclid", "dclid", "msclkid", "mc_cid", "mc_eid", "igshid"]
        let kept = query.filter { !$0.name.hasPrefix("utm_") && !trackers.contains($0.name) }
        guard kept.count < query.count else { return nil }
        url.percentEncodedQueryItems = kept.isEmpty ? nil : kept
        return url.string
    }
}
