import Foundation

enum CollectionPage: String, CaseIterable {
    case daily = "Daily feed", catchUp = "Catch up", saved = "Saved", feedback = "Feedback"

    var icon: String {
        switch self {
        case .daily: "text.book.closed"
        case .catchUp: "calendar"
        case .saved: "bookmark"
        case .feedback: "hand.thumbsup"
        }
    }

    var isFeed: Bool { self == .daily || self == .catchUp }
}

enum PaperDisplay: String, CaseIterable {
    case abstracts = "Abstracts", summaries = "AI summaries", excerpts = "Excerpts", compact = "Compact list"

    var icon: String {
        switch self {
        case .abstracts: "text.alignleft"
        case .summaries: "sparkles"
        case .excerpts: "text.quote"
        case .compact: "list.bullet"
        }
    }
}

enum VoteFilter: Int, CaseIterable {
    case all = 0, interesting = 1, lessRelevant = -1

    var title: String {
        switch self {
        case .all: "All"
        case .interesting: "Interesting"
        case .lessRelevant: "Less relevant"
        }
    }
}

/// Apply the same filters to every collection, including saved and rated papers.
struct PaperFilter: Equatable {
    var query = ""
    var subject: String?
    var vote = VoteFilter.all

    mutating func toggle(_ code: String) { subject = subject == code ? nil : code }

    func results(page: CollectionPage, ranked: [Recommendation], marks: [String: Mark]) -> [Recommendation] {
        let terms = query.lowercased().split(whereSeparator: \.isWhitespace).map(String.init)
        let categories = subject.map { Subjects.expanded([$0]) }
        func matches(_ paper: Paper) -> Bool {
            if let categories, !Subjects.matches(paper, in: categories) { return false }
            guard !terms.isEmpty else { return true }
            let fields = [paper.id, paper.title, paper.abstract] + paper.authors + paper.categories
            let text = fields.joined(separator: " ").lowercased()
            return terms.allSatisfy { text.contains($0) }
        }
        if page.isFeed {
            return terms.isEmpty && categories == nil ? ranked : ranked.filter { matches($0.paper) }
        }
        return marks.values.filter { mark in
            let include = page == .saved ? mark.saved : mark.vote != 0 && (vote == .all || vote.rawValue == mark.vote)
            return include && matches(mark.paper)
        }.sorted { $0.changed > $1.changed }.map { $0.recommendation }
    }
}

extension Settings {
    var priorityTopics: [String] {
        topics.split { $0 == "," || $0.isNewline }.map { String($0).cleaned }.filter { !$0.isEmpty }
    }
}

extension Recommendation {
    /// Pick one complete sentence locally. No model request or synthetic text.
    func excerpt(topics: [String]) -> String {
        let wanted = topics.map(Ranking.canonical).filter { !$0.isEmpty }
        let related = Set(Ranking.canonical(([paper.title] + relatedTitles).joined(separator: " "))
            .split(separator: " ").filter { $0.count > 3 })
        var best = paper.abstract
        var bestScore = -1
        paper.abstract.enumerateSubstrings(in: paper.abstract.startIndex..., options: .bySentences) { part, _, _, _ in
            guard let part else { return }
            let text = " " + Ranking.canonical(part) + " "
            let hits = wanted.filter { text.contains(" " + $0 + " ") }
            let score = hits.count * 10 + related.intersection(text.split(separator: " ")).count
            if score > bestScore { best = part.cleaned; bestScore = score }
        }
        return best
    }
}
