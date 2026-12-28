import Foundation
import Observation

@MainActor @Observable
final class Reader {
    #if os(macOS)
    static let summaryScope = "summary.mac"
    #else
    static let summaryScope = "summary.iphone"
    #endif
    var summaryOptions = SummaryOptions.load(Reader.summaryScope) {
        didSet { summaries.removeAll() }
    }
    var summaries: [String: PaperSummary] = [:]
    let service = Arxiv()
    private let storage = Storage()
    private(set) var library = Library()
    private(set) var ranked = [Recommendation]()
    private(set) var ready = false
    private(set) var status: String?
    private(set) var showingHistory = false
    private(set) var needsRerank = false
    var error: String?
    private var revision = 0
    private var task: Task<Void, Never>?
    private var lastAttempt: Date?
    var personalized: Bool {
        let settings = library.settings
        return settings.profile != nil || !settings.topics.cleaned.isEmpty || !settings.authors.cleaned.isEmpty ||
            !settings.references.isEmpty || library.marks.values.contains { $0.vote != 0 }
    }
    var edition: Edition? { showingHistory ? library.history : library.daily }

    func feed(query: String, subject: String?) -> [Recommendation] {
        let terms = query.cleaned
        guard !terms.isEmpty || subject != nil else { return ranked }
        let selected = subject.map { Subjects.expanded([$0]) }
        return ranked.filter { item in
            if let selected, !Subjects.matches(item.paper, in: selected) { return false }
            return item.paper.matches(terms)
        }
    }

    func collection(query: String, rated: Bool) -> [Mark] {
        let terms = query.cleaned
        return library.marks.values
            .filter { (rated ? $0.vote != 0 : $0.saved) && $0.paper.matches(terms) }
            .sorted { $0.changed > $1.changed }
    }

    func start() async {
        guard !ready else { return }
        do {
            library = try await storage.load()
            ready = true
            await display(history: false)
            await check()
        } catch { self.error = "Unable to open the library. \(error.localizedDescription)" }
    }

    func check() async {
        guard ready, status == nil, library.shouldCheck(at: Date()),
              lastAttempt.map({ Date().timeIntervalSince($0) > 60 }) ?? true else { return }
        await fetch()
    }

    func apply(_ settings: Settings) async throws {
        guard status == nil else { throw FolioError("Finish the current download first.") }
        let changed = settings.categories != library.settings.categories
        var state = library
        state.settings = settings
        if changed {
            state.daily = nil
            state.history = nil
            state.checked = nil
        }
        revision += 1
        try await storage.save(state, revision: revision)
        if library.settings.profile?.source != settings.profile?.source, summaryOptions.personalize {
            summaryOptions.personalize = false
            try summaryOptions.save(Self.summaryScope)
        }
        summaries.removeAll()
        library = state
        if changed {
            ranked = []
            showingHistory = false
            begin(days: nil)
        } else {
            await display(history: showingHistory)
        }
    }

    private func persist() {
        revision += 1
        Task { [library, revision] in
            do { try await storage.save(library, revision: revision) }
            catch { self.error = "Couldn’t save changes. \(error.localizedDescription)" }
        }
    }

    func mark(_ paper: Paper, vote: Int? = nil) {
        library.update(paper, vote: vote)
        if vote != nil { needsRerank = true }
        persist()
    }

    func display(history: Bool) async {
        guard status == nil else { return }
        let edition = history ? library.history : library.daily
        guard let edition else {
            showingHistory = history
            ranked = []
            return
        }
        status = "Ranking papers…"
        defer { status = nil }
        do {
            let recommendations = try await rank(edition)
            ranked = recommendations
            showingHistory = history
        } catch { if !Task.isCancelled { self.error = error.localizedDescription } }
    }

    private func rank(_ edition: Edition) async throws -> [Recommendation] {
        let settings = library.settings, marks = library.marks
        needsRerank = false
        let job = Task.detached(priority: .userInitiated) {
            try Ranking.rank(edition.papers, settings: settings, marks: marks)
        }
        return try await withTaskCancellationHandler(operation: { try await job.value }, onCancel: { job.cancel() })
    }

    private func progress(_ count: Int) { status = "Catching up · \(count) papers" }
    func cancel() { task?.cancel() }
    var canCancel: Bool { task != nil }

    func fetch(days: Int? = nil) async {
        begin(days: days)
        await task?.value
    }

    func begin(days: Int?) {
        guard status == nil, !library.settings.categories.isEmpty else { return }
        status = days == nil ? "Checking arXiv…" : "Catching up…"
        task = Task {
            defer { status = nil; task = nil }
            let categories = library.settings.categories
            do {
                let edition: Edition
                if let days {
                    edition = try await service.catchUp(categories, days: days) { count in
                        await self.progress(count)
                    }
                } else {
                    lastAttempt = Date()
                    edition = try await service.daily(categories)
                }
                try Task.checkCancellation()
                status = "Ranking \(edition.papers.count) papers…"
                let recommendations = try await rank(edition)
                try Task.checkCancellation()
                try await storage.save(edition, categories: categories)
                if days == nil {
                    library.daily = edition
                    library.checked = Date()
                } else { library.history = edition }
                ranked = recommendations
                showingHistory = days != nil
                persist()
            } catch {
                if !Task.isCancelled { self.error = error.localizedDescription }
            }
        }
    }
}
