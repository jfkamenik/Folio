import Foundation

struct Recommendation: Identifiable, Sendable {
    let paper: Paper
    var rank: Int?
    var score = 0
    var reasons: [String] = []
    var relatedTitles: [String] = []
    var id: String { paper.id }
}

enum Ranking {
    private static let stop: Set<String> = Set("""
    the a an of in for that these this those we they be is are as at which it if with on from and
    by or to where than also but its have has had their there can into using use how our will
    results paper present show based between study find such new more about through these used known
    model some not given two first both one over other mathrm text bf frac textit left right begin end
    """.split(whereSeparator: \.isWhitespace).map(String.init))

    static func canonical(_ s: String) -> String {
        s.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "en_US"))
            .split(whereSeparator: { !$0.isLetter && !$0.isNumber }).joined(separator: " ")
    }

    private static func terms(_ paper: Paper) -> [String: Double] {
        var weights = [String: Double]()
        for (text, weight) in [(paper.title, 3.0), (paper.abstract, 1.0)] {
            var previous: String?
            for word in canonical(text).split(separator: " ").map(String.init) {
                guard word.count > 1, !stop.contains(word) else { continue }
                weights[word, default: 0] += weight
                if let previous { weights[previous + " " + word, default: 0] += weight * 0.6 }
                previous = word
            }
        }
        return weights
    }

    static func recency(_ age: Double, halfLife: Double) -> Double {
        let t = max(age, 0) / halfLife
        return 0.82 * pow(2, -t) + 0.18 * pow(2, -t / 4)
    }

    static func rank(_ papers: [Paper], settings: Settings, marks: [String: Mark],
                     now: Date = Date()) throws -> [Recommendation] {
        let works = settings.profile?.works ?? []
        let ownIDs = Set(works.map(\.id))
        let ownTitles = Set(works.map(\.titleKey))
        let topics = settings.priorityTopics.map(canonical).filter { !$0.isEmpty }
        let authors = Set(settings.authors.components(separatedBy: .newlines).map(canonical).filter { !$0.isEmpty })
        let votes = marks.values.filter { $0.vote != 0 }.sorted { $0.changed > $1.changed }.prefix(240)
        let sources = works + settings.references + votes.map(\.paper)
        var frequencies: [String: Double] = [:]
        // Keep memory independent of the number of candidate vectors in a long catch-up.
        let strideSize = max(1, (papers.count + 499) / 500)
        let sample = stride(from: 0, to: papers.count, by: strideSize).map { papers[$0] }
        for source in (sources.isEmpty ? [] : sources + sample) {
            try Task.checkCancellation()
            for word in terms(source).keys { frequencies[word, default: 0] += 1 }
        }
        func vector(_ p: Paper) -> [String: Double] {
            var v = terms(p)
            var norm = 0.0
            for (word, count) in v {
                let idf = log((1 + Double(sources.count + sample.count)) / (1 + frequencies[word, default: 0])) + 1
                let value = log1p(count) * idf
                v[word] = value
                norm += value * value
            }
            return v.mapValues { $0 / max(sqrt(norm), 1e-8) }
        }

        var index: [String: [(Int, Double)]] = [:]
        for (i, source) in sources.enumerated() {
            for (word, weight) in vector(source) { index[word, default: []].append((i, weight)) }
        }
        let weights = works.map { work in
            let age = now.timeIntervalSince(work.date ?? now) / 31_557_600
            return recency(age, halfLife: settings.halfLife) / sqrt(max(1, Double(work.authors.count) / 15))
        }
        let total = weights.reduce(0, +)
        let voteStart = works.count + settings.references.count
        var results = [(weight: Double, item: Recommendation)]()
        for paper in papers {
            try Task.checkCancellation()
            guard !ownIDs.contains(paper.id), !ownTitles.contains(paper.titleKey) else { continue }
            var dots = Array(repeating: 0.0, count: sources.count)
            if !index.isEmpty {
                for (word, value) in vector(paper) {
                    for (i, factor) in index[word] ?? [] { dots[i] += value * factor }
                }
            }
            var score = 0.0, closest = 0.0
            var related = "", reasons = [String]()
            for i in works.indices {
                let contribution = dots[i] * weights[i]
                score += 1.35 * contribution / max(total, 1e-8)
                if contribution > closest { closest = contribution; related = works[i].title }
            }
            score += 0.65 * closest
            var matches = [String]()
            if closest > 0.05 {
                reasons.append("Similar to your work “\(related)”")
                matches.append(related)
            }
            let text = topics.isEmpty ? "" : " " + canonical(paper.title + " " + paper.abstract) + " "
            let hits = topics.filter { text.contains(" " + $0 + " ") }
            if !hits.isEmpty {
                reasons.append("Priority topics · " + hits.joined(separator: ", "))
                score += min(0.55, 0.25 * Double(hits.count))
            }
            if !authors.isEmpty, let author = paper.authors.first(where: { authors.contains(canonical($0)) }) {
                reasons.append("Following \(author)")
                score += 0.48
            }
            if let i = (works.count..<voteStart).max(by: { dots[$0] < dots[$1] }) {
                score += dots[i]
                if dots[i] > 0.04 {
                    reasons.append("Reference · \(sources[i].title)")
                    matches.append(sources[i].title)
                }
            }
            var up = 0.0, down = 0.0
            for (i, vote) in votes.enumerated() where vote.id != paper.id {
                let match = dots[voteStart + i]
                if vote.vote > 0 { up = max(up, match) } else { down = max(down, match) }
            }
            score += 0.55 * (up - down)
            if up > 0.12 { reasons.append("Similar to papers you found interesting") }
            if down > 0.12 { reasons.append("Similar to papers you marked less relevant") }
            let points = Int((100 * (1 - exp(-2 * max(0, score)))).rounded())
            results.append((score, Recommendation(paper: paper, score: points, reasons: reasons, relatedTitles: matches)))
        }
        // Preserve the penalty from negative votes even when both displayed scores round to zero.
        results.sort {
            if $0.weight != $1.weight { return $0.weight > $1.weight }
            return $0.item.id > $1.item.id
        }
        return results.enumerated().map { index, result in
            var item = result.item
            item.rank = index + 1
            return item
        }
    }
}
