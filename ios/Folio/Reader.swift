import Foundation
import Observation

@MainActor @Observable
final class Reader {
    private let root: Storage
    private var storage: Storage
    let service: Arxiv
    private(set) var index = LibraryIndex()
    private(set) var library = Library()
    private(set) var dates: [Int] = []
    private(set) var page = CollectionPage.daily
    private(set) var edition: Edition?
    private(set) var ranked = [Recommendation]()
    private(set) var ready = false
    private(set) var status: String?
    private(set) var needsRerank = false
    private var editing = false
    private var voteRevision = 0
    var error: String?
    private var revision = 0
    private var task: Task<Void, Never>?
    private var lastAttempt: Date?
    var summaryScope: String { "summary." + index.active.uuidString }
    var summaryOptions = SummaryOptions() {
        didSet { summaries.removeAll() }
    }
    var summaries: [String: PaperSummary] = [:]

    init(root: Storage = Storage(), service: Arxiv = Arxiv()) {
        self.root = root
        self.storage = root
        self.service = service
    }

    var personalized: Bool {
        let settings = library.settings
        return settings.profile != nil || !settings.priorityTopics.isEmpty || !settings.authors.cleaned.isEmpty ||
            !settings.references.isEmpty || library.marks.values.contains { $0.vote != 0 }
    }

    var refreshDays: Int? { page == .catchUp ? library.history?.days : nil }

    func start() async {
        guard !ready, status == nil else { return }
        status = "Opening Folio…"
        do {
            let saved = try await root.index()
            let folder = root.scoped(to: saved.active)
            let state = try await folder.load()
            await activate(saved, folder: folder, state: state)
            ready = true
            await check()
        } catch {
            status = nil
            self.error = "Unable to open the library. \(error.localizedDescription)"
        }
    }

    func check() async {
        guard ready, status == nil, library.shouldCheck(at: Date()),
              lastAttempt.map({ Date().timeIntervalSince($0) > 60 }) ?? true else { return }
        begin(days: nil, automatic: true)
        await task?.value
    }

    private func activate(_ selected: LibraryIndex, folder: Storage, state: Library) async {
        let available = await folder.dates()
        storage = folder
        index = selected
        library = state
        dates = available
        lastAttempt = nil
        summaryOptions = .load(summaryScope)
        page = .daily
        ranked = []
        edition = nil
        needsRerank = false
        status = nil
        await display(.daily)
    }

    func selectResearcher(_ id: UUID) async throws {
        guard id != index.active, index.researchers.contains(where: { $0.id == id }) else { return }
        try await changeLibrary(id: id, new: nil)
    }

    private func changeLibrary(id: UUID, new: Settings?) async throws {
        guard status == nil else { throw FolioError("Finish the current download first.") }
        editing = true
        status = "Opening library…"
        do {
            // Flush outstanding votes before changing folders.
            revision += 1
            try await storage.save(library, revision: revision)
            let folder = root.scoped(to: id)
            let state: Library
            if let new {
                state = Library(settings: new)
                revision += 1
                try await folder.save(state, revision: revision)
            } else {
                state = try await folder.load()
                guard !state.settings.categories.isEmpty else { throw FolioError("Couldn’t open this library.") }
            }
            var selected = index
            selected.select(id, profile: state.settings.profile)
            try await root.save(selected)
            await activate(selected, folder: folder, state: state)
            editing = false
            if state.shouldCheck(at: Date()) { begin(days: nil) }
        } catch {
            editing = false
            status = nil
            throw error
        }
    }

    func apply(_ settings: Settings, adding: Bool = false) async throws {
        guard status == nil else { throw FolioError("Finish the current download first.") }
        guard !settings.categories.isEmpty else { throw FolioError("Choose at least one subject.") }
        if let source = settings.profile?.source, let identity = try? Source(source),
           index.researchers.contains(where: {
               (adding || $0.id != index.active) && $0.source.flatMap { try? Source($0) } == identity
           }) {
            throw FolioError("This researcher has a library. Select it under Research profile.")
        }
        if adding {
            guard settings.profile != nil else { throw FolioError("Preview the researcher’s publications first.") }
            try await changeLibrary(id: UUID(), new: settings)
            return
        }
        editing = true
        status = "Saving changes…"
        let changed = settings.categories != library.settings.categories
        var state = library
        state.settings = settings
        if changed {
            state.daily = nil
            state.history = nil
            state.checked = nil
        }
        do {
            var selected = index
            selected.select(index.active, profile: settings.profile)
            revision += 1
            try await storage.save(state, revision: revision)
            try await root.save(selected)
            if changed { await storage.invalidateHistory() }
            if library.settings.profile?.source != settings.profile?.source, summaryOptions.personalize {
                summaryOptions.personalize = false
                try summaryOptions.save(summaryScope)
            }
            summaries.removeAll()
            index = selected
            library = state
        } catch {
            editing = false
            status = nil
            throw error
        }
        editing = false
        status = nil
        if changed {
            ranked = []
            edition = nil
            page = .daily
            needsRerank = false
            begin(days: nil)
        } else {
            await rerank()
        }
    }

    private func persist() {
        revision += 1
        Task { [storage, library, revision] in
            do { try await storage.save(library, revision: revision) }
            catch { self.error = "Couldn’t save changes. \(error.localizedDescription)" }
        }
    }

    func mark(_ item: Recommendation, vote: Int? = nil) {
        guard !editing else { return }
        library.update(item.paper, vote: vote, scored: item.rank != nil && personalized ? item : nil)
        if vote != nil {
            voteRevision += 1
            needsRerank = true
        }
        persist()
    }

    func rerank() async {
        guard let edition, status == nil else { return }
        status = "Ranking papers…"
        defer { status = nil }
        do {
            let result = try await rank(edition)
            present(result, edition: edition)
        } catch { if !Task.isCancelled { self.error = error.localizedDescription } }
    }

    func display(_ destination: CollectionPage, day: Int? = nil) async {
        guard status == nil else { return }
        guard destination.isFeed else { page = destination; return }
        status = "Ranking papers…"
        defer { status = nil }
        do {
            let next: Edition?
            if destination == .catchUp {
                guard let history = library.history else { return }
                next = history
            } else if let day, day != library.daily?.day {
                next = try await storage.archived(day)
            } else {
                next = library.daily
            }
            if let next {
                let result = try await rank(next)
                present(result, edition: next)
            } else {
                ranked = []
                edition = nil
            }
            page = destination
        } catch { if !Task.isCancelled { self.error = error.localizedDescription } }
    }

    private struct ResultSet {
        let items: [Recommendation]
        let revision: Int
    }

    private func present(_ result: ResultSet, edition: Edition) {
        self.edition = edition
        ranked = result.items
        // Ratings can change during a long calculation. Keep the action
        // available if any vote was too late for this result.
        needsRerank = result.revision != voteRevision
    }

    private func rank(_ edition: Edition) async throws -> ResultSet {
        let settings = library.settings, marks = library.marks, votes = voteRevision
        let job = Task.detached(priority: .userInitiated) {
            try Ranking.rank(edition.papers, settings: settings, marks: marks)
        }
        let items = try await withTaskCancellationHandler(operation: { try await job.value }, onCancel: { job.cancel() })
        return ResultSet(items: items, revision: votes)
    }

    private func progress(_ count: Int) { status = "Catching up · \(count) papers" }
    func cancel() { task?.cancel() }
    var canCancel: Bool { task != nil }

    func refresh() async {
        begin(days: refreshDays)
        await task?.value
    }

    func begin(days: Int?, automatic: Bool = false) {
        guard status == nil, !library.settings.categories.isEmpty else { return }
        status = days == nil ? "Checking arXiv…" : "Catching up…"
        task = Task {
            defer { status = nil; task = nil }
            let categories = library.settings.categories
            do {
                let next: Edition
                if let days {
                    next = try await service.catchUp(categories, days: days) { count in
                        await self.progress(count)
                    }
                } else {
                    lastAttempt = Date()
                    next = try await service.daily(categories)
                    if let latest = library.daily,
                       next.day < latest.day || (next.papers.isEmpty && !latest.papers.isEmpty) {
                        library.checked = Date()
                        persist()
                        if !automatic { self.error = "No newer papers. Your previous edition is still available." }
                        return
                    }
                }
                try Task.checkCancellation()
                // A foreground check must not replace a catch-up, archive or reading list.
                let current = page == .daily && edition?.day == library.daily?.day
                let show = automatic ? current : page.isFeed || days != nil
                let recommendations: ResultSet?
                if show {
                    status = "Ranking \(next.papers.count) papers…"
                    recommendations = try await rank(next)
                } else { recommendations = nil }
                try Task.checkCancellation()
                try await storage.save(next)
                if days == nil {
                    dates = await storage.dates()
                    library.daily = next
                    library.checked = Date()
                } else { library.history = next }
                if let recommendations {
                    present(recommendations, edition: next)
                    page = days == nil ? .daily : .catchUp
                }
                persist()
            } catch {
                if !Task.isCancelled { self.error = error.localizedDescription }
            }
        }
    }
}
