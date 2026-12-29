import SwiftUI

extension Color {
    #if os(macOS)
    static let folioAccent = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
            ? NSColor(red: 0.73, green: 0.71, blue: 1, alpha: 1)
            : NSColor(red: 0.30, green: 0.26, blue: 0.69, alpha: 1)
    })
    #else
    // Indigo needs a lighter shade on dark list cells and tinted score badges.
    static let folioAccent = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.73, green: 0.71, blue: 1, alpha: 1)
            : UIColor(red: 0.30, green: 0.26, blue: 0.69, alpha: 1)
    })
    #endif
}

@main
struct FolioApp: App {
    @State private var reader = Reader()
    @Environment(\.scenePhase) private var phase

    var body: some Scene {
        #if os(macOS)
        Window("Folio", id: "reader") {
            content.frame(minWidth: 820, minHeight: 540)
        }
        .defaultSize(width: 1120, height: 740)
        #else
        WindowGroup { content }
        #endif
    }

    private var content: some View {
        Group {
            if !reader.ready {
                if let error = reader.error {
                    ContentUnavailableView("Library unavailable", systemImage: "books.vertical", description: Text(error))
                } else { ProgressView("Opening Folio…") }
            } else if reader.library.settings.categories.isEmpty {
                Preferences(settings: Settings(), firstRun: true)
                    #if os(macOS)
                    .frame(maxWidth: 720)
                    #else
                    .frame(maxWidth: UIDevice.current.userInterfaceIdiom == .pad ? 760 : .infinity)
                    .frame(maxWidth: .infinity)
                    .background(Color(uiColor: .systemGroupedBackground))
                    #endif
            } else {
                #if os(macOS)
                SplitReader()
                #else
                if UIDevice.current.userInterfaceIdiom == .pad {
                    SplitReader()
                } else {
                    TabView {
                        Feed().tabItem { Label("Feed", systemImage: "text.book.closed") }
                        Saved().tabItem { Label("Library", systemImage: "books.vertical") }
                    }
                }
                #endif
            }
        }
        .alert("Folio", isPresented: Binding(get: { reader.ready && reader.error != nil },
                                            set: { if !$0 { reader.error = nil } })) {
            Button("OK") { reader.error = nil }
        } message: { Text(reader.error ?? "") }
        .environment(reader)
        .tint(.folioAccent)
        .task {
            await reader.start()
            #if os(macOS)
            while !Task.isCancelled {
                do { try await Task.sleep(for: .seconds(60)) } catch { break }
                await reader.check()
            }
            #endif
        }
        .onChange(of: phase) { _, new in
            if new == .active { Task { await reader.check() } }
        }
    }
}

#if os(iOS)
struct Feed: View {
    @Environment(Reader.self) private var reader
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var query = ""
    @State private var catchUp = false
    @State private var preferences = false
    @State private var subject: String?

    var body: some View {
        NavigationStack {
            let items = reader.feed(query: query, subject: subject)
            List {
                VStack(alignment: .leading, spacing: 10) {
                    if reader.library.history != nil {
                        Picker("Edition", selection: Binding(get: { reader.showingHistory }, set: { value in
                            Task { await reader.display(history: value) }
                        })) {
                            Text("Daily").tag(false)
                            Text("Catch up").tag(true)
                        }
                        .pickerStyle(.segmented)
                        .disabled(reader.status != nil)
                    }
                    if let edition = reader.edition {
                        Text(edition.label).font(.headline)
                        HStack {
                            Text("\(items.count) papers").foregroundStyle(.secondary)
                            Spacer()
                            Menu {
                                Button("All subjects") { subject = nil }
                                ForEach(reader.library.settings.categories, id: \.self) { code in
                                    Button(code) { subject = code }
                                }
                            } label: {
                                Label(subject ?? "All subjects", systemImage: "line.3.horizontal.decrease.circle")
                            }
                        }.font(.subheadline)
                    }
                    if let status = reader.status {
                        HStack {
                            ProgressView().controlSize(.small)
                            Text(status)
                            Spacer()
                            if reader.canCancel { Button("Cancel") { reader.cancel() } }
                        }.font(.subheadline)
                    } else if reader.needsRerank {
                        Button("Apply feedback now", systemImage: "arrow.up.arrow.down") {
                            Task { await reader.display(history: reader.showingHistory) }
                        }
                    } else if !reader.personalized {
                        Button("Add interests to personalize", systemImage: "sparkles") { preferences = true }
                    }
                }
                .buttonStyle(.borderless)
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets(top: 0, leading: 0, bottom: 12, trailing: 0))
                .listRowSeparator(.hidden)
                if items.isEmpty && reader.status == nil {
                    if !query.isEmpty || subject != nil {
                        ContentUnavailableView.search(text: query.isEmpty ? (subject ?? "") : query)
                    } else {
                        ContentUnavailableView {
                            Label("No papers to show", systemImage: "doc.text.magnifyingglass")
                        } description: {
                            Text("Try a longer catch-up or select more subjects.")
                        } actions: {
                            Button("Refresh") { reader.begin(days: nil) }
                        }
                    }
                }
                let personalized = reader.personalized
                Section {
                    ForEach(items) { item in PaperRow(item: item, showScore: personalized) }
                }
            }
            .listSectionSpacing(0)
            .navigationTitle("Folio")
            .searchable(text: $query, prompt: "Search papers or authors")
            .scrollDismissesKeyboard(.immediately)
            .refreshable { await reader.fetch(days: reader.showingHistory ? reader.library.history?.days : nil) }
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Tune feed", systemImage: "slider.horizontal.3") { preferences = true }
                        .disabled(reader.status != nil)
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button { catchUp = true } label: {
                        Label("Catch up", systemImage: "calendar").labelStyle(.titleAndIcon)
                    }.disabled(reader.status != nil)
                }
            }
            .sheet(isPresented: $preferences) {
                Preferences(settings: reader.library.settings, firstRun: false)
            }
            .sheet(isPresented: $catchUp) {
                CatchUp(days: reader.library.history?.days ?? 7)
                    .presentationDetents(typeSize.isAccessibilitySize ? [.large] : [.medium, .large])
            }
            .onChange(of: reader.library.settings.categories) { subject = nil }
        }
    }
}

#endif

struct CatchUp: View {
    @State var days: Int
    @ScaledMetric private var presetWidth: CGFloat = 34
    @Environment(Reader.self) private var reader
    @Environment(\.dismiss) private var dismiss

    private var presetColumns: [GridItem] {
        #if os(iOS)
        if UIDevice.current.userInterfaceIdiom == .pad && presetWidth <= 44 {
            return Array(repeating: GridItem(.flexible()), count: 5)
        }
        #endif
        return [GridItem(.adaptive(minimum: max(44, presetWidth)))]
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Stepper("Past \(days) \(days == 1 ? "day" : "days")", value: $days, in: 1...30)
                    LazyVGrid(columns: presetColumns) {
                        ForEach([1, 3, 7, 14, 30], id: \.self) { choice in
                            Button { days = choice } label: {
                                Text("\(choice)").monospacedDigit()
                                    .fixedSize().frame(maxWidth: .infinity, minHeight: 44)
                                    .background(days == choice ? Color.folioAccent.opacity(0.14)
                                                : Color.secondary.opacity(0.10), in: RoundedRectangle(cornerRadius: 9))
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .foregroundStyle(days == choice ? Color.folioAccent : Color.primary)
                            .accessibilityLabel(choice == 1 ? "1 day" : "\(choice) days")
                            .accessibilityAddTraits(days == choice ? .isSelected : [])
                        }
                    }
                } footer: {
                    Text("Original submissions in your subjects, including today in UTC. arXiv may not have made the newest papers public yet. Keep Folio open while it downloads.")
                }
            }
            .safeAreaInset(edge: .bottom) {
                Button {
                    reader.begin(days: days)
                    dismiss()
                } label: {
                    Text("Find papers").frame(maxWidth: .infinity).bold()
                        #if os(iOS)
                        .foregroundStyle(Color(uiColor: .systemBackground))
                        #endif
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .padding(.horizontal).padding(.vertical, 8).background(.bar)
            }
            .navigationTitle("Catch up")
            #if os(macOS)
            .formStyle(.grouped)
            .frame(width: 410, height: 300)
            #else
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } } }
        }
    }
}

#if os(iOS)
private struct Saved: View {
    @Environment(Reader.self) private var reader
    @State private var rated = false
    @State private var query = ""

    var body: some View {
        NavigationStack {
            let marks = reader.collection(query: query, rated: rated)
            List {
                Picker("Collection", selection: $rated) {
                    Text("Saved").tag(false)
                    Text("Feedback").tag(true)
                }
                .pickerStyle(.segmented)
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets())
                .listRowSeparator(.hidden)
                if marks.isEmpty {
                    ContentUnavailableView(rated ? "No feedback here" : "No bookmarks here",
                                           systemImage: rated ? "hand.thumbsup" : "bookmark",
                                           description: Text(rated ? "Rate papers to steer your rankings." :
                                                                "Save papers in your feed for offline reading."))
                }
                Section {
                    ForEach(marks) { mark in PaperRow(item: Recommendation(paper: mark.paper), showScore: false) }
                }
            }
            .listSectionSpacing(12)
            .navigationTitle("Library")
            .searchable(text: $query, prompt: "Search papers or authors")
        }
    }
}

#endif
