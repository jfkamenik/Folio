import AppKit
import SwiftUI

/// The web view gets presentation data only. Configuration, credentials and
/// provider requests stay native, independent of the serial feed worker.
@MainActor
final class SummaryBridge {
    private var running: Task<Void, Never>?
    private var sheet: NSWindow?
    private static let papers = PDFReader()

    func handle(_ request: [String: Any], window: NSWindow, reply: @escaping (Any?, String?) -> Void) -> Bool {
        guard let op = request["op"] as? String,
              ["summaryStatus", "summarySettings", "generate", "cancelSummary"].contains(op) else { return false }
        guard let researcher = request["scope"] as? String, researcher.count == 64,
              researcher.allSatisfy(\.isHexDigit) else { reply(nil, "Choose a profile first."); return true }
        let scope = "summary.\(researcher)"
        var options = SummaryOptions.load(scope, legacyModel: request["legacy"] as? String ?? "")
        #if QA
        if let port = UInt16(ProcessInfo.processInfo.environment["FOLIO_TEST_PORT"] ?? "") {
            options = SummaryOptions(provider: .compatible, model: "local-test",
                endpoint: "http://127.0.0.1:\(port)/v1/chat/completions", usePDF: false)
        }
        #endif
        func respond(_ result: Any) {
            do {
                let data = try JSONSerialization.data(withJSONObject: ["result": result])
                reply(String(decoding: data, as: UTF8.self), nil)
            } catch { reply(nil, "Couldn’t read the summary.") }
        }
        func status(_ value: SummaryOptions, saved: Bool = false) {
            respond(["enabled": value.provider != .off, "label": value.label, "pdf": value.usePDF,
                     "personalize": value.personalize, "saved": saved])
        }
        switch op {
        case "summaryStatus":
            status(options)
        case "cancelSummary":
            running?.cancel()
            respond(true)
        case "summarySettings":
            guard sheet == nil, running == nil else {
                reply(nil, "Finish or cancel the current summary first.")
                return true
            }
            let view = SummarySettings(scope: scope, options: options) { [weak self] value in
                guard let self, let sheet = self.sheet else { return }
                window.endSheet(sheet)
                self.sheet = nil
                status(value ?? options, saved: value != nil)
            }
            let panel = NSWindow(contentViewController: NSHostingController(rootView: view))
            panel.styleMask = [.titled]
            panel.titleVisibility = .hidden
            panel.titlebarAppearsTransparent = true
            sheet = panel
            window.beginSheet(panel)
        default:
            guard running == nil else { reply(nil, "Another summary is in progress."); return true }
            guard let object = request["paper"] as? [String: Any],
                  let bytes = try? JSONSerialization.data(withJSONObject: object),
                  let paper = try? JSONDecoder().decode(SummaryPaper.self, from: bytes) else {
                reply(nil, "Reload the paper and try again.")
                return true
            }
            var input = options
            if request["abstractOnly"] as? Bool == true { input.usePDF = false }
            running = Task {
                defer { running = nil }
                do {
                    let token = try input.key(scope)
                    let summary = try await SummaryClient().summarize(paper, options: input, key: token) { url in
                        try await Self.papers.download(url)
                    }
                    try Task.checkCancellation()
                    respond(["answer": summary.answer, "source": summary.source, "model": summary.model])
                } catch {
                    if Task.isCancelled { respond(["cancelled": true]) }
                    else { reply(nil, error.localizedDescription) }
                }
            }
        }
        return true
    }
}

// One explicit PDF request at a time, independent of feed API calls.
private actor PDFReader {
    private var next = ContinuousClock.now
    func download(_ url: URL) async throws -> Data {
        try await Task.sleep(until: next, clock: .continuous)
        try Task.checkCancellation()
        next = .now + .milliseconds(3100)
        var request = URLRequest(url: url, timeoutInterval: 45)
        request.setValue("Folio/1.2 (Mac arXiv reader)", forHTTPHeaderField: "User-Agent")
        let (data, status) = try await SummaryClient.fetch(request)
        guard status == 200 else { throw SummaryError("PDF unavailable.") }
        return data
    }
}
