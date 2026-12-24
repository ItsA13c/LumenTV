import SwiftUI

struct ProgramDetailSheet: View {
    let program: EPGProgram
    let channel: Channel
    @Environment(AppStore.self) private var store
    @Environment(PlayerController.self) private var player
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    HStack(spacing: 14) {
                        ChannelLogoView(channel: channel, size: 58, cornerRadius: 14)
                        VStack(alignment: .leading, spacing: 4) {
                            Text(channel.name)
                                .font(.headline)
                            Text(program.timeRangeText)
                                .font(.subheadline.monospacedDigit())
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        if program.isLive() {
                            LiveBadge()
                        }
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        Text(program.title)
                            .font(.title2.weight(.bold))

                        HStack(spacing: 8) {
                            if let ep = program.episodeNum {
                                tagPill(ep)
                            }
                            if let cat = program.category {
                                tagPill(cat)
                            }
                            if let rating = program.rating {
                                tagPill(rating)
                            }
                        }
                    }

                    if program.isLive() {
                        VStack(alignment: .leading, spacing: 6) {
                            HStack {
                                Text("On Air Now")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(.tint)
                                Spacer()
                                Text("\(program.minutesRemaining()) min remaining")
                                    .font(.caption.monospacedDigit())
                                    .foregroundStyle(.secondary)
                            }
                            ProgressBarView(progress: program.progress(), height: 6)
                        }
                    }

                    if let desc = program.descriptionText {
                        SurfaceCard(cornerRadius: 18) {
                            Text(desc)
                                .font(.body)
                                .foregroundStyle(.primary.opacity(0.92))
                                .padding(14)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }

                    HStack(spacing: 12) {
                        Button {
                            dismiss()
                            player.play(channel: channel, store: store)
                        } label: {
                            Label(program.isLive() ? "Watch Live" : "Tune to Channel", systemImage: "play.fill")
                                .font(.headline)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 8)
                        }
                        .buttonStyle(.glassProminent)

                        if !program.isLive() && program.start > Date() {
                            Button {
                                store.toggleReminder(program: program, channel: channel)
                            } label: {
                                Label(
                                    store.hasReminder(for: program) ? "Reminded" : "Remind",
                                    systemImage: store.hasReminder(for: program) ? "bell.fill" : "bell"
                                )
                                .font(.headline)
                                .padding(.vertical, 8)
                                .padding(.horizontal, 6)
                            }
                            .buttonStyle(.glass)
                        }
                    }
                }
                .padding()
            }
            .background(AmbientBackdrop(accent: store.settings.accentTheme))
            .navigationTitle("Program Details")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }

    private func tagPill(_ text: String) -> some View {
        Text(text)
            .font(.caption.weight(.semibold))
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .background(Color.primary.opacity(0.10), in: Capsule())
    }
}
