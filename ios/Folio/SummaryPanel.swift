import SwiftUI

struct SummarySetup: View {
    @Environment(Reader.self) private var reader
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        SummarySettings(scope: Reader.summaryScope, options: reader.summaryOptions) { options in
            if let options { reader.summaryOptions = options }
            dismiss()
        }
    }
}

struct SummaryPanel: View {
    let item: Recommendation
    @Environment(Reader.self) private var reader
    @State private var setup = false
    @State private var showSummary = false
    @State private var job: Task<Void, Never>?
    @State private var failure = ""

    var body: some View {
        let options = reader.summaryOptions
        let paper = item.paper
        let summary = reader.summaries[item.id]
        VStack(alignment: .leading, spacing: 12) {
            if summary != nil {
                Picker("Paper text", selection: $showSummary) {
                    Text("Abstract").tag(false)
                    Text("AI summary").tag(true)
                }.pickerStyle(.segmented)
            }
            if showSummary, let summary {
                Text(summary.source + " · " + summary.model).font(.caption.bold()).foregroundStyle(Color.folioAccent)
                Text(summary.answer.paperText).lineSpacing(5).textSelection(.enabled)
                Text("Check claims against the paper.").font(.caption).foregroundStyle(.secondary)
            } else {
                Text("Abstract").font(.headline)
                Text(paper.abstract.paperText).lineSpacing(5).textSelection(.enabled)
            }
            if job != nil {
                HStack {
                    ProgressView()
                    Text("Summarizing…")
                    Spacer()
                    Button("Cancel") { job?.cancel() }
                }
            } else {
                if !failure.isEmpty {
                    Text(failure).foregroundStyle(.red).font(.callout)
                    if options.usePDF { Button("Try abstract only") { generate(abstractOnly: true) } }
                }
                HStack {
                    if summary == nil {
                        Button {
                            if options.provider == .off { setup = true }
                            else { generate() }
                        } label: {
                            Label(options.provider == .off ? "Set up AI summaries" : "AI summary", systemImage: "sparkles")
                        }.buttonStyle(.bordered)
                        if options.provider != .off {
                            Spacer()
                            Button("AI settings", systemImage: "gearshape") { setup = true }
                                .labelStyle(.iconOnly).frame(minWidth: 44, minHeight: 44)
                        }
                    } else {
                        Button("Clear summary") { reader.summaries[item.id] = nil; showSummary = false }
                        Spacer()
                        Button("AI settings") { setup = true }
                    }
                }
                if options.provider != .off && summary == nil {
                    Text((options.usePDF ? "PDF excerpts + abstract" : "Abstract only") + " · " + options.label)
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
        }
        .sheet(isPresented: $setup) { SummarySetup() }
        .onChange(of: reader.summaryOptions) { _, _ in failure = ""; showSummary = false }
        .onDisappear { job?.cancel() }
    }

    private func generate(abstractOnly: Bool = false) {
        guard job == nil else { return }
        let current = reader.summaryOptions
        let paper = item.paper
        let topics = reader.library.settings.topics.split(separator: ",").map { String($0).cleaned }
        let context = SummaryPaper(id: paper.id, title: paper.title, abstract: paper.abstract,
                                   topics: topics, related: item.relatedTitles)
        failure = ""
        job = Task {
            defer { job = nil }
            do {
                var options = current
                if abstractOnly { options.usePDF = false }
                let token = try options.key(Reader.summaryScope)
                let service = reader.service
                let result = try await SummaryClient().summarize(context, options: options, key: token) { url in
                    try await service.pdf(url)
                }
                guard !Task.isCancelled, reader.summaryOptions == current else { return }
                reader.summaries[item.id] = result
                showSummary = true
            } catch {
                if !Task.isCancelled { failure = error.localizedDescription }
            }
        }
    }
}
