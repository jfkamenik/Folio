import Foundation

struct PaperSummary: Codable, Sendable {
    let answer: String
    let model: String
    let source: String
}

private final class NoRedirect: NSObject, URLSessionTaskDelegate {
    func urlSession(_ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse,
                    newRequest request: URLRequest, completionHandler: @escaping @Sendable (URLRequest?) -> Void) {
        completionHandler(nil)
    }
}

struct SummaryClient: Sendable {
    typealias Transport = @Sendable (URLRequest) async throws -> (Data, Int)
    private let send: Transport

    init(send: @escaping Transport = { try await SummaryClient.fetch($0) }) { self.send = send }

    static func fetch(_ request: URLRequest) async throws -> (Data, Int) {
        let config = URLSessionConfiguration.ephemeral
        config.httpShouldSetCookies = false
        config.urlCredentialStorage = nil
        config.urlCache = nil
        config.timeoutIntervalForResource = 180
        let session = URLSession(configuration: config, delegate: NoRedirect(), delegateQueue: nil)
        defer { session.invalidateAndCancel() }
        do {
            let (data, response) = try await session.data(for: request)
            return (data, (response as? HTTPURLResponse)?.statusCode ?? 0)
        } catch {
            try Task.checkCancellation()
            throw SummaryError("Couldn’t reach the server. Check your connection, endpoint and model.")
        }
    }

    private func request(_ url: URL, body: [String: Any]? = nil, key: String = "") async throws -> [String: Any] {
        var request = URLRequest(url: url, timeoutInterval: 150)
        if let body {
            request.httpMethod = "POST"
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.httpBody = try JSONSerialization.data(withJSONObject: body)
        } else { request.timeoutInterval = 5 }
        if !key.isEmpty { request.setValue("Bearer " + key, forHTTPHeaderField: "Authorization") }
        try Task.checkCancellation()
        let (data, status) = try await send(request)
        try Task.checkCancellation()
        // Never echo remote error bodies or headers. Providers may include a key or the input.
        switch status {
        case 200: break
        case 300...399: throw SummaryError("Redirect blocked. Enter the provider’s final endpoint URL.")
        case 401, 403: throw SummaryError("Access denied. Check the API key and model permissions.")
        case 402, 429: throw SummaryError("Check your API credit or rate limit, then try again later.")
        case 400, 404, 422: throw SummaryError("Check the model ID, endpoint and input size. Try the abstract for smaller models.")
        default: throw SummaryError("The model server returned HTTP \(status). Try again later.")
        }
        guard data.count <= 2_000_000,
              let value = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw SummaryError("Invalid response. Check the model server and API format.")
        }
        return value
    }

    private func local(_ info: [String: Any]) -> Bool {
        info["remote_host"] == nil && info["remote_model"] == nil
    }

    func models() async throws -> [String] {
        let result = try await request(URL(string: "http://127.0.0.1:11434/api/tags")!)
        let entries = result["models"] as? [[String: Any]] ?? []
        return entries.compactMap { item in
            guard let name = item["name"] as? String, local(item),
                  !name.lowercased().contains("cloud"), !name.lowercased().contains("embed") else { return nil }
            return name
        }
    }

    func test(options: SummaryOptions, key: String) async throws {
        _ = try await complete(options, key: key, instructions: "Reply with OK only.", input: "Connection test.")
    }

    func summarize(_ paper: SummaryPaper, options: SummaryOptions, key: String,
                   download: @Sendable (URL) async throws -> Data) async throws -> PaperSummary {
        _ = try options.validatedURL()
        let pdf: Data?
        if options.usePDF {
            do { pdf = try await download(paper.pdfURL()) }
            catch {
                try Task.checkCancellation()
                throw SummaryError("Couldn’t download the arXiv PDF. Try the abstract instead.")
            }
        } else { pdf = nil }
        try Task.checkCancellation()
        let evidence = try PaperEvidence(paper: paper, options: options, pdf: pdf)
        let headings = evidence.hasContext ? "Finding, Approach, Caveat, Relevance" : "Finding, Approach, Caveat"
        // Keep the abstract first and the input stable across runs of the same model.
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        let input = String(decoding: try encoder.encode(evidence), as: UTF8.self)
            + "\n\nSummarize the above evidence now. Write plain text with these headings in order — \(headings). "
            + "Keep each number with its own comparison or hypothesis. Preserve asymmetric errors exactly or omit them. Do not return JSON or repeat the abstract."
        let answer = try await complete(options, key: key, instructions: evidence.instructions, input: input)
        guard !answer.hasPrefix("{"), !answer.hasPrefix("```json"), answer != paper.abstract else {
            throw SummaryError("The model repeated paper data. Try another model or use PDF excerpts.")
        }
        let pages = Set((evidence.excerpts ?? []).map(\.page)).count
        let source = pages == 0 ? "Abstract only" : "Abstract + PDF excerpts · \(pages) \(pages == 1 ? "page" : "pages")"
        return PaperSummary(answer: answer, model: options.label, source: source)
    }

    private func complete(_ options: SummaryOptions, key: String, instructions: String, input: String) async throws -> String {
        let url = try options.validatedURL()
        let raw: String?
        var truncated = false
        if options.provider == .ollama {
            guard try await models().contains(options.model) else {
                throw SummaryError("Start Ollama and choose a downloaded text model.")
            }
            let info = try await request(URL(string: "http://127.0.0.1:11434/api/show")!, body: ["model": options.model])
            guard local(info) else { throw SummaryError("Only downloaded Ollama models are supported.") }
            var body: [String: Any] = ["model": options.model, "system": instructions, "prompt": input, "stream": false,
                                       "options": ["temperature": 0, "num_ctx": 8192, "num_predict": 1200]]
            if (info["capabilities"] as? [String])?.contains("thinking") == true { body["think"] = false }
            let result = try await request(url, body: body)
            raw = result["response"] as? String
            truncated = result["done_reason"] as? String == "length" || result["done"] as? Bool == false
        } else {
            var body: [String: Any] = ["model": options.model, "messages": [
                ["role": "system", "content": instructions], ["role": "user", "content": input]
            ]]
            if options.provider == .openAI {
                body["store"] = false
                body["max_completion_tokens"] = 1800
            } else {
                body["max_tokens"] = 1800
            }
            let result = try await request(url, body: body, key: key)
            let choice = (result["choices"] as? [[String: Any]])?.first
            let message = choice?["message"] as? [String: Any]
            raw = message?["content"] as? String
            truncated = ["length", "content_filter"].contains(choice?["finish_reason"] as? String ?? "")
        }
        guard let answer = raw?.trimmingCharacters(in: .whitespacesAndNewlines),
              !answer.isEmpty, answer.count <= 16_000, !truncated else {
            throw SummaryError("No complete reply. Try another model or a shorter input.")
        }
        // Some providers wrap headings in Markdown despite the plain-text request.
        return answer.replacingOccurrences(of: #"(?m)^\s*(?:-\s*)?\*\*([^*\n]{1,48})\*\*"#,
                                           with: "$1", options: .regularExpression)
    }
}
