import SwiftUI

/// The same collections, filtering and paper actions in one or two columns.
/// A compact split view supplies the standard list-to-paper navigation on iPhone.
struct SplitReader: View {
    @Environment(Reader.self) private var reader
    @State private var selection = PaperSelection()
    @State private var filter = PaperFilter()
    @State private var mode = PaperDisplay.abstracts
    @State private var sheet: ReaderSheet?
    @State private var explain = false
    @State private var fullAbstract = false
    @Environment(\.dynamicTypeSize) private var typeSize
    #if os(iOS)
    @Environment(\.horizontalSizeClass) private var sizeClass
    @State private var columns: NavigationSplitViewVisibility = .all
    @State private var searching = false
    private var expanded: Bool { UIDevice.current.userInterfaceIdiom == .pad && sizeClass == .regular }
    #else
    @FocusState private var searching: Bool
    private let expanded = true
    #endif

    var body: some View {
        let items = filter.results(page: reader.page, ranked: reader.ranked, marks: reader.library.marks)
        let ids = items.map(\.id)
        ScrollViewReader { proxy in
            layout(items)
                .onChange(of: ids, initial: true) { _, ids in selection.update(ids, expanded: expanded) }
                .onChange(of: expanded) { _, wide in selection.update(ids, expanded: wide) }
                .onChange(of: selection.id) { _, id in
                    explain = false
                    fullAbstract = false
                    if let id { proxy.scrollTo(id) }
                }
                .onKeyPress(phases: [.down, .repeat]) { key in
                    shortcut(key, items: items)
                }
        }
        .onChange(of: reader.page) { _, _ in filter = PaperFilter() }
        .onChange(of: reader.library.settings.categories) { _, _ in filter = PaperFilter() }
        .onChange(of: mode) { _, _ in fullAbstract = false }
        .sheet(item: $sheet) { ReaderSheetContent(sheet: $0) }
    }

    private func choose(_ page: CollectionPage) {
        if page == .catchUp { sheet = .catchUp; return }
        filter = PaperFilter()
        Task { await reader.display(page) }
    }

    private var destinations: some View {
        Destinations(choose: choose)
    }

    private func header(_ count: Int) -> some View {
        VStack(spacing: 12) {
            if typeSize.isAccessibilitySize { destinations }
            ReaderHeader(filter: $filter, mode: $mode, sheet: $sheet, count: count)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var tune: some View {
        Button("Tune ranking", systemImage: "slider.horizontal.3") { sheet = .ranking }
            .keyboardShortcut(",").help("Tune ranking").disabled(reader.status != nil)
    }

    @ViewBuilder private var tools: some View {
        Button("Refresh", systemImage: "arrow.clockwise") {
            reader.begin(days: reader.refreshDays)
        }
        .keyboardShortcut("r").help("Refresh arXiv").disabled(reader.status != nil)
        Menu {
            Button("Tune ranking", systemImage: "slider.horizontal.3") { sheet = .ranking }
            Button("AI summaries", systemImage: "sparkles") { sheet = .summaries }
            Button("Edit subjects", systemImage: "plus.circle") { sheet = .subjects }
            Divider()
            Button(reader.library.settings.profile?.name ?? "Research profile",
                   systemImage: "person.crop.circle") { sheet = .profile }
            Button("Add researcher", systemImage: "person.badge.plus") { sheet = .add }
            #if os(iOS)
            Divider()
            Button("Find papers", systemImage: "magnifyingglass") { searching = true }.keyboardShortcut("f")
            #endif
        } label: { Label("Folio menu", systemImage: "ellipsis.circle") }
        .help("AI summaries, subjects and research profile")
        .disabled(reader.status != nil)
    }

    private func scored(_ item: Recommendation) -> Bool {
        reader.page.isFeed ? reader.personalized : reader.library.marks[item.id]?.score != nil
    }

    private func row(_ item: Recommendation) -> some View {
        PaperLabel(item: item, showScore: scored(item), selected: expanded && selection.id == item.id, mode: mode)
    }

    #if os(iOS)
    private func layout(_ items: [Recommendation]) -> some View {
        GeometryReader { window in
            let width = min(410, max(320, window.size.width * 0.37))
            NavigationSplitView(columnVisibility: $columns) {
                List(selection: $selection.id) {
                    header(items.count)
                        .tint(.folioAccent)
                        .listRowSeparator(.hidden)
                    if !expanded && items.isEmpty && reader.status == nil {
                        emptyState.listRowSeparator(.hidden)
                    }
                    ForEach(items) { item in
                        NavigationLink(value: item.id) { row(item) }
                            .modifier(PaperActions(item: item))
                    }
                }
                .listStyle(.plain)
                .tint(Color(red: 0.30, green: 0.26, blue: 0.69))
                .safeAreaInset(edge: .top, spacing: 0) {
                    if !typeSize.isAccessibilitySize {
                        destinations.padding(.horizontal, 12).padding(.vertical, 6).background(.bar)
                    }
                }
                .navigationTitle("Folio")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .topBarLeading) { tune }
                    ToolbarItemGroup(placement: .topBarTrailing) { tools }
                }
                .searchable(text: $filter.query, isPresented: $searching,
                            placement: .navigationBarDrawer(displayMode: .always), prompt: "Search papers or authors")
                .scrollDismissesKeyboard(.immediately)
                .refreshable { await reader.refresh() }
                .navigationSplitViewColumnWidth(min: 300, ideal: width, max: 450)
            } detail: {
                detail(items)
            }
            .navigationSplitViewStyle(.balanced)
        }
    }
    #else
    private func layout(_ items: [Recommendation]) -> some View {
        HSplitView {
            VStack(spacing: 0) {
                VStack(spacing: 12) {
                    destinations
                    searchField
                    header(items.count)
                }.padding(14)
                Divider()
                List(items, selection: $selection.id) { item in
                    row(item).tag(item.id)
                        .contextMenu { PaperMenu(item: item) }
                }
                .listStyle(.inset)
            }
            .frame(minWidth: 330, idealWidth: 400, maxWidth: 500)
            detail(items).frame(minWidth: 445)
        }
        .navigationTitle("Folio")
        .toolbar {
            ToolbarItemGroup(placement: .navigation) {
                tune
                tools
            }
        }
    }

    private var searchField: some View {
        HStack {
            Button("Find", systemImage: "magnifyingglass") { searching = true }
                .buttonStyle(.plain).labelStyle(.iconOnly).foregroundStyle(.secondary)
                .keyboardShortcut("f")
            TextField("Search papers or authors", text: $filter.query)
                .textFieldStyle(.plain)
                .focused($searching)
                .onExitCommand { filter.query = ""; searching = false }
            if !filter.query.isEmpty {
                Button("Clear", systemImage: "xmark.circle.fill") { filter.query = "" }
                    .labelStyle(.iconOnly).buttonStyle(.plain)
            }
        }
        .padding(7)
        .background(.quaternary.opacity(0.5), in: RoundedRectangle(cornerRadius: 7))
    }
    #endif

    private func detail(_ items: [Recommendation]) -> some View {
        Group {
            if let item = items.first(where: { $0.id == selection.id }) {
                PaperDetail(item: item, showScore: scored(item), mode: mode,
                            explain: $explain, fullAbstract: $fullAbstract)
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
        if filter != PaperFilter() {
            ContentUnavailableView {
                Label("No matches", systemImage: "magnifyingglass")
            } actions: {
                Button("Clear filters") { filter = PaperFilter() }
            }
        } else {
            switch reader.page {
            case .daily:
                ContentUnavailableView("No papers to show", systemImage: "doc.text.magnifyingglass",
                                       description: Text("Try Catch up or select more subjects."))
            case .catchUp:
                ContentUnavailableView {
                    Label("No public submissions in this range", systemImage: "calendar")
                } actions: {
                    Button("Change range") { sheet = .catchUp }
                }
            case .saved:
                ContentUnavailableView("No saved papers", systemImage: "bookmark",
                                       description: Text("Bookmark a paper to keep its abstract here."))
            case .feedback:
                ContentUnavailableView("No feedback yet", systemImage: "hand.thumbsup",
                                       description: Text("Rate papers to steer your rankings."))
            }
        }
    }

    private func shortcut(_ key: KeyPress, items: [Recommendation]) -> KeyPress.Result {
        guard !searching, sheet == nil, key.modifiers.isEmpty else { return .ignored }
        if key.characters == "/" { searching = true; return .handled }
        if key.characters == "j" || key.characters == "k" {
            selection.move(key.characters == "j" ? 1 : -1, in: items.map(\.id))
            return .handled
        }
        guard key.phase == .down, let item = items.first(where: { $0.id == selection.id }) else { return .ignored }
        switch key.characters {
        case "s": reader.mark(item)
        case "i": reader.mark(item, vote: 1)
        case "x": reader.mark(item, vote: -1)
        case "w": explain.toggle()
        case "a": fullAbstract.toggle()
        default: return .ignored
        }
        return .handled
    }
}
