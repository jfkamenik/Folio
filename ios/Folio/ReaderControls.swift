import SwiftUI

enum ReaderSheet: String, Identifiable {
    case catchUp, subjects, ranking, profile, add, summaries
    var id: String { rawValue }
}

struct ReaderSheetContent: View {
    let sheet: ReaderSheet
    @Environment(Reader.self) private var reader
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let settings = reader.library.settings
        switch sheet {
        case .ranking: Preferences(settings: settings, purpose: .ranking)
        case .profile: Preferences(settings: settings, purpose: .profile)
        case .add: Preferences(settings: Settings(), purpose: .add)
        case .subjects: EditSubjects(selection: settings.categories)
        case .summaries: SummarySetup()
        case .catchUp:
            CatchUp(days: reader.library.history?.days ?? 7)
                #if os(iOS)
                .presentationDetents(typeSize.isAccessibilitySize ? [.large] : [.height(515), .large])
                #endif
        }
    }
}

struct Destinations: View {
    @Environment(Reader.self) private var reader
    @Environment(\.dynamicTypeSize) private var typeSize
    let choose: (CollectionPage) -> Void

    var body: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(spacing: 2)) : AnyLayout(HStackLayout(spacing: 2))
        layout {
            destination(.daily).keyboardShortcut("1")
            destination(.catchUp).keyboardShortcut("3")
            destination(.saved).keyboardShortcut("2")
            destination(.feedback)
        }
        .padding(3)
        .background(.secondary.opacity(0.09), in: RoundedRectangle(cornerRadius: 13))
        .disabled(reader.status != nil)
    }

    private func destination(_ page: CollectionPage) -> some View {
        let selected = page == reader.page
        return Button {
            choose(page)
        } label: {
            let layout = typeSize.isAccessibilitySize
                ? AnyLayout(HStackLayout()) : AnyLayout(VStackLayout(spacing: 3))
            layout {
                Image(systemName: page.icon)
                Text(page.rawValue).font(.caption).fontWeight(.semibold)
                    .multilineTextAlignment(.center)
            }
            .foregroundStyle(selected ? Color.folioAccent : Color.primary.opacity(0.75))
            .frame(maxWidth: .infinity, minHeight: 44)
            .background(selected ? Color.folioAccent.opacity(0.14) : Color.clear,
                        in: RoundedRectangle(cornerRadius: 10))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(page.rawValue)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

struct ReaderHeader: View {
    @Environment(Reader.self) private var reader
    @Binding var filter: PaperFilter
    @Binding var mode: PaperDisplay
    @Binding var sheet: ReaderSheet?
    let count: Int
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            if reader.page == .daily {
                dates
            } else if reader.page == .catchUp {
                Button { sheet = .catchUp } label: {
                    Label(reader.edition?.label ?? "Change range", systemImage: "calendar")
                }.disabled(reader.status != nil)
            } else if reader.page == .feedback {
                Picker("Feedback", selection: $filter.vote) {
                    ForEach(VoteFilter.allCases, id: \.self) { Text($0.title).tag($0) }
                }.pickerStyle(.menu)
            }
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 4) {
                    subjectControls.fixedSize()
                    Spacer(minLength: 0)
                    displayMode.fixedSize()
                }
                VStack(alignment: .leading, spacing: 6) {
                    subjectControls
                    displayMode
                }
            }
            .font(.subheadline)
            HStack {
                Text(count == 1 ? "1 paper" : "\(count.formatted()) papers")
                if filter != PaperFilter() {
                    Button("Clear filters") { filter = PaperFilter() }
                } else if let checked = reader.library.checked, reader.page == .daily,
                          reader.edition?.day == reader.library.daily?.day {
                    Text("· Checked \(checked.formatted(date: .abbreviated, time: .shortened))")
                }
            }.font(.caption).foregroundStyle(.secondary)
            if reader.page.isFeed, let edition = reader.edition, edition.categories != reader.library.settings.categories {
                Text("This edition used different subjects.").font(.caption).foregroundStyle(.secondary)
            }
            if mode == .summaries {
                Button(reader.summaryOptions.provider == .off ? "Set up AI" : "AI settings",
                       systemImage: "sparkles") { sheet = .summaries }
                Text("Choose AI summary on a paper to generate one.").font(.caption).foregroundStyle(.secondary)
            }
            if let status = reader.status {
                HStack {
                    ProgressView().controlSize(.small)
                    Text(status)
                    Spacer()
                    if reader.canCancel { Button("Cancel") { reader.cancel() }.keyboardShortcut(.cancelAction) }
                }
            } else if reader.needsRerank && reader.edition != nil {
                Button("Rerank now", systemImage: "arrow.up.arrow.down") {
                    Task { await reader.rerank() }
                }
            } else if !reader.personalized {
                Button("Tune ranking", systemImage: "slider.horizontal.3") { sheet = .ranking }
            }
        }
        .buttonStyle(.borderless)
    }

    private var subjectControls: some View {
        HStack(spacing: 0) {
            subjects
            Button { sheet = .subjects } label: {
                Label("Edit subjects", systemImage: "plus.circle")
                    .labelStyle(.iconOnly)
                    #if os(iOS)
                    .frame(minWidth: 44, minHeight: 44)
                    .contentShape(Rectangle())
                    #else
                    .padding(.horizontal, 6)
                    #endif
            }.help("Edit arXiv subjects").disabled(reader.status != nil)
        }
    }

    private var displayMode: some View {
        Picker("Display mode", selection: $mode) {
            ForEach(PaperDisplay.allCases, id: \.self) { display in
                Label(display.rawValue, systemImage: display.icon).tag(display)
            }
        }.pickerStyle(.menu).labelsHidden()
    }

    private var subjects: some View {
        Menu {
            Button("All subjects") { filter.subject = nil }
            ForEach(reader.library.settings.categories, id: \.self) { code in
                Button {
                    filter.toggle(code)
                } label: {
                    if filter.subject == code { Label(code, systemImage: "checkmark") }
                    else { Text(code) }
                }
            }
        } label: {
            Label(filter.subject ?? "Subjects", systemImage: "line.3.horizontal.decrease.circle")
        }.fixedSize(horizontal: !typeSize.isAccessibilitySize, vertical: true)
    }

    @ViewBuilder private var dates: some View {
        if let edition = reader.edition {
            Menu {
                ForEach(reader.dates, id: \.self) { day in
                    let date = Date(timeIntervalSince1970: Double(day) * 86_400)
                    let label = date.formatted(Date.FormatStyle(date: .long, time: .omitted, timeZone: .gmt))
                    Button {
                        filter = PaperFilter()
                        Task { await reader.display(.daily, day: day) }
                    } label: {
                        if day == edition.day { Label(label, systemImage: "checkmark") }
                        else { Text(label) }
                    }
                }
            } label: {
                Label(edition.label, systemImage: "calendar")
                    .font(.system(.headline, design: .serif))
            }
            .disabled(reader.status != nil || reader.dates.count < 2)
            .help("Edition date")
        }
    }
}
