import Foundation

struct Researcher: Identifiable, Codable, Sendable {
    let id: UUID
    let name: String
    let source: String?

    init(id: UUID, profile: Profile?) {
        self.id = id
        name = profile?.name ?? "My library"
        source = profile?.source
    }
}

struct LibraryIndex: Codable, Sendable {
    var active = UUID()
    var researchers: [Researcher] = []

    mutating func select(_ id: UUID, profile: Profile?) {
        active = id
        let entry = Researcher(id: id, profile: profile)
        if let position = researchers.firstIndex(where: { $0.id == id }) {
            researchers[position] = entry
        } else {
            researchers.append(entry)
        }
    }
}

/// Each researcher has their own folder. The index contains no papers or keys.
/// Editions are independent files so a vote never rewrites thousands of abstracts.
actor Storage {
    private let folder: URL
    private var revision = 0

    init(folder: URL = URL.applicationSupportDirectory.appending(path: "Folio Native")) { self.folder = folder }

    nonisolated func scoped(to id: UUID) -> Storage {
        Storage(folder: folder.appending(path: id.uuidString))
    }

    private func write(_ value: some Encodable, to name: String) throws {
        let path = folder.appending(path: name)
        try FileManager.default.createDirectory(at: path.deletingLastPathComponent(), withIntermediateDirectories: true)
        try JSONEncoder().encode(value).write(to: path, options: .atomic)
    }

    private func read<T: Decodable>(_ name: String) throws -> T? {
        let path = folder.appending(path: name)
        guard FileManager.default.fileExists(atPath: path.path) else { return nil }
        return try JSONDecoder().decode(T.self, from: Data(contentsOf: path))
    }

    func index() throws -> LibraryIndex {
        try read("researchers.json") ?? LibraryIndex()
    }

    func save(_ index: LibraryIndex) throws {
        try write(index, to: "researchers.json")
    }

    func load() throws -> Library {
        var library: Library = try read("library.json") ?? Library()
        // Never discard ratings if a downloaded file is incomplete.
        if let day = dates().first, let daily = try? archived(day), daily.categories == library.settings.categories {
            library.daily = daily
        }
        if let history: Edition = try? read("history.json"), history.categories == library.settings.categories {
            library.history = history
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

    func dates() -> [Int] {
        let files = (try? FileManager.default.contentsOfDirectory(atPath: folder.appending(path: "Editions").path)) ?? []
        return files.compactMap { name -> Int? in
            guard name.hasSuffix(".json") else { return nil }
            return Int(name.dropLast(5))
        }.sorted(by: >)
    }

    func archived(_ day: Int) throws -> Edition {
        guard let edition: Edition = try read("Editions/\(day).json"), edition.day == day else {
            throw FolioError("This edition is no longer available.")
        }
        return edition
    }

    func save(_ edition: Edition) throws {
        if edition.days != nil {
            try write(edition, to: "history.json")
        } else {
            try write(edition, to: "Editions/\(edition.day).json")
            for day in dates().dropFirst(45) {
                try? FileManager.default.removeItem(at: folder.appending(path: "Editions/\(day).json"))
            }
        }
    }

    func invalidateHistory() {
        try? FileManager.default.removeItem(at: folder.appending(path: "history.json"))
    }
}
