import SwiftUI

/// Settings › Pause status: what the pause rule says now, what's scheduled, and recent decisions.
/// Useful for testing on a real device and for support.
struct PauseDiagnosticsView: View {
    @EnvironmentObject private var model: AppModel
    @State private var refreshed = Date()

    private var shared: SharedStore { SharedStore.shared }

    var body: some View {
        List {
            Section("Right now") {
                LabeledContent("State", value: model.pauseState.summary)
                LabeledContent("Screen Time access", value: model.isScreenTimeAuthorized ? "Allowed" : "Not allowed")
                LabeledContent("Apps chosen", value: "\(model.pausedItemCount)")
                LabeledContent("Mode", value: model.mode.title)
                if let until = shared.unlockUntil, until > Date() {
                    LabeledContent("Unlocked until", value: until.formatted(date: .omitted, time: .shortened))
                }
                Button("Repair pause now") {
                    model.refreshPrayerSchedule()
                    refreshed = Date()
                }
            }

            Section("Prayer windows") {
                if !model.prayerSettings.isEnabled {
                    Text("Prayer-time pauses are off.").foregroundStyle(.secondary)
                } else if shared.prayerWindows.isEmpty {
                    Text("No windows — set your location in Prayer times.").foregroundStyle(.secondary)
                }
                ForEach(shared.prayerWindows, id: \.start) { window in
                    HStack {
                        Text(window.salah.title)
                        Spacer()
                        Text("\(window.start.formatted(date: .abbreviated, time: .shortened)) – \(window.end.formatted(date: .omitted, time: .shortened))")
                            .font(.footnote).monospacedDigit().foregroundStyle(.secondary)
                        if shared.hasPrayed(window) {
                            Image(systemName: "checkmark.circle.fill").foregroundStyle(Color.sage)
                                .accessibilityLabel("Prayed")
                        }
                    }
                }
            }

            Section("Scheduled wake-ups") {
                let wakes = shared.scheduledWakes.filter { $0 > Date() }
                if wakes.isEmpty { Text("None scheduled").foregroundStyle(.secondary) }
                ForEach(wakes, id: \.self) { wake in
                    Text(wake.formatted(date: .abbreviated, time: .shortened)).monospacedDigit()
                }
            }

            Section("Recent decisions") {
                ForEach(shared.pauseEvents, id: \.self) { Text($0).font(.footnote) }
            }

            if !shared.pauseErrors.isEmpty {
                Section("Errors") {
                    ForEach(shared.pauseErrors, id: \.self) {
                        Text($0).font(.footnote).foregroundStyle(Color.amberText)
                    }
                }
            }
        }
        .id(refreshed)
        .navigationTitle("Pause status")
    }
}
