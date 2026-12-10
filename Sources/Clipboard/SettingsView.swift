import ServiceManagement
import SwiftUI

enum SettingsTab: String, CaseIterable {
    case general = "General", privacy = "Privacy", shortcuts = "Shortcuts", ai = "AI ✦"
}

struct SettingsView: View {
    static let size = CGSize(width: 616, height: 620)

    @ObservedObject var ai: AISettings
    let store: HistoryStore
    let watcher: ClipboardWatcher

    @State var tab = SettingsTab.ai

    var body: some View {
        VStack(spacing: 0) {
            header
            Theme.ink.frame(height: 2)
            ScrollView {
                Group {
                    switch tab {
                    case .general: GeneralTab(store: store)
                    case .privacy: PrivacyTab(store: store, watcher: watcher)
                    case .shortcuts: ShortcutsTab()
                    case .ai: AITab(ai: ai)
                    }
                }
                .padding(28)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .frame(width: Self.size.width, height: Self.size.height)
        .background(Color.white)
        .foregroundColor(Theme.ink)
        .ignoresSafeArea()
    }

    private var header: some View {
        VStack(spacing: 12) {
            Text("Settings").font(.system(size: 13, weight: .heavy))
            HStack(spacing: 10) {
                ForEach(SettingsTab.allCases, id: \.self) { item in
                    Button { tab = item } label: {
                        Text(item.rawValue)
                            .font(.system(size: 12, weight: .bold))
                            .foregroundColor(item == tab ? Theme.yellow : Theme.ink)
                            .padding(.horizontal, 12)
                            .frame(height: 26)
                            .background(RoundedRectangle(cornerRadius: 7).fill(item == tab ? Theme.ink : .clear))
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity)
        .background(Theme.yellow)
    }
}

private func heading(_ title: String, _ subtitle: String) -> some View {
    VStack(alignment: .leading, spacing: 5) {
        Text(title).font(.system(size: 24, weight: .black)).kerning(-0.5)
        Text(subtitle).font(.system(size: 13)).foregroundColor(Theme.grey)
    }
}

private func caption(_ text: String) -> some View {
    Text(text).font(.system(size: 11, weight: .heavy)).kerning(1)
}

/// The black switch with a yellow knob.
private struct SignToggleStyle: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        Button { configuration.isOn.toggle() } label: {
            Capsule()
                .fill(configuration.isOn ? Theme.ink : Color.gray.opacity(0.35))
                .frame(width: 46, height: 26)
                .overlay(
                    Circle()
                        .fill(configuration.isOn ? Theme.yellow : .white)
                        .padding(4),
                    alignment: configuration.isOn ? .trailing : .leading
                )
        }
        .buttonStyle(.plain)
    }
}

private struct SwitchRow: View {
    let title: String
    @Binding var isOn: Bool

    var body: some View {
        HStack {
            Text(title).font(.system(size: 14, weight: .semibold))
            Spacer()
            Toggle(title, isOn: $isOn).toggleStyle(SignToggleStyle())
        }
    }
}

private struct GeneralTab: View {
    let store: HistoryStore
    @State private var launchAtLogin = SMAppService.mainApp.status == .enabled
    @State private var limit = 500

    var body: some View {
        VStack(alignment: .leading, spacing: 22) {
            heading("General", "How Clipboard behaves on your Mac.")
            SwitchRow(title: "Launch at login", isOn: Binding(get: { launchAtLogin }, set: { on in
                do {
                    if on { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
                } catch {
                    NSLog("Launch at login failed: \(error)")
                }
                launchAtLogin = SMAppService.mainApp.status == .enabled
            }))
            VStack(alignment: .leading, spacing: 10) {
                caption("ITEMS TO KEEP")
                HStack(spacing: 8) {
                    ForEach([100, 500, 1000, 2000], id: \.self) { value in
                        Pill(title: "\(value)", selected: value == limit) {
                            limit = value
                            store.limit = value
                        }
                    }
                }
                Text("Pinned items are always kept.").font(.system(size: 12)).foregroundColor(Theme.grey)
            }
        }
        .onAppear { limit = store.limit }
    }
}

private struct PrivacyTab: View {
    let store: HistoryStore
    let watcher: ClipboardWatcher
    @State private var paused = false

    var body: some View {
        VStack(alignment: .leading, spacing: 22) {
            heading("Privacy", "History stays on your Mac. Password manager copies are never saved.")
            SwitchRow(title: "Pause capture", isOn: Binding(get: { paused }, set: {
                paused = $0
                watcher.isPaused = $0
            }))
            Button("Clear history (keeps pinned)") { store.clearUnpinned() }
                .buttonStyle(SignButtonStyle(filled: false))
        }
        .onAppear { paused = watcher.isPaused }
    }
}

private struct ShortcutsTab: View {
    private let shortcuts = [
        ("Open Clipboard", "⇧⌘C"), ("Copy item", "↵"), ("Copy as plain text", "⌥↵"),
        ("Copy one of the first nine", "⌘1–9"), ("More options (rephrase…)", "→  or  right-click"), ("Preview", "⌘Y"),
        ("Pin or unpin", "⌘P"), ("Delete", "⌘⌫"), ("Close", "esc"),
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            heading("Shortcuts", "Everything works from the keyboard.")
            VStack(spacing: 0) {
                ForEach(shortcuts, id: \.0) { name, keys in
                    HStack {
                        Text(name).font(.system(size: 13))
                        Spacer()
                        Text(keys).font(.system(size: 12, weight: .bold))
                    }
                    .padding(.horizontal, 16)
                    .frame(height: 36)
                    if name != shortcuts.last?.0 { Theme.ink.frame(height: 1.5) }
                }
            }
            .signBox()
        }
    }
}

private struct AITab: View {
    @ObservedObject var ai: AISettings
    @State private var key = ""
    @State private var model = ""
    @State private var url = ""
    @State private var testing = false
    @State private var testResult = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            HStack(alignment: .top) {
                heading("AI actions", "Off until you turn it on. Text is only sent when you run an action.")
                Spacer()
                Toggle("AI actions", isOn: $ai.enabled).toggleStyle(SignToggleStyle())
            }

            caption("PICK YOUR BRAIN")
            HStack(spacing: 13) {
                ForEach(AIProvider.tools) { card($0) }
            }

            caption("OR BRING AN API KEY")
            VStack(spacing: 0) {
                ForEach(AIProvider.apis) { provider in
                    apiRow(provider)
                    if provider != AIProvider.apis.last { Theme.ink.frame(height: 1.5) }
                }
            }
            .signBox()

            HStack {
                Text(testResult)
                    .font(.system(size: 12))
                    .foregroundColor(Theme.grey)
                    .lineLimit(3)
                    .textSelection(.enabled)
                Spacer()
                Button(testing ? "Testing…" : "Test it") { test() }
                    .buttonStyle(SignButtonStyle())
                    .disabled(testing)
            }
        }
        .onAppear { load() }
        .onChange(of: ai.provider) { _ in
            testResult = ""
            load()
        }
    }

    private func card(_ provider: AIProvider) -> some View {
        let installed = provider.executablePath != nil
        let selected = ai.provider == provider
        let shape = RoundedRectangle(cornerRadius: 11, style: .continuous)
        return VStack(alignment: .leading, spacing: 6) {
            Text(provider.name).font(.system(size: 15, weight: .heavy))
            Text(provider.command ?? "").font(.system(size: 11, design: .monospaced))
            Text(installed ? "✓ installed" : "not installed")
                .font(.system(size: 12, weight: installed ? .bold : .regular))
        }
        .padding(15)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(shape.fill(selected ? Theme.yellow : .white))
        .overlay(shape.strokeBorder(Theme.ink, style: StrokeStyle(lineWidth: 2, dash: installed ? [] : [6, 4])))
        .background(shape.fill(Theme.ink).offset(x: 4, y: 4).opacity(selected ? 1 : 0))
        .contentShape(shape)
        .onTapGesture { if installed { ai.provider = provider } }
    }

    private func apiRow(_ provider: AIProvider) -> some View {
        let selected = ai.provider == provider
        return VStack(spacing: 0) {
            HStack {
                Text(provider.name).font(.system(size: 14, weight: .semibold))
                Spacer()
                Text(provider == .compatible ? "Ollama, LM Studio, OpenRouter" : "Keychain")
                    .font(.system(size: 12))
                    .foregroundColor(selected ? Theme.ink : Theme.grey)
            }
            .padding(.horizontal, 16)
            .frame(height: 42)
            .background(selected ? Theme.yellow : .white)
            .contentShape(Rectangle())
            .onTapGesture { ai.provider = provider }

            if selected {
                VStack(spacing: 8) {
                    if provider == .compatible {
                        field("URL") {
                            TextField("http://localhost:11434/v1", text: $url)
                                .onChange(of: url) { ai.baseURL = $0 }
                        }
                    }
                    field("API key") {
                        SecureField(provider == .compatible ? "Optional" : "Paste your key", text: $key)
                            .onChange(of: key) { Keychain.write($0, provider.rawValue) }
                    }
                    field("Model") {
                        TextField("Model name", text: $model)
                            .onChange(of: model) { ai.setModel($0, for: provider) }
                    }
                }
                .padding(12)
            }
        }
    }

    private func field<Content: View>(_ title: String, @ViewBuilder _ content: () -> Content) -> some View {
        HStack {
            Text(title).font(.system(size: 12, weight: .bold)).frame(width: 60, alignment: .leading)
            content()
                .textFieldStyle(.plain)
                .font(.system(size: 13))
                .padding(.horizontal, 10)
                .frame(height: 28)
                .signBox(radius: 6, line: 1.5)
        }
    }

    private func load() {
        guard AIProvider.apis.contains(ai.provider) else { return }
        // Model and URL first: writing the key field saves it under the current provider.
        model = ai.model(for: ai.provider)
        url = ai.baseURL
        key = Keychain.read(ai.provider.rawValue)
    }

    private func test() {
        testing = true
        testResult = ""
        let config = ai.config
        Task { @MainActor in
            let start = Date()
            do {
                _ = try await AIClient.complete(instruction: "Reply with the word OK.", text: "Test", config: config)
                testResult = String(format: "Last test: answered in %.1f s", Date().timeIntervalSince(start))
            } catch {
                testResult = "Test failed: \(error.localizedDescription)"
            }
            testing = false
        }
    }
}
