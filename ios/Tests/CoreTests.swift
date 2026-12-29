import Foundation

private let day = try! Date("2024-03-01T04:30:00Z", strategy: .iso8601)

private func atom(_ id: String, start: Int = 0, count: Int = 1) -> Data {
    Data("""
    <feed xmlns="http://www.w3.org/2005/Atom" xmlns:opensearch="http://a9.com/-/spec/opensearch/1.1/">
      <opensearch:totalResults>\(count)</opensearch:totalResults>
      <opensearch:startIndex>\(start)</opensearch:startIndex>
      <title>Example’s articles on arXiv</title>
      <entry><title>Paper \(id)</title><id>http://arxiv.org/abs/\(id)v3</id>
        <published>2024-02-29T04:31:00Z</published><updated>2024-03-22T04:31:00Z</updated>
        <category term="cs.LG"/><author><name>Test Author</name></author>
        <summary>Signal &amp; noise</summary></entry>
    </feed>
    """.utf8)
}

private let rss = Data("""
<rss xmlns:dc="example" xmlns:arxiv="arxiv"><channel>
  <pubDate>Fri, 1 Mar 2024 00:00:00 -0500</pubDate>
  <item><arxiv:announce_type>replace</arxiv:announce_type></item>
  <item>
    <title>Stars</title><link>https://arxiv.org/abs/2402.00001</link>
    <category>cs.LG</category><dc:creator>Test Author (Foo, Bar), Second Author</dc:creator>
    <description><![CDATA[arXiv:2402.00001 Announce Type: cross
    Abstract: Stars in space.]]></description>
  </item>
</channel></rss>
""".utf8)

@main
struct CoreTests {
    static func main() async throws {
        let variables = "Search for $B$ and $μ$ mesons".paperText
        precondition(String(variables.characters) == "Search for B and μ mesons")
        precondition(variables.runs.filter { $0.inlinePresentationIntent == .emphasized }.count == 2)
        let equations = #"Keep $B_s$, $$x$$, \$a$, $E=mc^2$ and $100."#
        precondition(String(equations.paperText.characters) == equations)
        try await feeds()
        try await profiles()
        try ranking()
        splitSelection()
        browsing()
        try await storage()
        try await workflow()
        try await summaries()
        print("Folio native reader · all core checks passed")
    }

    static func splitSelection() {
        var selection = PaperSelection()
        selection.update(["a", "b"], expanded: false)
        precondition(selection.id == nil) // A narrow window opens on the list.
        selection.update(["a", "b"], expanded: true)
        precondition(selection.id == "a")
        selection.id = "b"
        selection.update(["c", "a", "b"], expanded: true)
        precondition(selection.id == "b") // Reranking leaves the current paper open.
        selection.update(["a", "b"], expanded: false)
        precondition(selection.id == "b")
        selection.update(["a"], expanded: false)
        precondition(selection.id == nil)
        selection.update(["a"], expanded: true)
        selection.update(["b", "c"], expanded: true)
        precondition(selection.id == "b") // Filtering or removing the last bookmark.
        selection.update([], expanded: true)
        precondition(selection.id == nil)
    }

    static func feeds() async throws {
        let range = Subjects.interval(days: 3, now: day)
        let query = Subjects.query(["cs", "math.MP"], range: range)
        precondition(query.contains("cat:cs.*") && query.contains("cat:math-ph"))
        precondition(query.contains("submittedDate:[202402280000 TO 202403012359]"))
        let alias = Paper(id: "1", title: "Test", categories: ["math-ph"])
        precondition(Subjects.matches(alias, in: Subjects.expanded(["math.MP"])))
        let service = Arxiv { url in
            if url.host == "rss.arxiv.org" { return rss }
            precondition(url.host == "export.arxiv.org")
            let items = URLComponents(url: url, resolvingAgainstBaseURL: false)!.queryItems!
            let offset = Int(items.first { $0.name == "start" }!.value!)!
            return atom(offset == 0 ? "2402.00001" : "2402.00002", start: offset, count: 2)
        }
        let daily = try await service.daily(["cs.LG"])
        precondition(daily.papers.count == 1)
        precondition(daily.papers[0].abstract == "Stars in space.")
        precondition(daily.papers[0].authors == ["Test Author", "Second Author"])
        let history = try await service.catchUp(["cs.LG"], days: 2, now: day) { _ in }
        precondition(history.papers.map(\.id) == ["2402.00002", "2402.00001"])
        precondition(history.papers.first?.abstract == "Signal & noise")
        let broken = Arxiv { _ in atom("2402.00001", start: 0, count: 2) }
        do {
            _ = try await broken.catchUp(["cs.LG"], days: 2, now: day) { _ in }
            preconditionFailure("An overlapping page should be rejected")
        } catch is FolioError {}
        do {
            _ = try await service.catchUp(["cs.LG"], days: 1, now: day) { _ in }
            preconditionFailure("An out-of-range entry should be rejected")
        } catch is FolioError {}
    }

    static func profiles() async throws {
        let scholar = "https://scholar.google.com/citations?user=mock123&hl=en"
        let parsed = try Source(scholar)
        precondition(parsed == .scholar("mock123"))
        precondition((try? Source("https://malformed.invalid/?user=mock123")) == nil)
        let service = Arxiv { url in
            if url.host == "scholar.google.com" {
                return Data("""
                <div id="gsc_prf_in">Test Author</div><tr class="gsc_a_tr">
                <td><a class="gsc_a_at" href="#">Paper 2402.00001</a></td>
                <td class="gsc_a_y"><span>2024</span></td></tr>
                """.utf8)
            }
            return atom("2402.00001")
        }
        let profile = try await service.profile(scholar)
        precondition(profile.name == "Test Author" && profile.suggested == ["cs.LG"])
        let latin = Arxiv { url in
            if url.host != "scholar.google.com" { return atom("2402.00001") }
            return """
            <div id="gsc_prf_in">Test André</div><tr><a class="gsc_a_at">Étude</a>
            <td class="gsc_a_y">2024</td></tr>
            """.data(using: .isoLatin1)!
        }
        let accented = try await latin.profile(scholar)
        precondition(accented.name == "Test André" && accented.works[0].title == "Étude")
        let author = try await service.profile("https://arxiv.org/a/example_s_1.html")
        precondition(author.name == "Example" && author.works.count == 1)
        let references = try await service.references("https://arxiv.org/pdf/2402.00001v2.pdf", existing: [])
        precondition(references.map(\.id) == ["2402.00001"])
    }

    static func ranking() throws {
        let old = Paper(id: "old", title: "Tidal mass ratios", date: day.addingTimeInterval(-12 * 31_557_600))
        let new = Paper(id: "new", title: "Solar wind flares", date: day)
        let tidal = Paper(id: "2", title: "Tidal mass")
        let solar = Paper(id: "1", title: "Solar wind", authors: ["Test Author"])
        var prefs = Settings(profile: Profile(source: "", name: "Test", works: [old, new]))
        let result = try Ranking.rank([old, new, tidal, solar], settings: prefs, marks: [:], now: day)
        precondition(result.map(\.id) == ["1", "2"] && !result[0].reasons.isEmpty)
        prefs = Settings(topics: "tidal mass")
        let thematic = try Ranking.rank([solar, tidal], settings: prefs, marks: [:])
        precondition(thematic.first?.id == "2")
        prefs = Settings(authors: "test author")
        let following = try Ranking.rank([solar, tidal], settings: prefs, marks: [:])
        precondition(following.first?.id == "1")
        let votes = ["new": Mark(paper: new, vote: 1), "old": Mark(paper: old, vote: -1)]
        let learned = try Ranking.rank([solar, tidal], settings: Settings(), marks: votes)
        precondition(learned.first?.id == "1" && learned.last?.score == 0)
        let penalty = try Ranking.rank([solar, tidal], settings: Settings(), marks: ["old": votes["old"]!])
        precondition(penalty.first?.id == "1")
        let same = try Ranking.rank([solar], settings: Settings(), marks: ["1": Mark(paper: solar, vote: 1)])
        precondition(same[0].score == 0)
    }

    static func browsing() {
        let a = Paper(id: "2402.00001", title: "Stars", abstract: "This is a background sentence. Solar wind matters.",
                      authors: ["Ada Example"], categories: ["astro-ph.CO", "cs.LG"])
        let b = Paper(id: "2402.00002", title: "Wind energy", authors: ["B. Example"], categories: ["cs.LG"])
        let ranked = [Recommendation(paper: b, rank: 1), Recommendation(paper: a, rank: 2)]
        let marks = [a.id: Mark(paper: a, saved: true, vote: 1), b.id: Mark(paper: b, vote: -1)]
        var filter = PaperFilter(query: "  WIND   ada  cs.lg   00001 ")
        func results(_ page: CollectionPage) -> [Recommendation] {
            filter.results(page: page, ranked: ranked, marks: marks)
        }
        for page in CollectionPage.allCases { precondition(results(page).map(\.id) == [a.id]) }
        precondition(results(.daily)[0].rank == 2)
        filter.query = ""
        filter.toggle("astro-ph")
        precondition(results(.feedback).map(\.id) == [a.id])
        filter.vote = .lessRelevant
        precondition(results(.feedback).isEmpty)
        filter.toggle("astro-ph")
        precondition(results(.feedback).map(\.id) == [b.id])
        precondition(results(.saved).map(\.id) == [a.id])
        filter.vote = .interesting
        precondition(results(.feedback).map(\.id) == [a.id])
        let settings = Settings(topics: " solar wind, stars\ncosmology")
        precondition(settings.priorityTopics == ["solar wind", "stars", "cosmology"])
        precondition(ranked[1].excerpt(topics: settings.priorityTopics) == "Solar wind matters.")
        precondition(Edition.rangeLabel(days: 1, now: day).hasSuffix("UTC"))
        precondition(Edition.rangeLabel(days: 7, now: day).contains(" – "))
        var selected = PaperSelection()
        selected.move(1, in: ["a", "b"])
        precondition(selected.id == "a")
        selected.move(1, in: ["a", "b"])
        selected.move(1, in: ["a", "b"])
        precondition(selected.id == "b")
        selected.move(-1, in: ["a", "b"])
        precondition(selected.id == "a")
    }

    @MainActor static func workflow() async throws {
        let root = Storage(folder: URL(fileURLWithPath: CommandLine.arguments[1]).appending(path: "profiles"))
        let service = Arxiv { url in
            guard url.host == "rss.arxiv.org" else { throw FolioError("Offline test") }
            return rss
        }
        let reader = Reader(root: root, service: service)
        await reader.start()
        let settings = Settings(categories: ["cs.LG"], topics: "Stars")
        try await reader.apply(settings)
        await reader.refresh()
        precondition(reader.ranked.count == 1 && reader.ranked.first?.rank == 1)
        let first = reader.index.active
        let paper = reader.ranked[0]
        reader.mark(paper)
        reader.mark(paper, vote: 1)
        precondition(reader.needsRerank)
        await reader.rerank()
        precondition(!reader.needsRerank && reader.library.marks[paper.id]?.score == paper.score)
        reader.summaries[paper.id] = PaperSummary(answer: "Local note", model: "test", source: "Abstract")
        let other = Settings(profile: Profile(source: "Test Author", name: "Test Author", works: []),
                             categories: ["cs.LG"])
        try await reader.apply(other, adding: true)
        await reader.refresh()
        precondition(reader.library.marks.isEmpty && reader.index.active != first && reader.summaries.isEmpty)
        precondition(reader.library.settings.topics.isEmpty && reader.index.researchers.count == 2)
        let otherScope = reader.summaryScope
        try await reader.selectResearcher(first)
        precondition(reader.library.marks[paper.id]?.vote == 1 && reader.summaryScope != otherScope)
        do {
            try await reader.apply(other, adding: true)
            preconditionFailure("An existing researcher must be switched to, not duplicated.")
        } catch is FolioError {}
        let folder = root.scoped(to: first)
        let last = Edition(papers: [paper.paper], date: day, days: 7, categories: settings.categories)
        try await folder.save(last)
        let older = Edition(papers: [paper.paper], date: day.addingTimeInterval(-86_400), categories: settings.categories)
        try await folder.save(older)
        let restored = Reader(root: root, service: service)
        await restored.start()
        precondition(restored.index.active == first && restored.library.marks[paper.id]?.saved == true)
        await restored.display(.catchUp)
        precondition(restored.page == .catchUp && restored.refreshDays == 7)
        await restored.refresh()
        precondition(restored.error == "Offline test" && restored.edition?.date == day)
        await restored.display(.daily, day: older.day)
        precondition(restored.edition?.day == older.day)
        await restored.display(.feedback)
        await restored.refresh()
        precondition(restored.page == .feedback)
        try await restored.apply(Settings(categories: ["cs"]))
        await restored.refresh()
        precondition(restored.library.history == nil && restored.library.marks[paper.id]?.saved == true)
        let loaded = try await folder.load()
        precondition(loaded.history == nil && loaded.settings.categories == ["cs"])
    }

    static func storage() async throws {
        var state = Library(settings: Settings(categories: ["cs.LG"]))
        let database = Storage(folder: URL(fileURLWithPath: CommandLine.arguments[1]))
        let paper = Paper(id: "2402.00001", title: "Offline")
        state.update(paper, vote: nil)
        state.update(paper, vote: 1)
        state.update(paper, vote: 1)
        precondition(state.marks[paper.id]?.saved == true && state.marks[paper.id]?.vote == 0)
        state.checked = day
        state.daily = Edition(papers: [paper], date: day, categories: state.settings.categories)
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        precondition(!state.shouldCheck(at: day, calendar: calendar))
        precondition(state.shouldCheck(at: day.addingTimeInterval(10800), calendar: calendar))
        try await database.save(state.daily!)
        try await database.save(state, revision: 2)
        try await database.save(Library(), revision: 1)
        let loaded = try await database.load()
        precondition(loaded.marks[paper.id]?.saved == true && loaded.daily?.papers.count == 1)
        state.settings.categories = ["cs.CV"]
        try await database.save(state, revision: 3)
        let changed = try await database.load()
        precondition(changed.daily == nil)
        for i in 0..<48 {
            let time = day.addingTimeInterval(Double(i) * 86_400)
            try await database.save(Edition(papers: [paper], date: time, categories: ["cs.CV"]))
        }
        let dates = await database.dates()
        precondition(dates.count == 45 && dates.last == Edition.day(day) + 3)
        let oldest = try await database.archived(dates.last!)
        precondition(oldest.papers.first?.id == paper.id)
        let latest = try await database.load()
        precondition(latest.daily?.day == dates.first)
        try Data("corrupt".utf8).write(to: URL(fileURLWithPath: CommandLine.arguments[1])
            .appending(path: "Editions/\(dates[0]).json"))
        let recovered = try await database.load()
        precondition(recovered.daily == nil && recovered.marks[paper.id]?.saved == true)
    }
}
