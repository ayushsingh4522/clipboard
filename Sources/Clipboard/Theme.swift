import SwiftUI

/// The "signage" look: yellow, ink outlines, and hard shadows.
enum Theme {
    static let yellow = Color(red: 0.976, green: 0.839, blue: 0.282)
    static let paleYellow = Color(red: 0.996, green: 0.969, blue: 0.776)
    static let ink = Color(red: 0.067, green: 0.067, blue: 0.067)
    static let grey = Color(red: 0.28, green: 0.28, blue: 0.28)
    static let orange = Color(red: 0.925, green: 0.404, blue: 0.282)
}

extension View {
    /// A filled, outlined rounded box, optionally with a solid shadow down and to the right.
    func signBox(_ fill: Color = .white, radius: CGFloat = 10, line: CGFloat = 2, shadow: CGFloat = 0) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        return background(fill)
            .clipShape(shape)
            .overlay(shape.strokeBorder(Theme.ink, lineWidth: line))
            .background(shape.fill(Theme.ink).offset(x: shadow, y: shadow).opacity(shadow > 0 ? 1 : 0))
    }

    /// A small tilted sticker, like "copied!".
    func sticker(_ fill: Color, text: Color, angle: Double) -> some View {
        font(.system(size: 13, weight: .heavy))
            .foregroundColor(text)
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .background(Capsule().fill(fill))
            .overlay(Capsule().strokeBorder(Theme.ink, lineWidth: 2))
            .rotationEffect(.degrees(angle))
    }
}

/// An outlined capsule, filled when selected.
struct Pill: View {
    let title: String
    var selected = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 12, weight: .bold))
                .foregroundColor(Theme.ink)
                .padding(.horizontal, 11)
                .frame(height: 26)
                .background(Capsule().fill(selected ? Theme.yellow : .white))
                .overlay(Capsule().strokeBorder(Theme.ink, lineWidth: 1.5))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

/// The black button with yellow text, or its outlined counterpart.
struct SignButtonStyle: ButtonStyle {
    var filled = true

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 13, weight: .bold))
            .foregroundColor(filled ? Theme.yellow : Theme.ink)
            .padding(.horizontal, 16)
            .frame(height: 36)
            .signBox(filled ? Theme.ink : .white, radius: 9)
            .opacity(configuration.isPressed ? 0.7 : 1)
            .contentShape(Rectangle())
    }
}
