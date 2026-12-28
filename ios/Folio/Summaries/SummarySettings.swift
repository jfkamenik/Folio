import SwiftUI
#if os(macOS)
import UniformTypeIdentifiers
#endif

struct SummarySettings: View {
    let scope: String
    let finish: (SummaryOptions?) -> Void
    @State private var draft: SummaryOptions
    @State private var key = ""
    @State private var hasKey = false
    @State private var models = [String]()
    @State private var status = ""
    @State private var failed = false
    @State private var removing = false
    @State private var test: Task<Void, Never>?

    init(scope: String, options: SummaryOptions, finish: @escaping (SummaryOptions?) -> Void) {
        self.scope = scope
        self.finish = finish
        _draft = State(initialValue: options)
    }

    var body: some View {
        #if os(macOS)
        VStack(spacing: 0) {
            HStack {
                Label("AI summaries", systemImage: "sparkles").font(.title2.bold())
                Spacer()
            }.padding(.horizontal, 22).padding(.top, 16).padding(.bottom, 10)
            form.formStyle(.grouped)
            Divider()
            HStack {
                if draft.provider != .off {
                    Button("Test connection", action: check).disabled(test != nil)
                }
                if test != nil { ProgressView().controlSize(.small) }
                Text(status).foregroundStyle(failed ? Color.red : Color.secondary)
                    .font(.callout).fixedSize(horizontal: false, vertical: true)
                Spacer()
                Button("Cancel") { finish(nil) }.keyboardShortcut(.cancelAction)
                Button("Save", action: save).keyboardShortcut(.defaultAction).disabled(test != nil)
            }.padding(16)
        }
        .frame(width: 530, height: 510)
        #else
        NavigationStack {
            form
                .textInputAutocapitalization(.never)
                .navigationTitle("AI summaries").navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("Cancel") { finish(nil) } }
                    ToolbarItem(placement: .confirmationAction) { Button("Save", action: save).disabled(test != nil) }
                }
        }
        #endif
    }

    private var form: some View {
        Form {
            Section {
                Picker("Provider", selection: $draft.provider) {
                    Text("Off").tag(SummaryProvider.off)
                    Text("OpenAI").tag(SummaryProvider.openAI)
                    Text("OpenAI compatible").tag(SummaryProvider.compatible)
                    #if os(macOS)
                    Text("Ollama on this Mac").tag(SummaryProvider.ollama)
                    #endif
                }
                if draft.provider == .compatible {
                    TextField("Endpoint", text: $draft.endpoint, prompt: Text("https://…/v1/chat/completions"))
                }
                if draft.provider == .ollama {
                    HStack {
                        Picker("Model", selection: $draft.model) {
                            if draft.model.isEmpty { Text("Choose a model").tag("") }
                            ForEach(models, id: \.self) { Text($0).tag($0) }
                        }
                        Button("Scan models", action: scan)
                    }
                } else if draft.provider.usesKey {
                    TextField("Model ID", text: $draft.model, prompt: Text("Model ID"))
                    SecureField("API key", text: $key, prompt: Text(hasKey ? "Saved · enter to replace" :
                        (draft.provider == .openAI ? "API key" : "API key if required")))
                    if hasKey {
                        Button("Remove saved key", role: .destructive) { removing = true }
                    }
                    #if os(macOS) || !NATIVE_READER
                    if draft.provider == .openAI {
                        HStack {
                            #if !NATIVE_READER
                            Link("Manage OpenAI API keys", destination: URL(string: "https://platform.openai.com/api-keys")!)
                            #endif
                            #if os(macOS)
                            Spacer()
                            Button("Import key file…", action: importKey)
                            #endif
                        }
                    }
                    #endif
                }
            } footer: {
                switch draft.provider {
                case .off:
                    Text("Choose a model to summarize individual papers. Offline excerpts and ranking work without AI.")
                case .ollama:
                    Text("Start Ollama and scan for a downloaded text model. Prompts stay on this Mac.")
                case .openAI, .compatible:
                    Text("Use an endpoint you trust. Keys are saved in Keychain for this endpoint only. API charges may apply, including for the short connection test.")
                }
            }
            if draft.provider != .off {
                Section {
                    Picker("Paper text", selection: $draft.usePDF) {
                        Text("Abstract + PDF excerpts").tag(true)
                        Text("Abstract only").tag(false)
                    }
                    Toggle("Include research context", isOn: $draft.personalize)
                } footer: {
                    Text("Only when you request a summary, Folio sends the title and abstract\(draft.usePDF ? " plus selected text from the arXiv PDF" : "") to \(draft.provider == .compatible ? "your endpoint" : draft.provider.rawValue). \(draft.personalize ? "Your priority topics and matched paper titles are included." : "Your topics and matched paper titles stay private.")")
                }
                #if os(iOS)
                Section {
                    Button(action: check) { Label("Test connection", systemImage: "antenna.radiowaves.left.and.right") }
                    if test != nil { ProgressView() }
                }
                #endif
            }
            #if os(iOS)
            if !status.isEmpty { Text(status).foregroundStyle(failed ? Color.red : Color.secondary) }
            #endif
        }
        .autocorrectionDisabled()
        .disabled(test != nil)
        .onAppear {
            if draft.provider == .ollama { models = [draft.model] }
            updateKeyStatus()
        }
        .onDisappear { test?.cancel() }
        .onChange(of: draft.provider) { _, provider in
            draft.model = provider == .openAI ? "gpt-5.4-mini" : ""
            draft.endpoint = ""
            draft.personalize = false
            updateKeyStatus()
        }
        .onChange(of: draft.endpoint) { _, _ in
            draft.personalize = false
            updateKeyStatus()
        }
        .onChange(of: draft.model) { _, _ in status = "" }
        .onChange(of: key) { _, _ in status = "" }
        .alert("Remove this API key from Keychain?", isPresented: $removing) {
            Button("Cancel", role: .cancel) {}
            Button("Remove", role: .destructive) {
                do {
                    try SummaryKey(scope, draft).remove()
                    updateKeyStatus()
                } catch { failure(error) }
            }
        } message: { Text("This takes effect immediately, even if you cancel setup.") }
    }

    private func updateKeyStatus() {
        key = ""
        status = ""
        hasKey = draft.provider.usesKey && SummaryKey(scope, draft).exists
    }

    #if os(macOS)
    private func importKey() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.plainText]
        panel.message = "Choose a text file containing one OpenAI API key. Save to store it in Keychain."
        panel.prompt = "Import"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            let file = try FileHandle(forReadingFrom: url)
            defer { try? file.close() }
            key = try SummaryKey.openAIKey(from: file.read(upToCount: 1025) ?? Data())
        } catch let error as SummaryError { failure(error) }
        catch { failure(SummaryError("Couldn’t open this key file. Check its permissions.")) }
    }
    #endif

    private func failure(_ error: Error) {
        status = error.localizedDescription
        failed = true
    }

    private func scan() {
        status = ""
        test = Task {
            defer { test = nil }
            do {
                models = try await SummaryClient().models()
                guard let first = models.first else { throw SummaryError("No downloaded text models found.") }
                if !models.contains(draft.model) { draft.model = first }
            } catch { failure(error) }
        }
    }

    private func check() {
        status = ""
        test = Task {
            defer { test = nil }
            do {
                let token = try draft.key(scope, replacement: key.trimmingCharacters(in: .whitespacesAndNewlines))
                try await SummaryClient().test(options: draft, key: token)
                status = "Model responded successfully."
                failed = false
            } catch { failure(error) }
        }
    }

    private func save() {
        do {
            if draft.provider == .off {
                draft = SummaryOptions()
            } else {
                let replacement = key.trimmingCharacters(in: .whitespacesAndNewlines)
                let token = try draft.key(scope, replacement: replacement)
                if !replacement.isEmpty { try SummaryKey(scope, draft).store(token) }
            }
            try draft.save(scope)
            finish(draft)
        } catch { failure(error) }
    }
}
