#if os(macOS)
import SwiftUI

struct MacReader: View {
    private enum Collection: String, CaseIterable {
        case feed = "Feed", saved = "Saved", feedback = "Feedback"
    }

    @Environment(Reader.self) private var reader
    @State private var section = Collection.feed
    @State private var selection: String?
    @State private var subject: String?
    @State private var query = ""
    @State private var preferences = false
    @State private var catchUp = false
    @FocusState private var searching: Bool

    private var results: [Recommendation] {
        if section == .feed { return reader.feed(query: query, subject: subject) }
        return reader.collection(query: query, rated: section == .feedback)
            .map { Recommendation(paper: $0.paper) }
    }

    var body: some View {
        let items = results
        let scored = section == .feed && reader.personalized
        HSplitView {
            sidebar(items, scored: scored)
            detail(items, scored: scored)
        }
        .navigationTitle("Folio")
        .toolbar {
            ToolbarItemGroup(placement: .navigation) {
                Button("Tune feed", systemImage: "slider.horizontal.3") { preferences = true }
                    .keyboardShortcut(",").help("Tune feed").disabled(reader.status != nil)
                Button("Refresh", systemImage: "arrow.clockwise") {
                    section = .feed
                    reader.begin(days: reader.showingHistory ? reader.library.history?.days : nil)
                }.keyboardShortcut("r").help("Refresh edition").disabled(reader.status != nil)
                Button("Catch up", systemImage: "calendar") { catchUp = true }
                    .help("Catch up on the past 1–30 days").disabled(reader.status != nil)
            }
        }
        .sheet(isPresented: $preferences) {
            Preferences(settings: reader.library.settings, firstRun: false)
        }
        .sheet(isPresented: $catchUp) {
            CatchUp(days: reader.library.history?.days ?? 7)
        }
        .onChange(of: reader.library.settings.categories) { subject = nil }
        .onChange(of: reader.library.history?.date) { _, date in
            if date != nil { section = .feed }
        }
    }

    private func sidebar(_ items: [Recommendation], scored: Bool) -> some View {
        VStack(spacing: 0) {
            header(count: items.count)
            Divider()
            List(items, selection: $selection) { item in
                PaperLabel(item: item, showScore: scored)
                    .tag(item.id)
                    .contextMenu {
                        Button(reader.library.marks[item.id]?.saved == true ? "Unsave" : "Save") {
                            reader.mark(item.paper)
                        }
                        Button("Interesting") { reader.mark(item.paper, vote: 1) }
                        Button("Less relevant") { reader.mark(item.paper, vote: -1) }
                    }
            }
            .listStyle(.inset)
            .onChange(of: items.map(\.id), initial: true) { _, ids in
                if !ids.contains(where: { $0 == selection }) { selection = ids.first }
            }
        }
        .frame(minWidth: 315, idealWidth: 395, maxWidth: 480)
    }

    private func detail(_ items: [Recommendation], scored: Bool) -> some View {
        Group {
            if let item = items.first(where: { $0.id == selection }) {
                PaperDetail(item: item, showScore: scored)
                    .id(item.id)
            } else if let status = reader.status {
                ProgressView(status)
            } else if !query.isEmpty {
                ContentUnavailableView.search(text: query)
            } else {
                ContentUnavailableView(items.isEmpty ? "No papers here" : "Select a paper",
                                       systemImage: "book.pages", description: Text(emptyHint))
            }
        }
        .frame(minWidth: 445, maxWidth: .infinity, maxHeight: .infinity)
        .background(.background)
    }

    private var emptyHint: String {
        switch section {
        case .feed: "Try a longer catch-up or select more subjects."
        case .saved: "Bookmark a paper to keep its abstract here."
        case .feedback: "Rate papers to steer your rankings."
        }
    }

    private func header(count: Int) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Picker("Collection", selection: $section) {
                ForEach(Collection.allCases, id: \.self) { Text($0.rawValue).tag($0) }
            }.pickerStyle(.segmented).labelsHidden()
            HStack {
                Button("Find", systemImage: "magnifyingglass") { searching = true }
                    .buttonStyle(.plain).labelStyle(.iconOnly).foregroundStyle(.secondary)
                    .keyboardShortcut("f")
                TextField("Search papers or authors", text: $query)
                    .textFieldStyle(.plain)
                    .focused($searching)
                    .onExitCommand { query = ""; searching = false }
                if !query.isEmpty {
                    Button("Clear", systemImage: "xmark.circle.fill") { query = "" }
                        .labelStyle(.iconOnly).buttonStyle(.plain)
                }
            }
            .padding(7)
            .background(.quaternary.opacity(0.5), in: RoundedRectangle(cornerRadius: 7))
            if section == .feed {
                if reader.library.history != nil {
                    Picker("Edition", selection: Binding(get: { reader.showingHistory }, set: { choice in
                        Task { await reader.display(history: choice) }
                    })) {
                        Text("Daily").tag(false)
                        Text("Catch up").tag(true)
                    }
                    .pickerStyle(.segmented).labelsHidden().disabled(reader.status != nil)
                }
                if let edition = reader.edition {
                    Text(edition.label).font(.system(.title2, design: .serif, weight: .semibold))
                }
                HStack {
                    Text("\(count) papers").foregroundStyle(.secondary)
                    Spacer()
                    Picker("Subject", selection: $subject) {
                        Text("All subjects").tag(String?.none)
                        ForEach(reader.library.settings.categories, id: \.self) { Text($0).tag(Optional($0)) }
                    }.labelsHidden().fixedSize()
                }
            }
            if let status = reader.status {
                HStack {
                    ProgressView().controlSize(.small)
                    Text(status)
                    Spacer()
                    if reader.canCancel { Button("Cancel") { reader.cancel() } }
                }
            } else if reader.needsRerank {
                Button("Apply feedback now", systemImage: "arrow.up.arrow.down") {
                    Task { await reader.display(history: reader.showingHistory) }
                }
            } else if !reader.personalized {
                Button("Add interests to personalize", systemImage: "sparkles") { preferences = true }
            }
        }.padding(16)
    }
}
#endif
