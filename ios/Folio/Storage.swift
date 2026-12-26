import Foundation

/// A vote only rewrites the library, never the (potentially large) catch-up.
actor Storage {
    private let folder: URL
    private var revision = 0

    init(folder: URL = URL.applicationSupportDirectory) { self.folder = folder }

    private struct Cache: Codable {
        var categories: [String]
        var edition: Edition
    }

    private func write(_ value: some Encodable, to name: String) throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try JSONEncoder().encode(value).write(to: folder.appending(path: name), options: .atomic)
    }

    private func read<T: Decodable>(_ name: String) throws -> T? {
        let path = folder.appending(path: name)
        guard FileManager.default.fileExists(atPath: path.path) else { return nil }
        return try JSONDecoder().decode(T.self, from: Data(contentsOf: path))
    }

    func load() throws -> Library {
        var library: Library = try read("library.json") ?? Library()
        // The caches can be downloaded again. Never discard votes if a cache is corrupt.
        if let daily: Cache = try? read("daily.json"), daily.categories == library.settings.categories {
            library.daily = daily.edition
        }
        if let history: Cache = try? read("history.json"), history.categories == library.settings.categories {
            library.history = history.edition
        }
        return library
    }

    func save(_ library: Library, revision: Int) throws {
        guard revision > self.revision else { return }
        var state = library
        state.daily = nil
        state.history = nil
        try write(state, to: "library.json")
        self.revision = revision
    }

    func save(_ edition: Edition, categories: [String]) throws {
        try write(Cache(categories: categories, edition: edition),
                  to: edition.days == nil ? "daily.json" : "history.json")
    }
}
