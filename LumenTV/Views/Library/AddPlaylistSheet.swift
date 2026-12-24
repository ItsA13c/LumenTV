import SwiftUI
import UniformTypeIdentifiers

struct AddPlaylistSheet: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    enum Mode: String, CaseIterable, Identifiable {
        case xtream = "Xtream Login"
        case m3uURL = "M3U URL"
        case paste = "Paste / File"

        var id: String { rawValue }
    }

    var initialMode: Mode = .xtream
    var editingPlaylist: Playlist? = nil

    @State private var mode: Mode
    @State private var name = ""
    @State private var urlString = ""
    @State private var epgURLString = ""
    @State private var userAgent = ""

    // Xtream
    @State private var serverURL = ""
    @State private var username = ""
    @State private var password = ""
    @State private var xtreamFormat = "m3u8"
    @State private var m3uSmartPaste = ""
    @State private var testedAccount: XtreamAccountInfo?
    @State private var isTesting = false

    // Paste / File
    @State private var rawText = ""
    @State private var showFileImporter = false
    @State private var isSubmitting = false
    @State private var localError: String?

    init(initialMode: Mode = .xtream, editingPlaylist: Playlist? = nil) {
        self.initialMode = initialMode
        self.editingPlaylist = editingPlaylist
        _mode = State(initialValue: editingPlaylist != nil ? .xtream : initialMode)
    }

    var body: some View {
        NavigationStack {
            Form {
                if editingPlaylist == nil {
                    Section {
                        Picker("Source Type", selection: $mode) {
                            ForEach(Mode.allCases) { m in
                                Text(m.rawValue).tag(m)
                            }
                        }
                        .pickerStyle(.segmented)
                        .listRowBackground(Color.clear)
                        .listRowInsets(EdgeInsets())
                    }
                }

                Section("Account / Playlist Name") {
                    TextField("Name (optional)", text: $name)
                        .textInputAutocapitalization(.words)
                }

                switch mode {
                case .xtream:
                    Section {
                        TextField("http://server.example.com:8080", text: $serverURL)
                            .keyboardType(.URL)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .onChange(of: serverURL) { _, _ in testedAccount = nil }
                        TextField("Username", text: $username)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .onChange(of: username) { _, _ in testedAccount = nil }
                        SecureField("Password", text: $password)
                            .onChange(of: password) { _, _ in testedAccount = nil }
                    } header: {
                        Text("Xtream Codes Login")
                    } footer: {
                        Text("Credentials are stored securely in your device's iOS Keychain.")
                    }

                    Section("Quick Fill from M3U Link") {
                        HStack {
                            TextField("Paste get.php?username=...&password=...", text: $m3uSmartPaste)
                                .font(.caption)
                                .textInputAutocapitalization(.never)
                                .autocorrectionDisabled()
                            Button("Parse") {
                                parseSmartPaste()
                            }
                            .font(.caption.weight(.bold))
                            .disabled(m3uSmartPaste.trimmingCharacters(in: .whitespaces).isEmpty)
                        }
                    }

                    Section("Stream Options") {
                        Picker("Live Stream Format", selection: $xtreamFormat) {
                            Text("HLS (.m3u8) — Recommended").tag("m3u8")
                            Text("MPEG-TS (.ts) — Best w/ VLC").tag("ts")
                        }
                        TextField("Custom User-Agent (optional)", text: $userAgent)
                            .font(.caption)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                    }

                    Section {
                        Button {
                            Task { await testXtreamLogin() }
                        } label: {
                            HStack {
                                Label("Test Connection", systemImage: "antenna.radiowaves.left.and.right")
                                Spacer()
                                if isTesting {
                                    ProgressView().controlSize(.small)
                                } else if testedAccount != nil {
                                    Image(systemName: "checkmark.circle.fill")
                                        .foregroundStyle(.green)
                                }
                            }
                        }
                        .disabled(isTesting || !canSubmit)

                        if let acct = testedAccount {
                            VStack(alignment: .leading, spacing: 6) {
                                HStack {
                                    Label(acct.isActive ? "Account Active" : (acct.status ?? "Unknown"), systemImage: acct.isActive ? "checkmark.seal.fill" : "exclamationmark.triangle.fill")
                                        .font(.subheadline.weight(.semibold))
                                        .foregroundStyle(acct.isActive ? .green : .orange)
                                    Spacer()
                                    if acct.isTrial {
                                        Text("TRIAL")
                                            .font(.caption2.weight(.bold))
                                            .padding(.horizontal, 6)
                                            .padding(.vertical, 2)
                                            .background(.orange.opacity(0.2), in: Capsule())
                                            .foregroundStyle(.orange)
                                    }
                                }
                                HStack(spacing: 14) {
                                    Text("Expires: \(acct.formattedExpiry)")
                                    Text("Connections: \(acct.activeConnections)/\(acct.maxConnections)")
                                }
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                if !acct.allowedOutputFormats.isEmpty {
                                    Text("Formats: \(acct.allowedOutputFormats.joined(separator: ", "))")
                                        .font(.caption2)
                                        .foregroundStyle(.tertiary)
                                }
                            }
                            .padding(.vertical, 4)
                        }
                    }

                case .m3uURL:
                    Section("M3U / M3U8 Feed") {
                        TextField("https://example.com/playlist.m3u8", text: $urlString)
                            .keyboardType(.URL)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                        TextField("EPG XMLTV URL (optional)", text: $epgURLString)
                            .keyboardType(.URL)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                        TextField("Custom User-Agent (optional)", text: $userAgent)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                    }
                case .paste:
                    Section("Import Local File") {
                        Button("Choose .m3u / .m3u8 File", systemImage: "folder.badge.plus") {
                            showFileImporter = true
                        }
                    }
                    Section("Or Paste Raw M3U") {
                        TextEditor(text: $rawText)
                            .font(.caption.monospaced())
                            .frame(minHeight: 160)
                    }
                }

                if let localError {
                    Section {
                        Text(localError)
                            .font(.caption)
                            .foregroundStyle(.red)
                    }
                }

                Section {
                    Button {
                        Task { await submit() }
                    } label: {
                        HStack {
                            Spacer()
                            if isSubmitting {
                                ProgressView()
                            } else {
                                Text(editingPlaylist != nil ? "Save & Re-Sync" : (mode == .xtream ? "Sign In & Sync" : "Import Playlist"))
                                    .font(.headline)
                            }
                            Spacer()
                        }
                    }
                    .disabled(isSubmitting || !canSubmit)

                    if editingPlaylist == nil {
                        Button("Load Built-in Demo Pack", systemImage: "sparkles.tv") {
                            store.loadDemoPack()
                            dismiss()
                        }
                    }
                }
            }
            .navigationTitle(editingPlaylist != nil ? "Edit Xtream Login" : "Add Source")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Cancel") { dismiss() }
                }
            }
            .onAppear {
                if let p = editingPlaylist {
                    name = p.name
                    serverURL = p.xtreamInfo?.serverURL ?? p.urlString ?? ""
                    username = p.xtreamInfo?.username ?? ""
                    password = KeychainStore.load(for: p.id.uuidString) ?? ""
                    userAgent = p.customUserAgent ?? ""
                    if let firstFmt = p.xtreamInfo?.allowedOutputFormats.first {
                        xtreamFormat = p.xtreamInfo?.allowedOutputFormats.contains("m3u8") == true ? "m3u8" : firstFmt
                    }
                }
            }
            .fileImporter(
                isPresented: $showFileImporter,
                allowedContentTypes: [
                    UTType(filenameExtension: "m3u") ?? .plainText,
                    UTType(filenameExtension: "m3u8") ?? .plainText,
                    .plainText
                ]
            ) { result in
                switch result {
                case .success(let url):
                    let scoped = url.startAccessingSecurityScopedResource()
                    defer { if scoped { url.stopAccessingSecurityScopedResource() } }
                    if let text = (try? String(contentsOf: url, encoding: .utf8)) ?? (try? String(contentsOf: url, encoding: .isoLatin1)) {
                        rawText = text
                        if name.isEmpty { name = url.deletingPathExtension().lastPathComponent }
                    } else {
                        localError = "Unable to read the selected file."
                    }
                case .failure(let err):
                    localError = err.localizedDescription
                }
            }
        }
    }

    private var canSubmit: Bool {
        switch mode {
        case .m3uURL: return !urlString.trimmingCharacters(in: .whitespaces).isEmpty
        case .xtream: return !serverURL.trimmingCharacters(in: .whitespaces).isEmpty && !username.trimmingCharacters(in: .whitespaces).isEmpty && !password.isEmpty
        case .paste: return !rawText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }
    }

    private func parseSmartPaste() {
        localError = nil
        guard let creds = XtreamClient.parseCredentials(fromM3UURL: m3uSmartPaste) else {
            localError = "Could not find username & password query parameters in that link."
            return
        }
        serverURL = creds.serverURL
        username = creds.username
        password = creds.password
        testedAccount = nil
        m3uSmartPaste = ""
        store.showToast("Filled Xtream credentials", systemImage: "checkmark.circle.fill")
    }

    private func testXtreamLogin() async {
        localError = nil
        testedAccount = nil
        isTesting = true
        defer { isTesting = false }

        do {
            let client = try XtreamClient(
                serverURLString: serverURL,
                username: username,
                password: password,
                outputFormat: xtreamFormat,
                userAgent: userAgent.nilIfEmpty ?? store.settings.customUserAgent
            )
            testedAccount = try await client.testConnection()
        } catch {
            localError = error.localizedDescription
        }
    }

    private func submit() async {
        localError = nil
        isSubmitting = true
        defer { isSubmitting = false }

        let ok: Bool
        switch mode {
        case .m3uURL:
            ok = await store.addM3UFromURL(name: name, urlString: urlString, epgURLString: epgURLString, customUserAgent: userAgent)
        case .xtream:
            ok = await store.addXtreamPlaylist(
                name: name,
                serverURL: serverURL,
                username: username,
                password: password,
                outputFormat: xtreamFormat,
                customUserAgent: userAgent,
                existingPlaylistID: editingPlaylist?.id
            )
        case .paste:
            ok = await store.addM3UFromText(name: name, content: rawText, sourceType: .m3uText, epgURLString: epgURLString)
        }

        if ok {
            dismiss()
        } else {
            localError = store.lastErrorMessage ?? "Failed to import playlist."
        }
    }
}
