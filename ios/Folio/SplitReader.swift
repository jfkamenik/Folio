import SwiftUI

struct SplitReader: View {
    private enum Collection: String, CaseIterable {
        case feed = "Feed", saved = "Saved", feedback = "Feedback"
    }

    @Environment(Reader.self) private var reader
    @State private var section = Collection.feed
    @State private var selection = PaperSelection()
    @State private var subject: String?
    @State private var query = ""
    @State private var preferences = false
    @State private var catchUp = false
    #if os(iOS)
    @Environment(\.horizontalSizeClass) private var sizeClass
    @State private var columns: NavigationSplitViewVisibility = .all
    @ScaledMetric private var calendarHeight: CGFloat = 330
    private var expanded: Bool { sizeClass == .regular }
    #else
    @FocusState private var searching: Bool
    private let expanded = true
    #endif

    private var results: [Recommendation] {
        if section == .feed { return reader.feed(query: query, subject: subject) }
        return reader.collection(query: query, rated: section == .feedback)
            .map { Recommendation(paper: $0.paper) }
    }

    var body: some View {
        let items = results
        let scored = section == .feed && reader.personalized
        layout(items, scored: scored)
            .onChange(of: items.map(\.id), initial: true) { _, ids in
                selection.update(ids, expanded: expanded)
            }
            .onChange(of: expanded) { _, wide in
                selection.update(items.map(\.id), expanded: wide)
            }
            .sheet(isPresented: $preferences) {
                Preferences(settings: reader.library.settings, firstRun: false)
            }
            #if os(macOS)
            .sheet(isPresented: $catchUp) {
                CatchUp(days: reader.library.history?.days ?? 7)
            }
            #endif
            .onChange(of: reader.library.settings.categories) { subject = nil }
            .onChange(of: reader.library.history?.date) { _, date in
                if date != nil { section = .feed }
            }
    }

    private var tune: some View {
        Button("Tune feed", systemImage: "slider.horizontal.3") { preferences = true }
            .keyboardShortcut(",").help("Tune feed").disabled(reader.status != nil)
    }

    @ViewBuilder private var editionActions: some View {
        Button("Refresh", systemImage: "arrow.clockwise") {
            section = .feed
            reader.begin(days: reader.showingHistory ? reader.library.history?.days : nil)
        }.keyboardShortcut("r").help("Refresh edition").disabled(reader.status != nil)
        Button("Catch up", systemImage: "calendar") { catchUp = true }
            .help("Catch up on the past 1–30 days").disabled(reader.status != nil)
            #if os(iOS)
            .popover(isPresented: $catchUp) {
                CatchUp(days: reader.library.history?.days ?? 7)
                    .frame(idealWidth: 420, idealHeight: calendarHeight)
            }
            #endif
    }

    #if os(iOS)
    private func layout(_ items: [Recommendation], scored: Bool) -> some View {
        GeometryReader { window in
            // A fixed sidebar can take up half a portrait iPad mini.
            let width = min(390, max(310, window.size.width * 0.37))
            tablet(items, scored: scored, sidebarWidth: width)
        }
    }

    private func tablet(_ items: [Recommendation], scored: Bool, sidebarWidth: CGFloat) -> some View {
        NavigationSplitView(columnVisibility: $columns) {
            List(selection: $selection.id) {
                header(count: items.count)
                    .buttonStyle(.borderless)
                    .tint(.folioAccent)
                    .listRowInsets(EdgeInsets())
                    .listRowSeparator(.hidden)
                if !expanded && items.isEmpty && reader.status == nil {
                    emptyState
                        .listRowSeparator(.hidden)
                }
                ForEach(items) { item in
                    NavigationLink(value: item.id) {
                        PaperLabel(item: item, showScore: scored, selected: selection.id == item.id)
                    }
                    .modifier(PaperActions(paper: item.paper))
                }
            }
            .listStyle(.plain)
            // The focused row always has white text, including in dark mode.
            .tint(Color(red: 0.30, green: 0.26, blue: 0.69))
            .safeAreaInset(edge: .top, spacing: 0) {
                collections
                    .padding(.horizontal, 16).padding(.vertical, 8)
                    .background(.bar)
            }
            .navigationTitle("Folio")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) { tune }
                ToolbarItemGroup(placement: .topBarTrailing) { editionActions }
            }
            .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always),
                        prompt: "Search papers")
            .scrollDismissesKeyboard(.immediately)
            .refreshable {
                if section == .feed {
                    await reader.fetch(days: reader.showingHistory ? reader.library.history?.days : nil)
                }
            }
            .navigationSplitViewColumnWidth(min: 300, ideal: sidebarWidth, max: 440)
        } detail: {
            detail(items, scored: scored)
        }
        .navigationSplitViewStyle(.balanced)
    }
    #else
    private func layout(_ items: [Recommendation], scored: Bool) -> some View {
        HSplitView {
            sidebar(items, scored: scored)
            detail(items, scored: scored)
                .frame(minWidth: 445)
        }
        .navigationTitle("Folio")
        .toolbar {
            ToolbarItemGroup(placement: .navigation) {
                tune
                editionActions
            }
        }
    }

    private func sidebar(_ items: [Recommendation], scored: Bool) -> some View {
        VStack(spacing: 0) {
            header(count: items.count)
            Divider()
            List(items, selection: $selection.id) { item in
                PaperLabel(item: item, showScore: scored, selected: selection.id == item.id)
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
        }
        .frame(minWidth: 315, idealWidth: 395, maxWidth: 480)
    }
    #endif

    private func detail(_ items: [Recommendation], scored: Bool) -> some View {
        Group {
            if let item = items.first(where: { $0.id == selection.id }) {
                PaperDetail(item: item, showScore: scored)
                    .id(item.id)
            } else if let status = reader.status {
                ProgressView(status)
            } else if items.isEmpty {
                emptyState
            } else {
                ContentUnavailableView("Select a paper", systemImage: "book.pages")
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(.background)
    }

    @ViewBuilder private var emptyState: some View {
        if !query.isEmpty {
            ContentUnavailableView.search(text: query)
        } else {
            ContentUnavailableView("No papers here", systemImage: "book.pages", description: Text(emptyHint))
        }
    }

    private var emptyHint: String {
        switch section {
        case .feed: "Try a longer catch-up or select more subjects."
        case .saved: "Bookmark a paper to keep its abstract here."
        case .feedback: "Rate papers to steer your rankings."
        }
    }

    private var collections: some View {
        Picker("Collection", selection: $section) {
            ForEach(Collection.allCases, id: \.self) { Text($0.rawValue).tag($0) }
        }.pickerStyle(.segmented).labelsHidden()
    }

    private func header(count: Int) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            #if os(macOS)
            collections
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
            #endif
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
                    }.labelsHidden().pickerStyle(.menu)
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
