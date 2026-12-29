import SwiftUI

struct Preferences: View {
    @State private var draft: Settings
    @State private var references: String
    @State private var source: String
    @State private var preview: Profile?
    @State private var pending = false
    @State private var error: String?
    @State private var review = false
    @State private var showingAI = false
    @Environment(Reader.self) private var reader
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.dismiss) private var dismiss
    enum Purpose: String {
        case setup = "Set up Folio", profile = "Research profile", ranking = "Tune ranking", add = "Add researcher"
    }

    let purpose: Purpose
    private var firstRun: Bool { purpose == .setup }
    private var starting: Bool { firstRun || purpose == .add }
    private var saveTitle: String {
        if starting { return "Start" }
        return purpose == .ranking ? "Apply & rerank" : "Apply"
    }

    init(settings: Settings, purpose: Purpose) {
        _draft = State(initialValue: settings)
        _references = State(initialValue: settings.references.map(\.id).joined(separator: "\n"))
        _source = State(initialValue: settings.profile?.source ?? "")
        self.purpose = purpose
    }

    var body: some View {
        NavigationStack {
            Form {
                if firstRun {
                    VStack(alignment: .leading, spacing: 12) {
                        Image(systemName: "book.pages.fill")
                            .font(.largeTitle).foregroundStyle(Color.folioAccent)
                        Text("Your daily arXiv").font(.system(.title, design: .serif, weight: .bold))
                        Text("Preview your publications or start with subjects alone. You can tune the ranking as you read.")
                            .foregroundStyle(.secondary)
                    }
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets())
                }
                if purpose == .ranking {
                    ranking
                    Section {
                        Button { showingAI = true } label: { Label("AI summaries", systemImage: "sparkles") }
                    } footer: { Text(reader.summaryOptions.label) }
                } else {
                    if purpose == .profile && reader.index.researchers.count > 1 {
                        Section("Active researcher") {
                            ForEach(reader.index.researchers) { entry in
                                Button {
                                    pending = true
                                    Task {
                                        defer { pending = false }
                                        do { try await reader.selectResearcher(entry.id) }
                                        catch { self.error = error.localizedDescription }
                                    }
                                } label: {
                                    HStack {
                                        Text(entry.name)
                                        Spacer()
                                        if entry.id == reader.index.active { Image(systemName: "checkmark") }
                                    }
                                }.disabled(entry.id == reader.index.active)
                            }
                        }
                    }
                    profile
                    subjects
                    if starting {
                        Section {
                            Button { save() } label: {
                                Text("Open my feed").frame(maxWidth: .infinity).bold()
                            }.disabled(!canSave)
                        }
                    }
                }
                Section("About Folio") {
                    Link("Privacy policy", destination: URL(string: "https://github.com/jfkamenik/Folio/blob/main/PRIVACY.md")!)
                    Link("Support", destination: URL(string: "https://github.com/jfkamenik/Folio/blob/main/SUPPORT.md")!)
                    Text("Folio is an independent reader. Thank you to arXiv for use of its open access interoperability.")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
            .autocorrectionDisabled()
            #if os(iOS)
            .textInputAutocapitalization(.never)
            .scrollDismissesKeyboard(.immediately)
            #else
            .formStyle(.grouped)
            #endif
            .disabled(pending)
            .interactiveDismissDisabled(pending)
            .navigationTitle(purpose.rawValue)
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                if !firstRun {
                    ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() }.disabled(pending) }
                }
                ToolbarItem(placement: .confirmationAction) {
                    if pending { ProgressView() }
                    else { Button(saveTitle) { save() }.disabled(!canSave) }
                }
            }
            .sheet(isPresented: $showingAI) {
                SummarySetup()
            }
            .sheet(isPresented: $review) {
                if let profile = preview {
                    Review(profile: profile) { selected in
                        draft.profile = selected
                        if draft.categories.isEmpty { draft.categories = selected.suggested.sorted() }
                        source = selected.source
                    }
                }
            }
            .alert("Folio", isPresented: Binding(get: { error != nil }, set: { if !$0 { error = nil } })) {
                Button("OK") { error = nil }
            } message: { Text(error ?? "") }
        }
        #if os(macOS)
        .frame(minWidth: 540, idealWidth: 580, minHeight: 480, idealHeight: 620)
        #endif
    }

    private var canSave: Bool {
        !draft.categories.isEmpty && (purpose != .add || draft.profile != nil)
    }

    private var subjects: some View {
        Section {
            NavigationLink {
                SubjectsPicker(selection: $draft.categories)
            } label: {
                let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading)) : AnyLayout(HStackLayout())
                layout {
                    Label("Subjects", systemImage: "square.grid.2x2")
                    if !typeSize.isAccessibilitySize { Spacer() }
                    Text(draft.categories.isEmpty ? "Choose" : "\(draft.categories.count) selected")
                        .foregroundStyle(.secondary)
                }
            }
            if !draft.categories.isEmpty {
                Text(draft.categories.joined(separator: "  ·  ")).foregroundStyle(.secondary).font(.subheadline)
            }
        } footer: {
            Text("Review suggested subjects before starting. Use + beside Subjects to change downloads later.")
        }
    }

    @ViewBuilder private var ranking: some View {
        Section {
            Picker("Recent work", selection: $draft.halfLife) {
                ForEach([0.5, 1, 2, 4, 8, 20], id: \.self) { years in
                    Text(years == 0.5 ? "6 months" : years == 1 ? "1 year" : years == 2 ? "2 years · Default" : "\(Int(years)) years")
                        .tag(years)
                }
            }
        } footer: {
            Text("A shorter half-life emphasizes recent publications. Older interests still contribute.")
        }
        Section("Priority topics") {
            TextField("One topic per line or separated by commas", text: $draft.topics, axis: .vertical)
                .lineLimit(1...8)
        }
        Section("Authors to follow") {
            TextField("One full name per line", text: $draft.authors, axis: .vertical).lineLimit(1...8)
        }
        Section {
            TextField("One arXiv ID or link per line", text: $references, axis: .vertical).lineLimit(1...8)
            ForEach(draft.references) { paper in
                Link(paper.title, destination: paper.url).font(.subheadline)
            }
        } header: { Text("Reference papers") } footer: {
            Text("Add up to 20 papers. Folio looks for similar titles and abstracts in your subjects.")
        }
    }

    private var profile: some View {
        Section {
            if let profile = draft.profile {
                Button {
                    preview = profile
                    review = true
                } label: {
                    let count = profile.works.count
                    Label("\(profile.name) · \(count) \(count == 1 ? "publication" : "publications")",
                          systemImage: "person.crop.circle")
                }
                Button("Remove profile", role: .destructive) {
                    draft.profile = nil
                    source = ""
                }
            }
            TextField("Scholar URL, arXiv URL or full name", text: $source, axis: .vertical)
            Button(draft.profile?.source == source.cleaned ? "Refresh and preview" : "Preview") {
                pending = true
                Task {
                    defer { pending = false }
                    do {
                        preview = try await reader.service.profile(source.cleaned)
                        review = true
                    } catch { self.error = error.localizedDescription }
                }
            }
            .disabled(source.cleaned.isEmpty)
        } header: {
            Text(purpose == .add ? "Researcher" : "Research profile · optional")
        } footer: {
            VStack(alignment: .leading, spacing: 6) {
                Text("Preview sends the profile ID to Google Scholar or arXiv. Author names, including those from Scholar, go to arXiv for matching. Check for namesakes before applying.")
                if purpose == .profile {
                    Text("Editing this profile keeps its ratings and bookmarks. Choose Add researcher in the main menu for a separate library.")
                }
            }
        }
    }

    private func save() {
        guard source.cleaned.isEmpty || source.cleaned == draft.profile?.source else {
            error = "Preview your publications and choose Use this profile, or clear the profile field to continue."
            return
        }
        pending = true
        Task {
            defer { pending = false }
            do {
                draft.references = try await reader.service.references(references, existing: draft.references)
                try await reader.apply(draft, adding: purpose == .add)
                if !firstRun { dismiss() }
            } catch { self.error = error.localizedDescription }
        }
    }
}

private struct Review: View {
    let profile: Profile
    let accept: (Profile) -> Void
    @State private var excluded = Set<String>()
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Text(profile.name).font(.headline)
                    Text("\(profile.works.count - excluded.count) selected · Select to exclude unrelated work.")
                        .font(.subheadline).foregroundStyle(.secondary)
                }
                ForEach(profile.works) { paper in
                    Button {
                        if !excluded.insert(paper.id).inserted { excluded.remove(paper.id) }
                    } label: {
                        HStack(alignment: .top) {
                            Image(systemName: excluded.contains(paper.id) ? "circle" : "checkmark.circle.fill")
                            VStack(alignment: .leading) {
                                Text(paper.title.paperText).foregroundStyle(.primary)
                                if let year = paper.publicationYear {
                                    Text(year).font(.caption).foregroundStyle(.secondary)
                                }
                            }
                        }
                    }
                }
            }
            .navigationTitle("Review profile")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Use this profile") {
                        var selected = profile
                        selected.works.removeAll { excluded.contains($0.id) }
                        accept(selected)
                        dismiss()
                    }
                    .disabled(excluded.count == profile.works.count)
                }
            }
        }
        #if os(macOS)
        .frame(width: 510, height: 460)
        #endif
    }
}

struct EditSubjects: View {
    @State var selection: [String]
    @Environment(Reader.self) private var reader
    @Environment(\.dismiss) private var dismiss
    @State private var pending = false
    @State private var failure: String?

    var body: some View {
        NavigationStack {
            SubjectsPicker(selection: $selection)
                .disabled(pending)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Save subjects") {
                            pending = true
                            Task {
                                defer { pending = false }
                                var settings = reader.library.settings
                                settings.categories = selection
                                do { try await reader.apply(settings); dismiss() }
                                catch { failure = error.localizedDescription }
                            }
                        }.disabled(selection.isEmpty || pending)
                    }
                }
        }
        .interactiveDismissDisabled(pending)
        .alert("Folio", isPresented: Binding(get: { failure != nil }, set: { if !$0 { failure = nil } })) {
            Button("OK") { failure = nil }
        } message: { Text(failure ?? "") }
        #if os(macOS)
        .frame(width: 460, height: 500)
        #endif
    }
}

private struct SubjectsPicker: View {
    @Binding var selection: [String]
    @State private var query = ""

    var body: some View {
        List {
            if query.isEmpty && !selection.isEmpty {
                Section("Selected") { rows(selection) }
            }
            Section("arXiv subjects") {
                rows(Subjects.all.filter {
                    query.isEmpty ? !selection.contains($0) : $0.localizedCaseInsensitiveContains(query)
                })
            }
        }
        .navigationTitle("Subjects")
        .searchable(text: $query, prompt: "Subject code, e.g. cs.LG")
        .autocorrectionDisabled()
    }

    private func rows(_ codes: [String]) -> some View {
        ForEach(codes, id: \.self) { code in
            Button {
                if selection.contains(code) { selection.removeAll { $0 == code } }
                else { selection.append(code); selection.sort() }
            } label: {
                HStack {
                    Text(code)
                    Spacer()
                    if selection.contains(code) { Image(systemName: "checkmark") }
                }
            }
            .accessibilityAddTraits(selection.contains(code) ? .isSelected : [])
        }
    }
}
