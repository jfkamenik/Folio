import Foundation

/// All public requests go through this gate. A foreground refresh and a profile
/// preview can overlap; reserve the slot before sleeping so requests stay serial.
actor Arxiv {
    private var next = ContinuousClock.now
    private var inFlight = false
    private let session: URLSession

    private let transport: (@Sendable (URL) async throws -> Data)?

    init(transport: (@Sendable (URL) async throws -> Data)? = nil) {
        self.transport = transport
        let config = URLSessionConfiguration.ephemeral
        config.httpMaximumConnectionsPerHost = 1
        config.httpShouldSetCookies = false
        config.timeoutIntervalForRequest = 35
        session = URLSession(configuration: config)
    }

    private func data(_ base: String, _ query: [String: String] = [:]) async throws -> Data {
        guard var parts = URLComponents(string: base) else { throw FolioError("Invalid request.") }
        if !query.isEmpty {
            parts.queryItems = query.sorted(by: { $0.key < $1.key }).map { URLQueryItem(name: $0.key, value: $0.value) }
        }
        guard let url = parts.url else { throw FolioError("Invalid request.") }
        if let transport { return try await transport(url) }
        while inFlight { try await Task.sleep(for: .milliseconds(150)) }
        inFlight = true
        defer { inFlight = false }
        try await Task.sleep(until: next, clock: .continuous)
        try Task.checkCancellation()
        next = .now + .milliseconds(3100)
        var request = URLRequest(url: url)
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "dev"
        request.setValue("Folio/\(version) (https://github.com/jfkamenik/Folio)", forHTTPHeaderField: "User-Agent")
        let (body, response) = try await session.data(for: request)
        let code = (response as? HTTPURLResponse)?.statusCode ?? 0
        guard code == 200 else {
            if code == 429 { next = .now + .seconds(30) }
            throw FolioError("\(parts.host ?? "Server") returned HTTP \(code). Try again later.")
        }
        guard body.count <= 32 * 1024 * 1024 else { throw FolioError("Large response. Choose fewer subjects.") }
        return body
    }

    func pdf(_ url: URL) async throws -> Data {
        try await data(url.absoluteString)
    }

    private func atom(_ query: String, start: Int = 0, count: Int = 100) async throws -> Metadata {
        let bytes = try await data("https://export.arxiv.org/api/query",
                                   ["search_query": query, "start": "\(start)", "max_results": "\(count)",
                                    "sortBy": "submittedDate", "sortOrder": "descending"])
        return try Metadata.read(bytes)
    }

    private func byName(_ name: String) async throws -> [Paper] {
        let terms = Ranking.canonical(name)
        return try await atom("au:\"\(terms)\"").papers
    }

    func profile(_ source: String) async throws -> Profile {
        var profile: Profile
        switch try Source(source) {
        case .author(let id):
            let result = try Metadata.read(await data("https://arxiv.org/a/\(id).atom"))
            let label = result.feedName.replacingOccurrences(of: #"['’]s articles on arXiv$"#,
                                                             with: "", options: .regularExpression)
            profile = Profile(source: source, name: label.isEmpty ? id : label, works: result.papers)
        case .name(let name):
            profile = Profile(source: source, name: name, works: try await byName(name))
        case .scholar(let id):
            let html = try await data("https://scholar.google.com/citations",
                                      ["user": id, "pagesize": "100", "hl": "en", "sortby": "pubdate"])
            // Scholar can return ISO-8859-1, including accented author names.
            let page = String(data: html, encoding: .utf8) ?? String(data: html, encoding: .isoLatin1) ?? ""
            profile = try Source.parseScholar(page, source: source)
            if let papers = try? await byName(profile.name) {
                profile.works = profile.works.map { work in
                    papers.first { $0.titleKey == work.titleKey } ?? work
                }
            }
        }
        try Task.checkCancellation()
        var seen = Set<String>()
        profile.works = Array(profile.works.filter { $0.date != nil && seen.insert($0.titleKey).inserted }
            .sorted { $0.date! > $1.date! }.prefix(100))
        guard !profile.works.isEmpty else { throw FolioError("No dated publications found. Try a different source.") }
        return profile
    }

    func references(_ text: String, existing: [Paper]) async throws -> [Paper] {
        let lines = text.split(whereSeparator: \.isNewline).map { String($0).cleaned }.filter { !$0.isEmpty }
        let ids = lines.compactMap(\.paperID)
        guard ids.count == lines.count, ids.count <= 20 else {
            throw FolioError("Enter up to 20 arXiv IDs or links, one per line.")
        }
        let missing = ids.filter { id in !existing.contains { $0.id == id } }
        var available = existing
        if !missing.isEmpty {
            let bytes = try await data("https://export.arxiv.org/api/query",
                                       ["id_list": missing.joined(separator: ","), "max_results": "20"])
            available += try Metadata.read(bytes).papers
        }
        return try Set(ids).sorted().map { id in
            guard let paper = available.first(where: { $0.id == id }) else {
                throw FolioError("No arXiv record found for \(id).")
            }
            return paper
        }
    }

    private func merge(_ paper: Paper, into all: inout [String: Paper]) {
        guard var current = all[paper.id] else { all[paper.id] = paper; return }
        for category in paper.categories where !current.categories.contains(category) {
            current.categories.append(category)
        }
        all[paper.id] = current
    }

    func daily(_ categories: [String]) async throws -> Edition {
        var groups = stride(from: 0, to: categories.count, by: 16).map { Array(categories.dropFirst($0).prefix(16)) }
        var release: Date?
        var all = [String: Paper]()
        while let group = groups.popLast() {
            let bytes = try await data("https://rss.arxiv.org/rss/" + group.joined(separator: "+"))
            let page = try Metadata.read(bytes)
            if page.count >= 2000 {
                guard group.count > 1 else { throw FolioError("RSS limit reached. Use Catch up for all submissions.") }
                groups += [Array(group.prefix(group.count / 2)), Array(group.dropFirst(group.count / 2))]
                continue
            }
            guard let date = page.announcement, release == nil || date == release else {
                throw FolioError("Announcement dates don’t match. Try again later.")
            }
            release = date
            for paper in page.papers { merge(paper, into: &all) }
        }
        guard let release else { throw FolioError("Select at least one subject.") }
        return Edition(papers: all.values.sorted { $0.id > $1.id }, date: release, categories: categories)
    }

    func catchUp(_ categories: [String], days: Int, now: Date = Date(),
                 progress: @Sendable (Int) async -> Void) async throws -> Edition {
        guard (1...30).contains(days), !categories.isEmpty else {
            throw FolioError("Choose subjects and a catch-up length from 1 to 30 days.")
        }
        let interval = Subjects.interval(days: days, now: now)
        var all = [String: Paper]()
        for offset in stride(from: 0, to: categories.count, by: 16) {
            let group = Array(categories.dropFirst(offset).prefix(16))
            let selected = Subjects.expanded(group)
            var ranges = [interval]
            while let range = ranges.popLast() {
                let query = Subjects.query(group, range: range)
                var start = 0
                var expected: Int?
                var pageIDs = Set<String>()
                while true {
                    let page = try await atom(query, start: start, count: 500)
                    guard let total = page.total, page.start == start, expected == nil || expected == total else {
                        throw FolioError("The arXiv index changed during catch-up. Please retry.")
                    }
                    if total > 10_000 && range.duration > 60 {
                        let mid = range.start.addingTimeInterval(floor(range.duration / 120) * 60)
                        ranges += [DateInterval(start: range.start, end: mid), DateInterval(start: mid, end: range.end)]
                        break
                    }
                    expected = total
                    for paper in page.papers {
                        guard let date = paper.date, date >= range.start && date < range.end,
                              Subjects.matches(paper, in: selected), pageIDs.insert(paper.id).inserted else {
                            throw FolioError("arXiv returned overlapping or out-of-range results. Please retry.")
                        }
                        merge(paper, into: &all)
                    }
                    start += page.count
                    await progress(all.count)
                    if start == total { break }
                    guard page.count > 0, start < total else {
                        throw FolioError("arXiv returned an incomplete list. Try fewer days.")
                    }
                }
            }
        }
        return Edition(papers: all.values.sorted { $0.id > $1.id }, date: now, days: days, categories: categories)
    }
}
