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
                Preferences(settings: Settings(), purpose: .setup)
                    #if os(macOS)
                    .frame(maxWidth: 720)
                    #else
                    .frame(maxWidth: UIDevice.current.userInterfaceIdiom == .pad ? 760 : .infinity)
                    .frame(maxWidth: .infinity)
                    .background(Color(uiColor: .systemGroupedBackground))
                    #endif
            } else {
                SplitReader().id(reader.index.active)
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
                    Stepper("Days to include · \(days)", value: $days, in: 1...30)
                    Text(Edition.rangeLabel(days: days, now: Date()))
                        .foregroundStyle(.secondary).font(.subheadline)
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
                    if let previous = reader.library.history {
                        Button {
                            dismiss()
                            Task { await reader.display(.catchUp) }
                        } label: {
                            Label {
                                VStack(alignment: .leading) {
                                    Text("Open last search")
                                    Text(previous.label).font(.caption).foregroundStyle(.secondary)
                                }
                            } icon: { Image(systemName: "clock.arrow.circlepath") }
                        }.disabled(reader.status != nil)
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
                .keyboardShortcut(.defaultAction)
                .disabled(reader.status != nil)
                .controlSize(.large)
                .padding(.horizontal).padding(.vertical, 8).background(.bar)
            }
            .navigationTitle("Catch up")
            #if os(macOS)
            .formStyle(.grouped)
            .frame(width: 440, height: 425)
            #else
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } } }
        }
    }
}
