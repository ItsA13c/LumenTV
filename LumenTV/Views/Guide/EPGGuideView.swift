import SwiftUI

struct EPGGuideView: View {
    @Environment(AppStore.self) private var store
    @Environment(PlayerController.self) private var player

    @State private var selectedGroup: String = "All"
    @State private var selectedProgramItem: SelectedProgram?
    @State private var guideStart: Date = Self.roundedStart()
    @State private var scrollToNowTrigger = 0

    private let pixelsPerMinute: CGFloat = 3.2
    private let totalHours = 12
    private let rowHeight: CGFloat = 68
    private let channelColWidth: CGFloat = 134

    struct SelectedProgram: Identifiable {
        var id: String { program.id }
        let program: EPGProgram
        let channel: Channel
    }

    static func roundedStart(from date: Date = Date()) -> Date {
        let cal = Calendar.current
        var comps = cal.dateComponents([.year, .month, .day, .hour, .minute], from: date)
        comps.minute = 0
        comps.second = 0
        return (cal.date(from: comps) ?? date).addingTimeInterval(-3600)
    }

    var body: some View {
        let groups = ["All"] + store.allGroups
        let channels = store.channels(in: selectedGroup == "All" ? nil : selectedGroup)
        let timelineWidth = CGFloat(totalHours * 60) * pixelsPerMinute
        let nowOffset = CGFloat(Date().timeIntervalSince(guideStart) / 60.0) * pixelsPerMinute

        NavigationStack {
            ZStack(alignment: .bottomTrailing) {
                AmbientBackdrop(accent: store.settings.accentTheme)

                if store.visibleChannels.isEmpty {
                    ContentUnavailableView(
                        "No TV Guide Yet",
                        systemImage: "calendar.badge.clock",
                        description: Text("Import an M3U with an EPG URL, connect Xtream, or load the Demo Pack to preview the timeline guide.")
                    )
                } else {
                    VStack(spacing: 0) {
                        // Category Filter Strip
                        ScrollView(.horizontal, showsIndicators: false) {
                            GlassEffectContainer(spacing: 8) {
                                HStack(spacing: 8) {
                                    ForEach(groups, id: \.self) { grp in
                                        GlassChip(
                                            title: grp,
                                            isSelected: selectedGroup == grp,
                                            accent: store.settings.accentTheme.color
                                        ) {
                                            selectedGroup = grp
                                        }
                                    }
                                }
                                .padding(.horizontal, 16)
                                .padding(.vertical, 8)
                            }
                        }

                        // Guide Matrix
                        ScrollView(.vertical) {
                            HStack(alignment: .top, spacing: 0) {
                                // Fixed Left Channel Column
                                VStack(spacing: 0) {
                                    // Header spacer
                                    HStack {
                                        Text(Date(), format: .dateTime.month(.abbreviated).day())
                                            .font(.caption.weight(.bold))
                                            .foregroundStyle(.secondary)
                                    }
                                    .frame(width: channelColWidth, height: 34)
                                    .background(Color.primary.opacity(0.06))

                                    ForEach(channels) { channel in
                                        Button {
                                            player.play(channel: channel, store: store)
                                        } label: {
                                            HStack(spacing: 8) {
                                                ChannelLogoView(channel: channel, size: 32, cornerRadius: 8)
                                                VStack(alignment: .leading, spacing: 1) {
                                                    Text(channel.name)
                                                        .font(.caption.weight(.bold))
                                                        .foregroundStyle(.primary)
                                                        .lineLimit(2)
                                                        .minimumScaleFactor(0.85)
                                                    if let num = channel.channelNumber {
                                                        Text("CH \(num)")
                                                            .font(.caption2.monospacedDigit())
                                                            .foregroundStyle(.secondary)
                                                    }
                                                }
                                                Spacer(minLength: 0)
                                            }
                                            .padding(.horizontal, 8)
                                            .frame(width: channelColWidth, height: rowHeight)
                                            .background(Color.primary.opacity(0.04))
                                            .overlay(alignment: .bottom) {
                                                Divider().opacity(0.45)
                                            }
                                        }
                                        .buttonStyle(.plain)
                                    }
                                }
                                .overlay(alignment: .trailing) {
                                    Divider().opacity(0.55)
                                }

                                // Horizontally Scrolling Timeline
                                ScrollViewReader { proxy in
                                    ScrollView(.horizontal, showsIndicators: false) {
                                        ZStack(alignment: .topLeading) {
                                            VStack(spacing: 0) {
                                                // Time Headers
                                                HStack(spacing: 0) {
                                                    ForEach(0..<(totalHours * 2), id: \.self) { slot in
                                                        let slotDate = guideStart.addingTimeInterval(TimeInterval(slot * 1800))
                                                        HStack {
                                                            Text(slotDate, format: .dateTime.hour().minute())
                                                                .font(.caption.weight(.semibold).monospacedDigit())
                                                                .foregroundStyle(.secondary)
                                                                .padding(.leading, 8)
                                                            Spacer()
                                                        }
                                                        .frame(width: 30 * pixelsPerMinute, height: 34)
                                                        .id(slot)
                                                        .overlay(alignment: .leading) {
                                                            Rectangle()
                                                                .fill(Color.primary.opacity(0.12))
                                                                .frame(width: 0.75)
                                                        }
                                                    }
                                                }
                                                .background(Color.primary.opacity(0.06))

                                                // Program Rows
                                                ForEach(channels) { channel in
                                                    programRow(for: channel, width: timelineWidth)
                                                }
                                            }

                                            // Current Time Vertical Indicator Line
                                            if nowOffset >= 0 && nowOffset <= timelineWidth {
                                                VStack(spacing: 0) {
                                                    Circle()
                                                        .fill(.red)
                                                        .frame(width: 9, height: 9)
                                                        .shadow(color: .red.opacity(0.7), radius: 4)
                                                    Rectangle()
                                                        .fill(.red)
                                                        .frame(width: 2)
                                                }
                                                .offset(x: nowOffset - 4.5, y: 26)
                                                .allowsHitTesting(false)
                                            }
                                        }
                                        .frame(width: timelineWidth, alignment: .leading)
                                    }
                                    .onAppear {
                                        proxy.scrollTo(2, anchor: .leading)
                                    }
                                    .onChange(of: scrollToNowTrigger) { _, _ in
                                        withAnimation(.snappy) {
                                            proxy.scrollTo(2, anchor: .leading)
                                        }
                                    }
                                }
                            }
                            .padding(.bottom, 120)
                        }
                    }
                }
            }
            .navigationTitle("TV Guide")
            .toolbar {
                if !store.visibleChannels.isEmpty {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button {
                            guideStart = Self.roundedStart()
                            scrollToNowTrigger += 1
                        } label: {
                            Label("Now", systemImage: "clock.fill")
                                .font(.subheadline.weight(.semibold))
                        }
                        .accessibilityLabel("Jump to Now")
                    }
                }
            }
            .sheet(item: $selectedProgramItem) { item in
                ProgramDetailSheet(program: item.program, channel: item.channel)
            }
        }
    }

    private func programRow(for channel: Channel, width: CGFloat) -> some View {
        let endDate = guideStart.addingTimeInterval(TimeInterval(totalHours * 3600))
        let progs = store.programs(for: channel).filter { $0.stop > guideStart && $0.start < endDate }

        return ZStack(alignment: .leading) {
            Color.clear
                .frame(width: width, height: rowHeight)

            if progs.isEmpty {
                Text("No guide information")
                    .font(.caption)
                    .foregroundStyle(.tertiary)
                    .padding(.leading, 12)
            } else {
                ForEach(progs) { prog in
                    let clampedStart = max(prog.start, guideStart)
                    let clampedStop = min(prog.stop, endDate)
                    let x = CGFloat(clampedStart.timeIntervalSince(guideStart) / 60.0) * pixelsPerMinute
                    let w = max(44, CGFloat(clampedStop.timeIntervalSince(clampedStart) / 60.0) * pixelsPerMinute - 3)
                    let isLive = prog.isLive()

                    Button {
                        selectedProgramItem = SelectedProgram(program: prog, channel: channel)
                    } label: {
                        VStack(alignment: .leading, spacing: 3) {
                            HStack(spacing: 5) {
                                if isLive {
                                    Circle()
                                        .fill(.red)
                                        .frame(width: 6, height: 6)
                                }
                                Text(prog.title)
                                    .font(.caption.weight(.bold))
                                    .foregroundStyle(.primary)
                                    .lineLimit(1)
                                Spacer(minLength: 0)
                                if store.hasReminder(for: prog) {
                                    Image(systemName: "bell.fill")
                                        .font(.caption2)
                                        .foregroundStyle(.yellow)
                                }
                            }
                            Text(prog.timeRangeText)
                                .font(.caption2.monospacedDigit())
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                            if isLive {
                                ProgressBarView(progress: prog.progress(), height: 2.5)
                            }
                        }
                        .padding(.horizontal, 8)
                        .padding(.vertical, 6)
                        .frame(width: w, height: rowHeight - 8, alignment: .leading)
                        .background(
                            isLive
                                ? store.settings.accentTheme.color.opacity(0.24)
                                : Color.primary.opacity(0.065),
                            in: RoundedRectangle(cornerRadius: 10, style: .continuous)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .strokeBorder(
                                    isLive ? store.settings.accentTheme.color.opacity(0.65) : Color.white.opacity(0.12),
                                    lineWidth: isLive ? 1 : 0.6
                                )
                        )
                    }
                    .buttonStyle(.plain)
                    .offset(x: x + 1.5)
                }
            }
        }
        .overlay(alignment: .bottom) {
            Divider().opacity(0.45)
        }
    }
}
