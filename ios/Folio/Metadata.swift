import Foundation

extension String {
    func capture(_ pattern: String) -> String? {
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.dotMatchesLineSeparators, .caseInsensitive]),
              let match = regex.firstMatch(in: self, range: NSRange(startIndex..., in: self)),
              let range = Range(match.range(at: 1), in: self) else { return nil }
        return String(self[range])
    }

    var cleaned: String { split(whereSeparator: \.isWhitespace).joined(separator: " ") }

    // Display unambiguous single-letter variables without the TeX delimiters.
    // Keep compound equations verbatim so no mathematical meaning is lost.
    private static let inlineVariable = try! NSRegularExpression(
        pattern: #"(?<![\\$])\$([A-Za-zΑ-Ωα-ω])\$(?!\$)"#)

    var paperText: AttributedString {
        guard contains("$") else { return AttributedString(self) }
        var result = AttributedString()
        var start = startIndex
        for match in Self.inlineVariable.matches(in: self, range: NSRange(startIndex..., in: self)) {
            guard let whole = Range(match.range, in: self),
                  let letter = Range(match.range(at: 1), in: self) else { continue }
            result += AttributedString(self[start..<whole.lowerBound])
            var variable = AttributedString(self[letter])
            variable.inlinePresentationIntent = .emphasized
            result += variable
            start = whole.upperBound
        }
        result += AttributedString(self[start...])
        return result
    }

    var paperID: String? {
        cleaned.capture(#"^(?:(?:https?://)?(?:www\.)?arxiv\.org/(?:abs|pdf|html)/|arxiv:\s*)?(\d{2}(?:0[1-9]|1[0-2])\.\d{4,5}|[a-z-]+/\d{7})(?:v[1-9]\d*)?(?:\.pdf)?/?(?:[?#].*)?$"#)?.lowercased()
    }

    var plainText: String {
        var result = replacingOccurrences(of: "<[^>]*>", with: "", options: .regularExpression)
        for (escaped, char) in [("&quot;", "\""), ("&#39;", "'"), ("&apos;", "'"), ("&nbsp;", " "),
                                ("&lt;", "<"), ("&gt;", ">"), ("&amp;", "&")] {
            result = result.replacingOccurrences(of: escaped, with: char)
        }
        return result.cleaned
    }
}

enum Source: Equatable {
    case author(String), scholar(String), name(String)

    init(_ raw: String) throws {
        let value = raw.cleaned
        if let id = value.capture(#"^(?:https?://)?(?:www\.)?arxiv\.org/a/([\w-]{1,100})(?:\.html|\.atom)?/?$"#) {
            self = .author(id)
        } else if let id = value.capture(#"^(?:https?://)?scholar\.google\.(?:com|[a-z]{2}|(?:co|com)\.[a-z]{2})/citations\?(?:.*&)?user=([A-Za-z0-9_-]{3,48})(?:&.*)?$"#) {
            self = .scholar(id)
        } else if value.count >= 2 && value.count <= 100 && value.allSatisfy({
            $0.isLetter || $0.isWhitespace || "-.'’".contains($0)
        }) {
            self = .name(value)
        } else {
            throw FolioError("Enter a full name, a public Scholar profile or an arXiv author link.")
        }
    }

    static func parseScholar(_ html: String, source: String) throws -> Profile {
        let name = html.capture(#"id=["']gsc_prf_in["'][^>]*>(.*?)</div>"#)?.plainText
        var works: [Paper] = []
        for row in html.components(separatedBy: "</tr>") {
            guard let title = row.capture(#"<a[^>]*class=["']gsc_a_at["'][^>]*>(.*?)</a>"#)?.plainText,
                  !title.isEmpty,
                  let year = row.capture(#"class=["']gsc_a_y[^"']*["'][^>]*>\s*(?:<span[^>]*>)?(\d{4})"#),
                  let date = try? Date("\(year)-01-01T00:00:00Z", strategy: .iso8601) else { continue }
            works.append(Paper(id: "scholar-\(works.count)", title: title, date: date))
            if works.count == 100 { break }
        }
        guard let name, !name.isEmpty, !works.isEmpty else {
            throw FolioError("Couldn’t read this public Scholar profile. Try your arXiv author link or full name.")
        }
        return Profile(source: source, name: name, works: works)
    }
}

/// XMLParser reports text in arbitrary chunks, including inside CDATA.
final class Metadata: NSObject, XMLParserDelegate {
    private(set) var papers = [Paper]()
    private(set) var count = 0
    private(set) var total: Int?
    private(set) var start: Int?
    private(set) var announcement: Date?
    private(set) var feedName = ""
    private var current: Paper?
    private var kind = ""
    private var text = ""
    private var invalid = false

    static func read(_ data: Data) throws -> Metadata {
        let result = Metadata()
        let parser = XMLParser(data: data)
        parser.delegate = result
        parser.shouldResolveExternalEntities = false
        guard parser.parse(), !result.invalid else {
            throw FolioError("arXiv returned incomplete metadata. Try again later.")
        }
        return result
    }

    func parser(_ parser: XMLParser, foundCharacters string: String) { text += string }
    func parser(_ parser: XMLParser, foundCDATA data: Data) { text += String(decoding: data, as: UTF8.self) }
    func parser(_ parser: XMLParser, didStartElement elementName: String, namespaceURI: String?,
                qualifiedName qName: String?, attributes: [String: String] = [:]) {
        text = ""
        if elementName == "entry" || elementName == "item" {
            current = Paper(id: "", title: "")
            kind = ""
            count += 1
        } else if elementName == "category", let subject = attributes["term"] {
            current?.categories.append(subject)
        }
    }

    func parser(_ parser: XMLParser, didEndElement elementName: String, namespaceURI: String?, qualifiedName qName: String?) {
        let value = text.cleaned
        defer { text = "" }
        guard current != nil else {
            switch elementName.split(separator: ":").last {
            case "totalResults": total = Int(value)
            case "startIndex": start = Int(value)
            case "title": feedName = value
            case "pubDate":
                let formatter = DateFormatter()
                formatter.locale = Locale(identifier: "en_US_POSIX")
                formatter.dateFormat = "EEE, d MMM yyyy HH:mm:ss Z"
                announcement = formatter.date(from: value)
            default: break
            }
            return
        }
        switch elementName {
        case "id", "link":
            if let id = value.paperID { current?.id = id }
        case "title": current?.title = value
        case "summary": current?.abstract = value
        case "name": current?.authors.append(value)
        case "published": current?.date = try? Date(value, strategy: .iso8601)
        case "category": if !value.isEmpty { current?.categories.append(value) }
        case "dc:creator", "creator":
            let names = value.replacingOccurrences(of: #"\s*\([^()]*(?:\([^()]*\)[^()]*)*\)"#,
                                                    with: "", options: .regularExpression)
            current?.authors.append(contentsOf: names.split(separator: ",").map { String($0).cleaned })
        case "arxiv:announce_type", "announce_type": kind = value
        case "description":
            if kind.isEmpty { kind = value.capture(#"Announce Type:\s*(\S+)"#) ?? "" }
            current?.abstract = value.capture(#"^arxiv:\S+\s+Announce Type:\s*\S+\s+Abstract:\s*(.*)$"#) ?? value
        case "entry", "item":
            defer { current = nil }
            if kind.hasPrefix("replace") { return }
            if elementName == "item" && !["cross", "new"].contains(kind) { invalid = true; return }
            guard let p = current, !p.id.isEmpty, !p.title.isEmpty, !p.abstract.isEmpty else {
                invalid = true
                return
            }
            papers.append(p)
        default: break
        }
    }
}
