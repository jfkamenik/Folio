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
    let firstRun: Bool

    init(settings: Settings, firstRun: Bool) {
        _draft = State(initialValue: settings)
        _references = State(initialValue: settings.references.map(\.id).joined(separator: "\n"))
        _source = State(initialValue: settings.profile?.source ?? "")
        self.firstRun = firstRun
    }

    var body: some View {
        NavigationStack {
            Form {
                if firstRun {
                    VStack(alignment: .leading, spacing: 12) {
                        Image(systemName: "book.pages.fill")
                            .font(.largeTitle).foregroundStyle(Color.folioAccent)
                        Text("Your daily arXiv").font(.system(.title, design: .serif, weight: .bold))
                        Text("Choose subjects to start reading. Add your publications or topics to put the closest matches first.")
                            .foregroundStyle(.secondary)
                    }
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets())
                }
                profile
                Section {
                    NavigationLink {
                        SubjectsPicker(selection: $draft.categories)
                    } label: {
                        let layout = typeSize.isAccessibilitySize
                            ? AnyLayout(VStackLayout(alignment: .leading))
                            : AnyLayout(HStackLayout())
                        layout {
                            Label("Subjects", systemImage: "square.grid.2x2")
                            if !typeSize.isAccessibilitySize { Spacer() }
                            Text(draft.categories.isEmpty ? "Choose" : "\(draft.categories.count) selected")
                                .foregroundStyle(.secondary)
                        }
                    }
                    if !draft.categories.isEmpty {
                        Text(draft.categories.joined(separator: "  ·  "))
                            .foregroundStyle(.secondary).font(.subheadline)
                    }
                } footer: {
                    #if os(macOS)
                    Text("Folio checks arXiv after 07:15 local time while the reader is open, or when it next opens. Press ⌘R to refresh.")
                    #else
                    Text("Folio checks arXiv on opening after 07:15 local time. Pull down to refresh anytime.")
                    #endif
                }
                if !firstRun {
                    Section {
                        Button { showingAI = true } label: {
                            Label("AI summaries", systemImage: "sparkles")
                        }
                    } footer: { Text(reader.summaryOptions.label) }
                }
                Section("Priority topics") {
                    TextField("Topics, separated by commas", text: $draft.topics, axis: .vertical)
                        .lineLimit(1...8)
                }
                if firstRun {
                    Button { save() } label: {
                        Text("Open my feed").frame(maxWidth: .infinity).bold()
                    }
                    .disabled(draft.categories.isEmpty)
                }
                Section("Follow authors") {
                    TextField("One full name per line", text: $draft.authors, axis: .vertical)
                        .lineLimit(1...8)
                }
                Section("Reference papers") {
                    TextField("One arXiv ID or link per line", text: $references, axis: .vertical)
                        .lineLimit(1...8)
                }
                Section {
                    Stepper(value: $draft.halfLife, in: 0.5...10, step: 0.5) {
                        Text("Half-life · \(draft.halfLife.formatted()) years")
                    }
                } footer: {
                    Text("A shorter half-life emphasizes your recent publications. Interests, feedback and bookmarks stay in this app on this device.")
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
            .navigationTitle(firstRun ? "Folio" : "Tune feed")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                if !firstRun {
                    ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() }.disabled(pending) }
                }
                ToolbarItem(placement: .confirmationAction) {
                    if pending { ProgressView() }
                    else { Button(firstRun ? "Start" : "Apply") { save() }.disabled(draft.categories.isEmpty) }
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

    private var profile: some View {
        Section {
            if let profile = draft.profile {
                Button {
                    preview = profile
                    review = true
                } label: {
                    Label("\(profile.name) · \(profile.works.count) works", systemImage: "person.crop.circle")
                }
                Button("Remove profile", role: .destructive) {
                    draft.profile = nil
                    source = ""
                }
            }
            TextField("Scholar URL, arXiv URL or full name", text: $source, axis: .vertical)
            Button(draft.profile?.source == source.cleaned ? "Refresh and preview" : "Preview publications") {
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
            Text("Research profile · optional")
        } footer: {
            Text("Preview sends the profile ID to Google Scholar or arXiv. Author names, including those from Scholar, go to arXiv for matching. Check for namesakes before applying. Changing profiles keeps this device’s feedback and bookmarks.")
        }
    }

    private func save() {
        guard source.cleaned.isEmpty || source.cleaned == draft.profile?.source else {
            error = "Preview your publications and choose Use profile, or clear the profile field to continue."
            return
        }
        pending = true
        Task {
            defer { pending = false }
            do {
                draft.references = try await reader.service.references(references, existing: draft.references)
                try await reader.apply(draft)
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
            .navigationTitle("Publications")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Use profile") {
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
