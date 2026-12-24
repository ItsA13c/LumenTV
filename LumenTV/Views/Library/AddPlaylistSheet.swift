import SwiftUI
import UniformTypeIdentifiers

struct AddPlaylistSheet: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    enum Mode: String, CaseIterable, Identifiable {
        case m3uURL = "M3U URL"
        case xtream = "Xtream"
        case paste = "Paste / File"

        var id: String { rawValue }
    }

    @State private var mode: Mode = .m3uURL
    @State private var name = ""
    @State private var urlString = ""
    @State private var epgURLString = ""
    @State private var userAgent = ""

    // Xtream
    @State private var serverURL = ""
    @State private var username = ""
    @State private var password = ""

    // Paste / File
    @State private var rawText = ""
    @State private var showFileImporter = false
    @State private var isSubmitting = false
    @State private var localError: String?

    var body: some View {
        NavigationStack {
            Form {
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

                Section("Playlist Info") {
                    TextField("Name (optional)", text: $name)
                        .textInputAutocapitalization(.words)
                }

                switch mode {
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
                case .xtream:
                    Section("Xtream Codes Server") {
                        TextField("http://server.example.com:8080", text: $serverURL)
                            .keyboardType(.URL)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                        TextField("Username", text: $username)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                        SecureField("Password", text: $password)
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
                                Text(mode == .xtream ? "Connect & Sync" : "Import Playlist")
                                    .font(.headline)
                            }
                            Spacer()
                        }
                    }
                    .disabled(isSubmitting || !canSubmit)

                    Button("Load Built-in Demo Pack", systemImage: "sparkles.tv") {
                        store.loadDemoPack()
                        dismiss()
                    }
                }
            }
            .navigationTitle("Add Source")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Cancel") { dismiss() }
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
                    if let text = try? String(contentsOf: url, encoding: .utf8) ?? String(contentsOf: url, encoding: .isoLatin1) {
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
        case .xtream: return !serverURL.isEmpty && !username.isEmpty && !password.isEmpty
        case .paste: return !rawText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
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
            ok = await store.addXtreamPlaylist(name: name, serverURL: serverURL, username: username, password: password)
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
