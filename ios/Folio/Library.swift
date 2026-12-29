import Foundation

/// Keep the same paper across reordering and resizing. In a collapsed split
/// view, selecting a row also opens it, so let the reader choose the first one.
struct PaperSelection {
    var id: String?

    mutating func update(_ ids: [String], expanded: Bool) {
        if let id, ids.contains(id) { return }
        id = expanded ? ids.first : nil
    }

    mutating func move(_ step: Int, in ids: [String]) {
        guard !ids.isEmpty else { id = nil; return }
        let current = id.flatMap { ids.firstIndex(of: $0) }
        id = ids[min(ids.count - 1, max(0, current.map { $0 + step } ?? 0))]
    }
}

struct Paper: Codable, Identifiable, Sendable {
    var id: String
    var title: String
    var abstract = ""
    var authors: [String] = []
    var categories: [String] = []
    var date: Date?
    var url: URL { URL(string: "https://arxiv.org/abs/" + id)! }
    var byline: String {
        authors.prefix(3).joined(separator: ", ") + (authors.count > 3 ? " et al." : "")
    }
    var publicationYear: String? {
        guard let date else { return nil }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        return String(calendar.component(.year, from: date))
    }
    var titleKey: String { title.lowercased().filter { $0.isLetter || $0.isNumber } }
}

struct Profile: Codable, Sendable {
    var source: String
    var name: String
    var works: [Paper]

    var suggested: [String] {
        let categories = works.compactMap { $0.categories.first }.filter { Subjects.all.contains($0) }
        let counts = Dictionary(grouping: categories, by: { $0 }).mapValues(\.count)
        return Array(counts.keys.sorted {
            counts[$0] == counts[$1] ? $0 < $1 : counts[$0]! > counts[$1]!
        }.prefix(7))
    }
}

struct Settings: Codable, Sendable {
    var profile: Profile?
    var categories: [String] = []
    var topics = ""
    var authors = ""
    var references: [Paper] = []
    var halfLife = 2.0
}

struct Mark: Codable, Identifiable, Sendable {
    var paper: Paper
    var saved = false
    var vote = 0
    var changed = Date()
    var id: String { paper.id }

    var score: Int?
    var reasons: [String] = []
    var relatedTitles: [String] = []

    var recommendation: Recommendation {
        Recommendation(paper: paper, score: score ?? 0, reasons: reasons, relatedTitles: relatedTitles)
    }
}

struct Edition: Codable, Sendable {
    var papers: [Paper]
    var date: Date
    var days: Int?
    var categories: [String] = []
    static func day(_ date: Date) -> Int { Int(floor(date.timeIntervalSince1970 / 86_400)) }
    var day: Int { Self.day(date) }

    static func rangeLabel(days: Int, now: Date) -> String {
        let start = Subjects.interval(days: days, now: now).start
        let style = Date.FormatStyle(date: .abbreviated, time: .omitted, timeZone: .gmt)
        let end = now.formatted(style) + " UTC"
        return days == 1 ? end : "\(start.formatted(style)) – \(end)"
    }

    var label: String {
        if let days { return Self.rangeLabel(days: days, now: date) }
        let style = Date.FormatStyle(date: .long, time: .omitted, timeZone: .gmt)
        return date.formatted(style)
    }
}

struct Library: Codable, Sendable {
    var settings = Settings()
    var daily: Edition?
    var history: Edition?
    var checked: Date?
    var marks: [String: Mark] = [:]

    func shouldCheck(at now: Date, calendar: Calendar = .current) -> Bool {
        guard !settings.categories.isEmpty else { return false }
        guard daily != nil, let checked else { return true }
        let today = calendar.date(bySettingHour: 7, minute: 15, second: 0, of: now)!
        let threshold = now >= today ? today : calendar.date(byAdding: .day, value: -1, to: today)!
        return checked < threshold
    }

    mutating func update(_ paper: Paper, vote: Int?, scored: Recommendation? = nil) {
        var mark = marks[paper.id] ?? Mark(paper: paper)
        if let scored {
            mark.score = scored.score
            mark.reasons = scored.reasons
            mark.relatedTitles = scored.relatedTitles
        }
        if let vote { mark.vote = mark.vote == vote ? 0 : vote }
        else { mark.saved.toggle() }
        mark.changed = Date()
        marks[paper.id] = (mark.saved || mark.vote != 0) ? mark : nil
    }
}

enum Subjects {
    static let all = """
astro-ph astro-ph.CO astro-ph.EP astro-ph.GA astro-ph.HE astro-ph.IM astro-ph.SR
cond-mat cond-mat.dis-nn cond-mat.mes-hall cond-mat.mtrl-sci cond-mat.other
cond-mat.quant-gas cond-mat.soft cond-mat.stat-mech cond-mat.str-el cond-mat.supr-con
cs cs.AI cs.AR cs.CC cs.CE cs.CG cs.CL cs.CR cs.CV cs.CY cs.DB cs.DC cs.DL cs.DM
cs.DS cs.ET cs.FL cs.GL cs.GR cs.GT cs.HC cs.IR cs.IT cs.LG cs.LO cs.MA cs.MM
cs.MS cs.NA cs.NE cs.NI cs.OH cs.OS cs.PF cs.PL cs.RO cs.SC cs.SD cs.SE cs.SI cs.SY
econ econ.EM econ.GN econ.TH eess eess.AS eess.IV eess.SP eess.SY
gr-qc hep-ex hep-lat hep-ph hep-th math-ph
math math.AC math.AG math.AP math.AT math.CA math.CO math.CT math.CV math.DG math.DS
math.FA math.GM math.GN math.GR math.GT math.HO math.IT math.KT math.LO math.MG
math.MP math.NA math.NT math.OA math.OC math.PR math.QA math.RA math.RT math.SG math.SP math.ST
nlin nlin.AO nlin.CD nlin.CG nlin.PS nlin.SI nucl-ex nucl-th
physics physics.acc-ph physics.ao-ph physics.app-ph physics.atm-clus physics.atom-ph
physics.bio-ph physics.chem-ph physics.class-ph physics.comp-ph physics.data-an
physics.ed-ph physics.flu-dyn physics.gen-ph physics.geo-ph physics.hist-ph
physics.ins-det physics.med-ph physics.optics physics.plasm-ph physics.pop-ph
physics.soc-ph physics.space-ph
q-bio q-bio.BM q-bio.CB q-bio.GN q-bio.MN q-bio.NC q-bio.OT q-bio.PE q-bio.QM q-bio.SC q-bio.TO
q-fin q-fin.CP q-fin.EC q-fin.GN q-fin.MF q-fin.PM q-fin.PR q-fin.RM q-fin.ST q-fin.TR
quant-ph stat stat.AP stat.CO stat.ME stat.ML stat.OT stat.TH
""".split(whereSeparator: \.isWhitespace).map(String.init)

    static func interval(days: Int, now: Date) -> DateInterval {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        let today = calendar.startOfDay(for: now)
        return DateInterval(start: calendar.date(byAdding: .day, value: 1 - days, to: today)!,
                            end: calendar.date(byAdding: .day, value: 1, to: today)!)
    }

    private static let aliases = ["cs.NA": "math.NA", "cs.SY": "eess.SY", "math.IT": "cs.IT",
                                  "math.MP": "math-ph", "q-fin.EC": "econ.GN", "stat.TH": "math.ST"]

    // Some views of the arXiv taxonomy use an alias for the indexed subject.
    static func expanded(_ categories: [String]) -> Set<String> {
        var expanded = Set(categories)
        for (alias, canonical) in aliases where categories.contains(alias) || categories.contains(String(alias.prefix { $0 != "." })) {
            expanded.insert(canonical)
        }
        return expanded
    }

    static func matches(_ paper: Paper, in categories: Set<String>) -> Bool {
        paper.categories.contains { code in
            categories.contains(code) || categories.contains(aliases[code] ?? code) ||
                categories.contains(String(code.prefix { $0 != "." }))
        }
    }

    static func query(_ categories: [String], range: DateInterval) -> String {
        let stamp = DateFormatter()
        stamp.locale = Locale(identifier: "en_US_POSIX")
        stamp.timeZone = .gmt
        stamp.dateFormat = "yyyyMMddHHmm"
        let terms = expanded(categories).sorted().map { category in
            "cat:" + category + (all.contains { $0.hasPrefix(category + ".") } ? ".*" : "")
        }.joined(separator: " OR ")
        let start = stamp.string(from: range.start)
        let end = stamp.string(from: range.end.addingTimeInterval(-1))
        return "(\(terms)) AND submittedDate:[\(start) TO \(end)]"
    }
}

struct FolioError: LocalizedError {
    var errorDescription: String?
    init(_ message: String) { errorDescription = message }
}
