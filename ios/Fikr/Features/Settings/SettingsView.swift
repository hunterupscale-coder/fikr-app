import SwiftUI
import FamilyControls

struct SettingsView: View {
    @EnvironmentObject private var model: AppModel
    @EnvironmentObject private var store: StoreManager
    @Environment(\.dismiss) private var dismiss
    @State private var isPickerPresented = false
    @State private var isShowingPaywall = false
    @ObservedObject private var recitations = RecitationService.shared
    @State private var analyticsOn = Analytics.isEnabled

    private var reminderTime: Binding<Date> {
        Binding(
            get: {
                Calendar.current.date(bySettingHour: model.reminderSettings.hour,
                                      minute: model.reminderSettings.minute, second: 0, of: Date()) ?? Date()
            },
            set: { date in
                let c = Calendar.current.dateComponents([.hour, .minute], from: date)
                model.reminderSettings.hour = c.hour ?? 8
                model.reminderSettings.minute = c.minute ?? 0
            })
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Pausing") {
                    Button("Choose apps to pause (\(model.pausedItemCount))") { isPickerPresented = true }
                    Picker("Mode", selection: $model.mode) {
                        ForEach(GateMode.allCases) { Text($0.title).tag($0) }
                    }
                    Text(model.mode.summary).font(.footnote).foregroundStyle(.secondary)
                    if model.mode == .gentle {
                        Picker("After reading, open apps for", selection: Binding(
                            get: { model.effectiveUnlockMinutes },
                            set: { minutes in
                                if AppModel.isPlusUnlock(minutes) && !model.isPlus {
                                    isShowingPaywall = true
                                } else {
                                    model.unlockMinutes = minutes
                                }
                            })) {
                            ForEach([15, 30, 60, 120, SharedStore.restOfDay], id: \.self) {
                                Text(SharedStore.unlockLabel($0) + (AppModel.isPlusUnlock($0) && !model.isPlus ? " · Plus" : "")).tag($0)
                            }
                        }
                    }
                    if !model.isScreenTimeAuthorized {
                        Button("Allow Screen Time access") {
                            Task { _ = await model.requestScreenTimeAuthorization() }
                        }
                    }
                }
                .listRowBackground(Color.card)

                Section {
                    if let until = model.openUntil {
                        LabeledContent("Apps open until", value: until.formatted(date: .omitted, time: .shortened))
                        Button("Resume Fikr now") { model.endBreak() }
                    } else {
                        Button("Take a break for 1 hour" + (model.isPlus ? "" : " · Plus")) {
                            if model.isPlus { model.takeBreak(hours: 1) } else { isShowingPaywall = true }
                        }
                        Button("Take a break until tomorrow" + (model.isPlus ? "" : " · Plus")) {
                            if model.isPlus { model.takeBreakUntilTomorrow() } else { isShowingPaywall = true }
                        }
                    }
                } header: {
                    Text("Take a break")
                } footer: {
                    Text("Opens your chosen apps without reading. Prayer-time pauses still apply.")
                }
                .listRowBackground(Color.card)

                Section {
                    Toggle("Daily reminder", isOn: Binding(
                        get: { model.reminderSettings.isEnabled },
                        set: { on in
                            if on { Task { await model.requestNotificationPermission() } }
                            model.reminderSettings.isEnabled = on
                        }))
                    if model.reminderSettings.isEnabled {
                        Picker("When", selection: $model.reminderSettings.anchor) {
                            ForEach(ReminderSettings.Anchor.allCases) { Text($0.title).tag($0) }
                        }
                        if model.reminderSettings.anchor == .custom {
                            DatePicker("Time", selection: reminderTime, displayedComponents: .hourAndMinute)
                        }
                        Toggle("Evening streak saver", isOn: $model.reminderSettings.streakSaver)
                        Toggle("Al-Kahf on Fridays", isOn: $model.reminderSettings.kahfFriday)
                    }
                } header: {
                    Text("Reminders")
                } footer: {
                    Text(model.reminderSettings.isEnabled
                         ? "At most two a day, and none once today's reading is done. The evening one comes at 9 pm. Al-Kahf comes at 10 am on Fridays."
                         : "A gentle nudge for your daily reading. Never more than two a day.")
                }
                .listRowBackground(Color.card)

                Section {
                    if let pause = model.excusedPause, let last = model.excusedPauseLastDay {
                        LabeledContent("Paused for \(pause.reason.title.lowercased())",
                                       value: "until \(last.formatted(.dateTime.day().month()))")
                        Button("End the pause") { model.endExcusedPause() }
                    } else {
                        Menu("Pause my streak") {
                            ForEach(ExcusedPause.Reason.allCases) { reason in
                                Button(reason.title) { model.startExcusedPause(reason) }
                            }
                        }
                    }
                    NavigationLink("Journal") { JournalView() }
                } header: {
                    Text("Streak")
                } footer: {
                    Text("For days you can't read: menstruation, illness or travel. Up to \(StreakEngine.maxExcusedDays) days. Your streak is kept and these days don't count against it.")
                }
                .listRowBackground(Color.card)

                Section("Prayer times") {
                    NavigationLink {
                        PrayerSettingsView()
                    } label: {
                        LabeledContent("Pause at prayer times", value: model.prayerSettings.isEnabled ? "On" : "Off")
                    }
                }
                .listRowBackground(Color.card)

                Section("Ramadan") {
                    NavigationLink {
                        RamadanSettingsView()
                    } label: {
                        LabeledContent("Ramadan mode", value: model.ramadanSetting.title)
                    }
                }
                .listRowBackground(Color.card)

                Section("Reading") {
                    Picker("Translation", selection: $model.translationCode) {
                        ForEach(QuranContent.shared.translations) { t in
                            Text("\(t.nativeName) · \(t.translator)").tag(t.code)
                        }
                    }
                    if model.isAudioAvailable {
                        if recitations.reciters.isEmpty {
                            LabeledContent("Reciter", value: recitations.lastError ?? "Loading…")
                        } else {
                            Picker("Reciter", selection: $model.reciterID) {
                                ForEach(recitations.reciters) { Text($0.title).tag($0.id) }
                            }
                        }
                    }
                    Picker("Daily goal", selection: $model.dailyGoal) {
                        ForEach(DailyGoal.allCases) { Text($0.title).tag($0) }
                    }
                    Picker("Each pause brings", selection: $model.readingPlan) {
                        ForEach(ReadingPlan.allCases) { Text($0.title).tag($0) }
                    }
                    if model.readingPlan == .khatm {
                        Stepper("\(model.ayatPerSession) ayat per pause", value: $model.ayatPerSession, in: 1...20)
                        Text("Next: \(model.todayPortion.reference)").font(.footnote).foregroundStyle(.secondary)
                        Button("Start the read-through again from Al-Fatiha") { model.khatmPosition = .start }
                    }
                }
                .listRowBackground(Color.card)

                Section("Fikr Plus") {
                    if store.hasPlus {
                        Label("Plus is active. Jazakallahu khairan.", systemImage: "checkmark.seal")
                    } else {
                        Button("See Plus") { isShowingPaywall = true }
                    }
                    #if DEBUG
                    Toggle("Pretend Plus (testing only)", isOn: $model.debugPretendPlus)
                    #endif
                }
                .listRowBackground(Color.card)

                Section {
                    NavigationLink("Pause status & diagnostics") { PauseDiagnosticsView() }
                } footer: {
                    Text("Shows whether apps are paused right now, upcoming prayer windows and wake-ups, and recent decisions.")
                }
                .listRowBackground(Color.card)

                Section {
                    Text("Your screen-time data stays on this phone — Apple doesn't share it with us. Reflections never leave your device. No ads, no trackers.")
                        .font(.footnote)
                    if !Analytics.appID.isEmpty {
                        Toggle("Share anonymous usage counts", isOn: Binding(
                            get: { analyticsOn },
                            set: { analyticsOn = $0; Analytics.isEnabled = $0 }))
                    }
                    Link("Privacy Policy", destination: AppConfig.privacyURL)
                    Link("Terms of Use", destination: AppConfig.termsURL)
                } header: {
                    Text("Privacy")
                } footer: {
                    if !Analytics.appID.isEmpty {
                        Text("Counts like “a 7-day streak was reached” help us see whether Fikr helps. They never include what you read, your reflections or who you are.")
                    }
                }
                .listRowBackground(Color.card)

                Section("Content") {
                    Text("Arabic: Tanzil Quran Text (Uthmani 1.0.2), © Tanzil Project, CC BY 3.0. Used verbatim.")
                        .font(.footnote)
                    Link("tanzil.net", destination: URL(string: "https://tanzil.net")!)
                    Text("Translation: \(QuranContent.shared.translation.language) — \(QuranContent.shared.translation.translator).")
                        .font(.footnote)
                }
                .listRowBackground(Color.card)
            }
            .brandedForm()
            .navigationTitle("Settings")
            .task { await recitations.loadReciters() }
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
            .familyActivityPicker(isPresented: $isPickerPresented, selection: $model.selection)
            .onChange(of: model.selection) { _ in model.activatePause() }
            .onChange(of: model.mode) { _ in model.activatePause() }
            .sheet(isPresented: $isShowingPaywall) {
                PaywallView(context: .settings) { isShowingPaywall = false }
            }
        }
    }
}
