import SwiftUI

struct PrayerSettingsView: View {
    @EnvironmentObject private var model: AppModel
    @State private var isLocating = false
    @State private var locationFailed = false

    private let windows = [15, 20, 30, 45]

    var body: some View {
        Form {
            Section {
                Toggle("Pause apps at prayer times", isOn: enabledBinding)
            } footer: {
                Text("At each prayer time, your chosen apps pause with \"It's time for Dhuhr\". Tap \"I've prayed\" to continue.")
            }
            .listRowBackground(Color.card)

            Section {
                Button {
                    Task { await locate() }
                } label: {
                    HStack {
                        Text(model.prayerSettings.hasLocation ? "Update my location" : "Use my location")
                        Spacer()
                        if isLocating { ProgressView() }
                    }
                }
                .disabled(isLocating)
                if let lat = model.prayerSettings.latitude, let lon = model.prayerSettings.longitude {
                    Text(String(format: "Set to %.2f, %.2f", lat, lon)).font(.footnote).foregroundStyle(.secondary)
                }
                if locationFailed {
                    Text("Couldn't get your location. Allow location for Fikr in Settings › Privacy › Location Services.")
                        .font(.footnote).foregroundStyle(Color.amberText)
                }
            } header: {
                Text("Location")
            } footer: {
                Text("Used only to calculate prayer times on this phone. Rounded to about 1 km and never sent anywhere.")
            }
            .listRowBackground(Color.card)

            Section("Calculation") {
                Picker("Method", selection: $model.prayerSettings.method) {
                    ForEach(PrayerCalculator.methods, id: \.id) { Text($0.title).tag($0.id) }
                }
                Toggle("Hanafi Asr (later)", isOn: $model.prayerSettings.hanafiAsr)
            }
            .listRowBackground(Color.card)

            Section {
                Picker("Pause for", selection: $model.prayerSettings.windowMinutes) {
                    ForEach(windows, id: \.self) { Text("\($0) minutes").tag($0) }
                }
                ForEach(Salah.allCases) { salah in
                    Toggle(salah.title, isOn: prayerBinding(salah))
                }
            } header: {
                Text("Which prayers")
            }
            .listRowBackground(Color.card)

            if model.prayerSettings.hasLocation {
                Section("Today") {
                    ForEach(model.todaysPrayers) { prayer in
                        HStack {
                            Text(prayer.salah.title)
                            Spacer()
                            Text(prayer.date, style: .time).monospacedDigit().foregroundStyle(.secondary)
                        }
                    }
                }
                .listRowBackground(Color.card)
            }
        }
        .brandedForm()
        .navigationTitle("Prayer times")
    }

    private var enabledBinding: Binding<Bool> {
        Binding {
            model.prayerSettings.isEnabled
        } set: { isOn in
            model.prayerSettings.isEnabled = isOn
            if isOn && !model.prayerSettings.hasLocation {
                Task { await locate() }
            }
        }
    }

    private func prayerBinding(_ salah: Salah) -> Binding<Bool> {
        Binding {
            model.prayerSettings.prayers.contains(salah)
        } set: { isOn in
            if isOn { model.prayerSettings.prayers.insert(salah) } else { model.prayerSettings.prayers.remove(salah) }
        }
    }

    private func locate() async {
        isLocating = true
        locationFailed = !(await model.updatePrayerLocation())
        isLocating = false
    }
}

/// Home card: the next prayer, or an active prayer pause with "I've prayed".
struct PrayerCard: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let active = model.activePrayer {
                Eyebrow(text: "Prayer pause", color: .amberText)
                Text("It's time for \(active.title).").font(TFont.serif(24, relativeTo: .title))
                Text("Your apps are paused until you've prayed.").font(TFont.ui(14)).foregroundStyle(Color.inkSecondary)
                PrimaryButton(title: "I've prayed") { model.markPrayed() }
            } else if model.prayerSettings.isEnabled, let next = model.nextPrayer {
                Eyebrow(text: "Next prayer")
                HStack(alignment: .firstTextBaseline) {
                    Text(next.salah.title).font(TFont.serif(24, relativeTo: .title))
                    Spacer()
                    Text(next.date, style: .time).font(TFont.ui(17, weight: .semibold)).monospacedDigit()
                }
                Text("Apps pause for \(model.prayerSettings.windowMinutes) minutes at each prayer time.")
                    .font(TFont.ui(13)).foregroundStyle(Color.inkSecondary)
            } else {
                Eyebrow(text: "Prayer times")
                Text("Pause apps when it's time to pray.").font(TFont.ui(16, weight: .medium))
                NavigationLink("Set up", value: HomeRoute.prayerSettings)
                    .font(TFont.ui(15, weight: .semibold)).foregroundStyle(Color.sage)
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.card, in: RoundedRectangle(cornerRadius: 18))
        .overlay(RoundedRectangle(cornerRadius: 18).stroke(Color.line))
    }
}
