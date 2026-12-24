import SwiftUI

struct SettingsView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    @State private var cacheBytes: Int64 = 0
    @State private var showResetConfirm = false
    @State private var showPINSetup = false
    @State private var pinInput = ""

    var body: some View {
        @Bindable var store = store
        let appVersion = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0.0"
        let buildNumber = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1"

        NavigationStack {
            Form {
                // Appearance
                Section("Appearance & Liquid Glass") {
                    Picker("Theme", selection: $store.settings.appearance) {
                        ForEach(AppearanceMode.allCases) { mode in
                            Text(mode.rawValue).tag(mode)
                        }
                    }
                    .onChange(of: store.settings.appearance) { _, _ in store.save() }

                    Picker("Accent Color", selection: $store.settings.accentTheme) {
                        ForEach(AccentTheme.allCases) { theme in
                            HStack {
                                Circle().fill(theme.color).frame(width: 12, height: 12)
                                Text(theme.rawValue)
                            }
                            .tag(theme)
                        }
                    }
                    .onChange(of: store.settings.accentTheme) { _, _ in store.save() }

                    Toggle("Show Channel Numbers", isOn: $store.settings.showChannelNumbers)
                        .onChange(of: store.settings.showChannelNumbers) { _, _ in store.save() }
                    Toggle("Show EPG Progress Bars", isOn: $store.settings.showEPGProgress)
                        .onChange(of: store.settings.showEPGProgress) { _, _ in store.save() }
                }

                // Playback
                Section("Playback Engine") {
                    Picker("Preferred Player", selection: $store.settings.preferredPlayer) {
                        ForEach(ExternalPlayer.allCases) { ext in
                            Label(ext.rawValue, systemImage: ext.symbolName).tag(ext)
                        }
                    }
                    .onChange(of: store.settings.preferredPlayer) { _, _ in store.save() }

                    Picker("Default Aspect Ratio", selection: $store.settings.defaultAspect) {
                        ForEach(VideoAspectPreference.allCases) { asp in
                            Text(asp.rawValue).tag(asp)
                        }
                    }
                    .onChange(of: store.settings.defaultAspect) { _, _ in store.save() }

                    Stepper("Auto-Retry: \(store.settings.autoRetryCount)x", value: $store.settings.autoRetryCount, in: 0...6)
                        .onChange(of: store.settings.autoRetryCount) { _, _ in store.save() }

                    Toggle("Auto Picture in Picture", isOn: $store.settings.enablePiPAutomatically)
                        .onChange(of: store.settings.enablePiPAutomatically) { _, _ in store.save() }

                    TextField("Default User-Agent", text: $store.settings.customUserAgent)
                        .font(.caption)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .onSubmit { store.save() }
                }

                // Playlists & EPG
                Section("Playlists & EPG") {
                    Toggle("Auto-Refresh on Launch", isOn: $store.settings.autoRefreshOnLaunch)
                        .onChange(of: store.settings.autoRefreshOnLaunch) { _, _ in store.save() }

                    Picker("Reminder Lead Time", selection: $store.settings.reminderLeadMinutes) {
                        Text("At start").tag(0)
                        Text("5 minutes before").tag(5)
                        Text("15 minutes before").tag(15)
                        Text("30 minutes before").tag(30)
                    }
                    .onChange(of: store.settings.reminderLeadMinutes) { _, _ in store.save() }
                }

                // Parental Controls
                Section("Parental Controls") {
                    Toggle("Hide Adult Categories", isOn: $store.settings.hideAdultGroups)
                        .onChange(of: store.settings.hideAdultGroups) { _, _ in store.save() }

                    Button(ParentalControl.hasPIN() ? "Change Parental PIN" : "Set Parental PIN") {
                        pinInput = ""
                        showPINSetup = true
                    }

                    if ParentalControl.hasPIN() {
                        Button("Remove PIN", role: .destructive) {
                            ParentalControl.clearPIN()
                            store.settings.parentalControlEnabled = false
                            store.save()
                        }
                    }
                }

                // Storage
                Section("Storage & Maintenance") {
                    HStack {
                        Text("Logo Cache")
                        Spacer()
                        Text(ByteCountFormatter.string(fromByteCount: cacheBytes, countStyle: .file))
                            .foregroundStyle(.secondary)
                    }
                    Button("Clear Image Cache") {
                        Task {
                            await ImageCache.shared.clear()
                            cacheBytes = await ImageCache.shared.diskUsageBytes()
                            store.showToast("Cleared logo cache", systemImage: "trash")
                        }
                    }
                    Button("Clear Watch History") {
                        store.clearHistory()
                    }
                    Button("Reset All App Data", role: .destructive) {
                        showResetConfirm = true
                    }
                }

                // About
                Section("About LumenTV") {
                    HStack {
                        Text("Version")
                        Spacer()
                        Text("\(appVersion) (\(buildNumber))")
                            .foregroundStyle(.secondary)
                    }
                    HStack {
                        Text("Minimum iOS")
                        Spacer()
                        Text("iOS 26.0 (Liquid Glass)")
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                }
            }
            .task {
                cacheBytes = await ImageCache.shared.diskUsageBytes()
            }
            .alert("Reset All Data?", isPresented: $showResetConfirm) {
                Button("Reset", role: .destructive) {
                    store.resetAllData()
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("This removes all playlists, channels, favorites, watch history, and EPG data.")
            }
            .alert("Set Parental PIN", isPresented: $showPINSetup) {
                SecureField("4–6 digit PIN", text: $pinInput)
                    .keyboardType(.numberPad)
                Button("Save") {
                    if pinInput.count >= 4 {
                        ParentalControl.setPIN(pinInput)
                        store.settings.parentalControlEnabled = true
                        store.save()
                        store.showToast("Parental PIN updated", systemImage: "lock.fill")
                    }
                }
                Button("Cancel", role: .cancel) {}
            }
        }
    }
}
