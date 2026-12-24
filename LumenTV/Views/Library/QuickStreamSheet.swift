import SwiftUI

struct QuickStreamSheet: View {
    @Environment(PlayerController.self) private var player
    @Environment(\.dismiss) private var dismiss

    @State private var streamURLText = ""
    @State private var title = ""
    @State private var userAgent = ""

    var body: some View {
        NavigationStack {
            Form {
                Section("Stream URL") {
                    TextField("https://example.com/live.m3u8", text: $streamURLText)
                        .keyboardType(.URL)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    TextField("Title (optional)", text: $title)
                    TextField("Custom User-Agent (optional)", text: $userAgent)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                }

                Section {
                    Button {
                        if let url = URL(string: streamURLText.trimmingCharacters(in: .whitespacesAndNewlines)) {
                            dismiss()
                            player.playDirectURL(url, title: title.nilIfEmpty ?? "Direct Stream", userAgent: userAgent.nilIfEmpty)
                        }
                    } label: {
                        HStack {
                            Spacer()
                            Label("Play Stream", systemImage: "play.fill")
                                .font(.headline)
                            Spacer()
                        }
                    }
                    .disabled(URL(string: streamURLText.trimmingCharacters(in: .whitespacesAndNewlines))?.scheme == nil)
                }

                Section("Test Stream") {
                    Button("Paste Apple HLS Reference URL") {
                        streamURLText = "https://devstreaming-cdn.apple.com/videos/streaming/examples/img_bipbop_adv_example_fmp4/master.m3u8"
                        title = "Apple BipBop HLS"
                    }
                }
            }
            .navigationTitle("Quick Play")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Cancel") { dismiss() }
                }
            }
        }
        .presentationDetents([.medium])
    }
}
