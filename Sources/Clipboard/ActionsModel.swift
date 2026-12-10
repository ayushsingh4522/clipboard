import Foundation

/// One entry in the ⌘K panel.
struct PanelAction {
    enum Kind {
        /// Sent to the AI provider. Builds the instruction for the chosen option.
        case ai((String) -> String)
        /// Runs on your Mac. Returns nil when there is nothing to change.
        case local((_ text: String, _ option: String) -> String?)
    }

    let name: String
    /// The letter of its ⌘ shortcut.
    var key: String?
    var options: [String] = []
    let kind: Kind

    var isAI: Bool {
        if case .ai = kind { return true }
        return false
    }

    static func all(for text: String) -> [PanelAction] {
        var list = [
            PanelAction(name: "Rephrase", key: "R", options: ["Professional", "Friendly", "Shorter", "Fix grammar"], kind: .ai {
                switch $0 {
                case "Friendly": return "Rewrite it in a warm, friendly tone."
                case "Shorter": return "Rewrite it to be much shorter while keeping the meaning."
                case "Fix grammar": return "Fix spelling, grammar, and punctuation. Change nothing else."
                default: return "Rewrite it in a clear, professional tone."
                }
            }),
            PanelAction(name: "Summarize", key: "S", kind: .ai { _ in
                "Summarize it in a few short lines."
            }),
            PanelAction(name: "Translate…", key: "T", options: ["English", "Hindi", "Spanish", "French", "German", "Japanese"], kind: .ai {
                "Translate it into \($0)."
            }),
            PanelAction(name: "Turn into LinkedIn post", kind: .ai { _ in
                "Turn it into a LinkedIn post. Don't invent facts."
            }),
            PanelAction(name: "Trim whitespace", kind: .local { text, _ in quick("Trim whitespace", text) }),
            PanelAction(name: "Change case", options: ["UPPERCASE", "lowercase", "Title Case"], kind: .local { text, option in
                quick(option, text)
            }),
        ]
        if quick("Format JSON", text) != nil {
            list.append(PanelAction(name: "Format JSON", kind: .local { text, _ in quick("Format JSON", text) }))
        }
        list.append(PanelAction(name: "Remove link tracking", kind: .local { text, _ in quick("Remove link tracking", text) }))
        return list
    }

    private static func quick(_ name: String, _ text: String) -> String? {
        guard let result = QuickAction.all.first(where: { $0.name == name })?.apply(text),
              result != text else { return nil }
        return result
    }
}

/// State of the ⌘K panel for one history item.
final class ActionsModel: ObservableObject {
    let text: String
    let actions: [PanelAction]
    let settings: AISettings
    let onCopy: (String) -> Void
    let onSave: (String) -> Void
    let onOpenSettings: () -> Void
    let onBack: () -> Void

    @Published private(set) var selection = 0
    @Published private(set) var option = ""
    @Published private(set) var result: String?
    @Published private(set) var message: String?
    @Published private(set) var running = false
    @Published private(set) var seconds: Double?

    private var task: Task<Void, Never>?

    init(text: String, settings: AISettings, onCopy: @escaping (String) -> Void,
         onSave: @escaping (String) -> Void, onOpenSettings: @escaping () -> Void,
         onBack: @escaping () -> Void) {
        self.text = text
        self.settings = settings
        self.onCopy = onCopy
        self.onSave = onSave
        self.onOpenSettings = onOpenSettings
        self.onBack = onBack
        actions = PanelAction.all(for: text)
        select(0)
    }

    var action: PanelAction { actions[selection] }

    /// Highlights an action. Local ones show their result at once; AI ones wait to be run,
    /// so browsing the list never sends anything.
    func select(_ index: Int) {
        guard actions.indices.contains(index) else { return }
        selection = index
        choose(actions[index].options.first ?? "", run: false)
    }

    func choose(_ newOption: String, run shouldRun: Bool = true) {
        cancel()
        option = newOption
        result = nil
        message = nil
        seconds = nil
        if case .local(let transform) = action.kind {
            result = transform(text, option)
            if result == nil { message = "Nothing to change." }
        } else if shouldRun {
            run()
        }
    }

    /// Selects an action by name and runs it.
    func run(named name: String) {
        guard let index = actions.firstIndex(where: { $0.name == name }) else { return }
        select(index)
        run()
    }

    func run(key: String) {
        if let match = actions.first(where: { $0.key == key }) { run(named: match.name) }
    }

    func run() {
        guard case .ai(let instruction) = action.kind, settings.enabled else { return }
        cancel()
        result = nil
        message = nil
        seconds = nil
        running = true
        let prompt = instruction(option)
        let config = settings.config
        let text = text
        task = Task { @MainActor [weak self] in
            let start = Date()
            do {
                let reply = try await AIClient.complete(instruction: prompt, text: text, config: config)
                guard !Task.isCancelled else { return }
                self?.result = reply
                self?.seconds = Date().timeIntervalSince(start)
            } catch {
                guard !Task.isCancelled else { return }
                self?.message = error.localizedDescription
            }
            self?.running = false
        }
    }

    /// What ↵ does: copy the result if there is one, otherwise run the action.
    func confirm() {
        if let result { onCopy(result) } else if !running { run() }
    }

    func nextOption() {
        let options = action.options
        guard let i = options.firstIndex(of: option) else { return }
        choose(options[(i + 1) % options.count], run: false)
    }

    func cancel() {
        task?.cancel()
        task = nil
        running = false
    }
}
