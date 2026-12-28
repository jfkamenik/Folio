import Foundation
import Security

struct SummaryError: LocalizedError {
    let message: String
    init(_ message: String) { self.message = message }
    var errorDescription: String? { message }
}

enum SummaryProvider: String, Codable, Sendable {
    case off = "Off"
    case openAI = "OpenAI"
    case compatible = "OpenAI compatible"
    case ollama = "Ollama on this Mac"

    var usesKey: Bool { self == .openAI || self == .compatible }
}

struct SummaryOptions: Codable, Equatable, Sendable {
    var provider: SummaryProvider = .off
    var model = ""
    var endpoint = ""
    var usePDF = true
    var personalize = false

    var destination: String {
        switch provider {
        case .openAI: "https://api.openai.com/v1/chat/completions"
        case .compatible: endpoint
        case .ollama: "http://127.0.0.1:11434/api/generate"
        case .off: ""
        }
    }

    var label: String {
        switch provider {
        case .off: "Off"
        case .compatible: (URL(string: endpoint)?.host ?? "Custom") + " · " + model
        default: provider.rawValue + " · " + model
        }
    }

    func sharingNotice(abstractOnly: Bool) -> String {
        let text = usePDF && !abstractOnly ? "title, abstract and selected PDF excerpts" : "title and abstract"
        let context = personalize ? " It will also send your priority topics and matched paper titles." : ""
        return "Folio will send this paper’s \(text).\(context) The provider’s privacy policy and any API fees apply."
    }

    func validatedURL() throws -> URL {
        guard provider != .off else { throw SummaryError("Choose a provider in AI summaries.") }
        guard !model.isEmpty, model.count <= 200, !model.contains(where: \.isWhitespace) else {
            throw SummaryError("Enter a model ID, for example gpt-5.4-mini for OpenAI.")
        }
        guard let parts = URLComponents(string: destination), let host = parts.host, !host.isEmpty,
              parts.user == nil, parts.password == nil, parts.query == nil, parts.fragment == nil,
              !destination.contains(where: \.isWhitespace), let url = parts.url else {
            throw SummaryError("Enter the full endpoint URL without a username, password, query or fragment.")
        }
        var allowed = parts.scheme == "https"
        #if os(macOS)
        if parts.scheme == "http" && host == "127.0.0.1" { allowed = true }
        #endif
        guard allowed else { throw SummaryError("Use HTTPS for the model endpoint.") }
        guard provider != .compatible || parts.path.hasSuffix("/chat/completions") else {
            throw SummaryError("Include the full path ending in /chat/completions.")
        }
        return url
    }

    static func load(_ scope: String, legacyModel: String = "") -> Self {
        if let data = UserDefaults.standard.data(forKey: scope),
           let options = try? JSONDecoder().decode(Self.self, from: data) { return options }
        // Existing Ollama profiles retain their local model and abstract-only preference.
        if !legacyModel.isEmpty {
            return Self(provider: .ollama, model: legacyModel, usePDF: false, personalize: true)
        }
        return Self()
    }

    func save(_ scope: String) throws {
        UserDefaults.standard.set(try JSONEncoder().encode(self), forKey: scope)
    }

    func key(_ scope: String, replacement: String = "") throws -> String {
        _ = try validatedURL()
        guard provider.usesKey else { return "" }
        let value = try replacement.isEmpty ? SummaryKey(scope, self).read() : replacement
        if provider == .openAI && value.isEmpty { throw SummaryError("Enter your OpenAI API key.") }
        guard value.utf8.allSatisfy({ (33...126).contains($0) }) else {
            throw SummaryError("The key contains spaces or invalid characters.")
        }
        return value
    }
}

// Credentials never pass through WebKit, SQLite, the Python worker or preferences.
// A saved bearer token cannot follow the user to a different endpoint.
struct SummaryKey {
    let service: String
    let account: String

    static func openAIKey(from data: Data) throws -> String {
        guard data.count <= 1024, let text = String(data: data, encoding: .utf8) else {
            throw SummaryError("Choose a small UTF-8 text file containing one OpenAI API key.")
        }
        let value = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard value.range(of: #"^sk-[A-Za-z0-9_-]{30,}\z"#, options: .regularExpression) != nil else {
            throw SummaryError("The file must contain only one OpenAI API key.")
        }
        return value
    }

    init(_ scope: String, _ options: SummaryOptions) {
        service = (Bundle.main.bundleIdentifier ?? "org.folio.arxiv-reader") + "." + scope
        account = options.provider.rawValue + " " + options.destination
    }

    private var query: [String: Any] {
        [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: service,
         kSecAttrAccount as String: account, kSecAttrSynchronizable as String: false]
    }

    var exists: Bool { SecItemCopyMatching(query as CFDictionary, nil) == errSecSuccess }

    func read() throws -> String {
        var attributes = query
        attributes[kSecReturnData as String] = true
        var item: CFTypeRef?
        let status = SecItemCopyMatching(attributes as CFDictionary, &item)
        if status == errSecItemNotFound { return "" }
        guard status == errSecSuccess, let bytes = item as? Data,
              let value = String(data: bytes, encoding: .utf8) else {
            throw SummaryError("Couldn’t read the key. Check Keychain access or enter a new key.")
        }
        return value
    }

    func store(_ key: String) throws {
        let value = [kSecValueData as String: Data(key.utf8)]
        var add = query.merging(value) { _, new in new }
        #if os(iOS)
        add[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
        #endif
        var status = SecItemAdd(add as CFDictionary, nil)
        if status == errSecDuplicateItem { status = SecItemUpdate(query as CFDictionary, value as CFDictionary) }
        guard status == errSecSuccess else { throw SummaryError("Couldn’t save the API key in Keychain.") }
    }

    func remove() throws {
        let status = SecItemDelete(query as CFDictionary)
        guard status == errSecSuccess || status == errSecItemNotFound else {
            throw SummaryError("Couldn’t remove the API key from Keychain.")
        }
    }
}
