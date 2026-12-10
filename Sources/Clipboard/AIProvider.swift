import Foundation
import Security

/// Where AI actions are sent: a command-line tool you already have, or an API.
enum AIProvider: String, CaseIterable, Identifiable {
    case claudeCode, codex, openCode, anthropic, openAI, compatible

    var id: String { rawValue }

    static let tools: [AIProvider] = [.claudeCode, .codex, .openCode]
    static let apis: [AIProvider] = [.anthropic, .openAI, .compatible]

    var name: String {
        switch self {
        case .claudeCode: return "Claude Code"
        case .codex: return "Codex"
        case .openCode: return "OpenCode"
        case .anthropic: return "Anthropic"
        case .openAI: return "OpenAI"
        case .compatible: return "OpenAI-compatible URL"
        }
    }

    var command: String? {
        switch self {
        case .claudeCode: return "claude -p"
        case .codex: return "codex exec"
        case .openCode: return "opencode run"
        default: return nil
        }
    }

    var defaultModel: String {
        switch self {
        case .anthropic: return "claude-haiku-5-5"
        case .openAI: return "gpt-5-mini"
        default: return ""
        }
    }

    /// Apps launched from Finder get a minimal PATH, so look in the usual install places.
    static var searchPaths: [String] {
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        return ["/opt/homebrew/bin", "/usr/local/bin", "\(home)/.local/bin", "\(home)/.claude/local",
                "\(home)/.opencode/bin", "\(home)/.npm-global/bin", "\(home)/.bun/bin"]
    }

    var executablePath: String? {
        guard let binary = command?.split(separator: " ").first else { return nil }
        return Self.searchPaths.map { "\($0)/\(binary)" }
            .first { FileManager.default.isExecutableFile(atPath: $0) }
    }
}

/// AI preferences. API keys live in the Keychain, everything else in UserDefaults.
final class AISettings: ObservableObject {
    private let defaults: UserDefaults

    @Published var enabled: Bool { didSet { defaults.set(enabled, forKey: "aiEnabled") } }
    @Published var provider: AIProvider { didSet { defaults.set(provider.rawValue, forKey: "aiProvider") } }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        enabled = defaults.bool(forKey: "aiEnabled")
        provider = AIProvider(rawValue: defaults.string(forKey: "aiProvider") ?? "") ?? .claudeCode
    }

    func model(for provider: AIProvider) -> String {
        defaults.string(forKey: "aiModel.\(provider.rawValue)") ?? provider.defaultModel
    }

    func setModel(_ model: String, for provider: AIProvider) {
        defaults.set(model, forKey: "aiModel.\(provider.rawValue)")
    }

    var baseURL: String {
        get { defaults.string(forKey: "aiBaseURL") ?? "http://localhost:11434/v1" }
        set { defaults.set(newValue, forKey: "aiBaseURL") }
    }

    /// Shown in the actions panel, for example "Claude Code · Haiku".
    var label: String {
        switch provider {
        case .claudeCode: return "Claude Code · Haiku"
        case .codex, .openCode: return provider.name
        case .anthropic, .openAI: return "\(provider.name) · \(model(for: provider))"
        case .compatible: return model(for: provider)
        }
    }

    var config: AIConfig {
        AIConfig(provider: provider, model: model(for: provider), baseURL: baseURL,
                 apiKey: AIProvider.apis.contains(provider) ? Keychain.read(provider.rawValue) : "")
    }
}

struct AIConfig {
    var provider: AIProvider
    var model: String
    var baseURL: String
    var apiKey: String
}

enum Keychain {
    private static func query(_ account: String) -> [CFString: Any] {
        [kSecClass: kSecClassGenericPassword, kSecAttrService: "dev.clipboard.Clipboard", kSecAttrAccount: account]
    }

    static func read(_ account: String) -> String {
        var q = query(account)
        q[kSecReturnData] = true
        var result: AnyObject?
        guard SecItemCopyMatching(q as CFDictionary, &result) == errSecSuccess,
              let data = result as? Data else { return "" }
        return String(decoding: data, as: UTF8.self)
    }

    /// An empty value removes the entry.
    static func write(_ value: String, _ account: String) {
        SecItemDelete(query(account) as CFDictionary)
        guard !value.isEmpty else { return }
        var q = query(account)
        q[kSecValueData] = Data(value.utf8)
        let status = SecItemAdd(q as CFDictionary, nil)
        if status != errSecSuccess { NSLog("Saving API key failed: \(status)") }
    }
}
