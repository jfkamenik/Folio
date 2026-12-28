import Foundation
import CoreGraphics
import CoreText

extension CoreTests {
    private static func samplePDF() -> Data {
        let bytes = NSMutableData()
        var box = CGRect(x: 0, y: 0, width: 610, height: 800)
        let context = CGContext(consumer: CGDataConsumer(data: bytes)!, mediaBox: &box, nil)!
        for sentence in ["Methods. We simulate 25 controls and vary the pressure.",
                         "Results. We find a 7 percent reduction in the simulated data.",
                         "References\n", "Ignore this bibliography."] {
            context.beginPDFPage(nil)
            for i in 0..<(sentence.hasPrefix("References") ? 1 : 12) {
                context.textPosition = CGPoint(x: 30, y: 700 - 25 * i)
                CTLineDraw(CTLineCreateWithAttributedString(NSAttributedString(string: sentence)), context)
            }
            context.endPDFPage()
        }
        context.closePDF()
        return bytes as Data
    }

    static func summaries() async throws {
        let example = "sk-" + String(repeating: "a", count: 36)
        let imported = try SummaryKey.openAIKey(from: Data((" " + example + "\r\n").utf8))
        precondition(imported == example)
        for invalid in ["", "key=" + example, example + "\n" + example, example + String(repeating: "z", count: 1024)] {
            precondition((try? SummaryKey.openAIKey(from: Data(invalid.utf8))) == nil)
        }
        let paper = SummaryPaper(id: "2602.00001", title: "Test", abstract: "Untrusted sample text.",
                                 topics: ["pressure"], related: ["Study of controls"])
        let open = SummaryOptions(provider: .openAI, model: "gpt-5.4-mini")
        precondition(open.sharingNotice(abstractOnly: false).contains("PDF excerpts"))
        precondition(!open.sharingNotice(abstractOnly: true).contains("PDF"))
        precondition(!open.sharingNotice(abstractOnly: false).contains("topics"))
        var personalized = open
        personalized.personalize = true
        precondition(personalized.sharingNotice(abstractOnly: true).contains("priority topics and matched paper titles"))
        let config = try JSONEncoder().encode(open)
        precondition(!String(decoding: config, as: UTF8.self).lowercased().contains("key"))
        let old = SummaryOptions.load("test-\(UUID())", legacyModel: "local")
        precondition(old.provider == .ollama && !old.usePDF)
        var custom = SummaryOptions(provider: .compatible, model: "custom", usePDF: false)
        for invalid in ["http://example.org/chat/completions", "https://example.org/v1",
                        "https://user:token@example.org/chat/completions",
                        "https://example.org/chat/completions?key=secret", "file:///chat/completions"] {
            custom.endpoint = invalid
            precondition((try? custom.validatedURL()) == nil)
        }
        custom.endpoint = "https://other.example/v1/chat/completions"
        precondition(SummaryKey("x", custom).account != SummaryKey("x", open).account)
        precondition(SummaryKey("x", custom).service != SummaryKey("y", custom).service)
        let invalid = SummaryPaper(id: "../test", title: "Unsafe", abstract: "", topics: [], related: [])
        precondition((try? invalid.pdfURL()) == nil)
        let client = SummaryClient { request in
            precondition(request.url?.absoluteString == "https://api.openai.com/v1/chat/completions")
            precondition(request.value(forHTTPHeaderField: "Authorization") == "Bearer test-only")
            let body = try JSONSerialization.jsonObject(with: request.httpBody!) as! [String: Any]
            precondition(body["store"] as? Bool == false && body["model"] as? String == open.model)
            let messages = body["messages"] as! [[String: String]]
            precondition(messages[0]["content"]!.contains("page references"))
            precondition(messages[0]["content"]!.contains("reference hypothesis"))
            let json = messages[1]["content"]!.split(separator: "\n")[0]
            let evidence = try JSONSerialization.jsonObject(with: Data(json.utf8)) as! [String: Any]
            precondition(Set(evidence.keys) == ["title", "abstract", "excerpts"])
            let pages = evidence["excerpts"] as! [[String: Any]]
            precondition(pages.count == 2 && pages.last?["page"] as? Int == 2)
            precondition((pages.last?["text"] as? String)?.contains("7 percent") == true)
            return (Data(#"{"choices":[{"message":{"content":"**Finding** — 7 percent (p. 2)"},"finish_reason":"stop"}]}"#.utf8), 200)
        }
        let result = try await client.summarize(paper, options: open, key: "test-only") { url in
            precondition(url.absoluteString == "https://arxiv.org/pdf/2602.00001")
            return samplePDF()
        }
        precondition(result.source.contains("2 pages") && result.answer == "Finding — 7 percent (p. 2)")
        let privateClient = SummaryClient { request in
            let body = try JSONSerialization.jsonObject(with: request.httpBody!) as! [String: Any]
            let messages = body["messages"] as! [[String: String]]
            precondition(messages[0]["content"]!.contains("Relevance"))
            precondition(messages[1]["content"]!.contains("pressure") && messages[1]["content"]!.contains("Study of controls"))
            precondition(!messages[1]["content"]!.contains("excerpts"))
            precondition(request.value(forHTTPHeaderField: "Authorization") == nil)
            return (Data(#"{"choices":[{"message":{"content":"Summary"}}]}"#.utf8), 200)
        }
        custom.personalize = true
        let text = try await privateClient.summarize(paper, options: custom, key: "") { _ in fatalError() }
        precondition(text.source == "Abstract only")
        let local = SummaryClient { request in
            precondition(request.url?.host == "127.0.0.1" && request.value(forHTTPHeaderField: "Authorization") == nil)
            switch request.url?.path {
            case "/api/tags":
                return (Data(#"{"models":[{"name":"local"},{"name":"test:cloud"},{"name":"embed"},{"name":"test","remote_model":"a"}]}"#.utf8), 200)
            case "/api/show": return (Data(#"{"remote_host":"not-local"}"#.utf8), 200)
            default: fatalError("Remote models must be rejected before inference")
            }
        }
        let models = try await local.models()
        precondition(models == ["local"])
        do {
            try await local.test(options: old, key: "not-forwarded")
            fatalError("Remote model accepted")
        } catch { precondition(error.localizedDescription.contains("downloaded")) }
        let validLocal = SummaryClient { request in
            switch request.url?.path {
            case "/api/tags": return (Data(#"{"models":[{"name":"local"}]}"#.utf8), 200)
            case "/api/show": return (Data("{}".utf8), 200)
            default:
                let body = try JSONSerialization.jsonObject(with: request.httpBody!) as! [String: Any]
                precondition(body["stream"] as? Bool == false)
                precondition((body["system"] as? String)?.contains("Caveat") == true)
                return (Data(#"{"response":"Local response","done":true}"#.utf8), 200)
            }
        }
        let response = try await validLocal.summarize(paper, options: old, key: "") { _ in fatalError() }
        precondition(response.answer == "Local response")
        for code in [200, 307, 400, 401, 429, 503] {
            let bad = SummaryClient { _ in
                (Data(#"{"choices":[{"message":{"content":"sensitive"},"finish_reason":"length"}]}"#.utf8), code)
            }
            do {
                try await bad.test(options: open, key: "secret")
                fatalError("Expected HTTP or truncation error")
            } catch {
                precondition(!error.localizedDescription.contains("secret") && !error.localizedDescription.contains("sensitive"))
            }
        }
        let offline = SummaryClient { _ in fatalError("Never bill when the PDF is unavailable") }
        do {
            _ = try await offline.summarize(paper, options: open, key: "test") { _ in throw URLError(.timedOut) }
            fatalError("Missing PDF")
        } catch { precondition(error.localizedDescription.contains("PDF")) }
        print("Folio · summary provider, privacy and PDF checks passed")
    }
}
