import SwiftUI

/// "make it better": pick an action on the left, compare before and after on the right.
struct ActionsView: View {
    @ObservedObject var model: ActionsModel
    @ObservedObject private var settings: AISettings

    init(model: ActionsModel) {
        self.model = model
        settings = model.settings
    }

    var body: some View {
        VStack(spacing: 0) {
            header
            Theme.ink.frame(height: 2)
            HStack(spacing: 0) {
                sidebar.frame(width: 240)
                Theme.ink.frame(width: 2)
                detail
            }
        }
        .frame(width: PopupRoot.actionsSize.width, height: PopupRoot.actionsSize.height)
        .foregroundColor(Theme.ink)
        .signBox(radius: 16, line: 2.5, shadow: 9)
        .overlay(alignment: .topTrailing) {
            if let seconds = model.seconds {
                Text(String(format: "%.1fs ⚡", seconds))
                    .sticker(Theme.orange, text: Theme.ink, angle: -7)
                    .offset(x: 2, y: -15)
            }
        }
    }

    private var header: some View {
        HStack(spacing: 12) {
            Button { model.onBack() } label: {
                Text("← back")
                    .font(.system(size: 12, weight: .heavy))
                    .padding(.horizontal, 9)
                    .frame(height: 24)
                    .signBox(Theme.yellow, radius: 6, line: 1.5)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            Text("make it better ✦")
                .font(.system(size: 20, weight: .black))
                .kerning(-0.5)
            Spacer()
            Text(settings.enabled ? settings.label : "AI is off")
                .font(.system(size: 12, weight: .bold))
                .lineLimit(1)
        }
        .padding(.horizontal, 20)
        .frame(height: 58)
    }

    private var sidebar: some View {
        ScrollView {
            VStack(spacing: 0) {
                ForEach(Array(model.actions.enumerated()), id: \.element.name) { index, action in
                    let selected = index == model.selection
                    HStack {
                        Text(action.name).font(.system(size: 14, weight: action.isAI ? .semibold : .regular))
                        Spacer()
                        if let key = action.key {
                            Text("⌘\(key)").font(.system(size: 11, weight: .bold))
                        }
                    }
                    .padding(.horizontal, 18)
                    .frame(height: 42)
                    .background(selected ? Theme.paleYellow : .white)
                    .contentShape(Rectangle())
                    .onTapGesture { model.run(named: action.name) }
                    Theme.ink.frame(height: 1.5)
                }
            }
        }
    }

    private var detail: some View {
        VStack(alignment: .leading, spacing: 14) {
            if !model.action.options.isEmpty {
                HStack(spacing: 7) {
                    ForEach(model.action.options, id: \.self) { option in
                        Pill(title: option, selected: option == model.option) { model.choose(option) }
                    }
                }
            }

            VStack(alignment: .leading, spacing: 6) {
                label("BEFORE")
                Text(String(model.text.prefix(600)))
                    .font(.system(size: 13))
                    .strikethrough(model.result != nil)
                    .foregroundColor(Theme.grey)
                    .lineLimit(3)
            }

            VStack(alignment: .leading, spacing: 8) {
                label("AFTER ✦")
                after.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            }
            .padding(16)
            .signBox(Theme.paleYellow, radius: 11, shadow: 4)

            buttons
        }
        .padding(20)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private func label(_ text: String) -> some View {
        Text(text).font(.system(size: 11, weight: .heavy)).kerning(1)
    }

    @ViewBuilder private var after: some View {
        if let result = model.result {
            ScrollView {
                Text(String(result.prefix(20_000)))
                    .font(.system(size: 14))
                    .lineSpacing(3)
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        } else if model.running {
            HStack(spacing: 8) {
                ProgressView().controlSize(.small)
                Text("Thinking…")
            }
        } else if let message = model.message {
            Text(message).textSelection(.enabled)
        } else if !settings.enabled {
            Text("AI actions are off. Turn them on in Settings.")
        } else {
            Text("Press ↵ to run. Your text is sent only when you do.")
                .foregroundColor(Theme.grey)
        }
    }

    private var buttons: some View {
        HStack(spacing: 10) {
            Spacer()
            if let result = model.result {
                Button("Save as new") { model.onSave(result) }.buttonStyle(SignButtonStyle(filled: false))
                Button("Copy it ↵") { model.onCopy(result) }.buttonStyle(SignButtonStyle())
            } else if model.action.isAI && !settings.enabled {
                Button("Open Settings") { model.onOpenSettings() }.buttonStyle(SignButtonStyle())
            } else if model.action.isAI {
                Button("Run ↵") { model.run() }
                    .buttonStyle(SignButtonStyle())
                    .disabled(model.running)
            }
        }
        .frame(height: 36)
    }
}
