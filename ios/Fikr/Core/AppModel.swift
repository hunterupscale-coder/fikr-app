import Foundation
import SwiftUI
import FamilyControls
import UserNotifications
import WidgetKit

/// Central app state. Settings live in the shared App Group so the extensions can read them.
@MainActor
final class AppModel: ObservableObject {
    private let shared = SharedStore.shared
    private let local = UserDefaults.standard
    let readingLog = ReadingLog.shared

    @Published var isOnboarded: Bool {
        didSet { local.set(isOnboarded, forKey: "isOnboarded") }
    }
    @Published var intentions: [String] {
        didSet { local.set(intentions, forKey: "intentions") }
    }
    /// The user's own name for the app that pulls them most (picker tokens hide app names from us).
    @Published var hardestApp: String {
        didSet { local.set(hardestApp, forKey: "hardestApp") }
    }
    @Published var dailyHours: Int {
        didSet { local.set(dailyHours, forKey: "dailyHours") }
    }
    @Published var mode: GateMode {
        didSet { shared.mode = mode }
    }
    @Published var selection: FamilyActivitySelection {
        didSet { shared.selection = selection }
    }
    /// Calendar days on which today's portion was finished (drives Firm mode's pause).
    @Published var completedDays: Set<String>
    /// The reading streak (see StreakEngine for the rules).
    @Published private(set) var streak = StreakEngine.State()
    @Published private(set) var excusedPause: ExcusedPause?
    @Published var readingDays: [String: ReadingDay] = [:]
    /// Saved reflections, newest first.
    @Published var journal: [JournalEntry] = []
    /// True once completeReading has logged the current gate reading (finishReading then won't log it twice).
    private var currentReadingLogged = false
    @Published var reminderSettings: ReminderSettings {
        didSet {
            reminderSettings.save(local)
            rescheduleReminders()
            if oldValue.isEnabled != reminderSettings.isEnabled {
                Analytics.signal(reminderSettings.isEnabled ? "Reminders.enabled" : "Reminders.disabled",
                                 ["anchor": reminderSettings.anchor.rawValue])
            }
        }
    }
    /// Where free reading in a surah stopped, for "Continue reading".
    @Published private(set) var lastSurahPosition: QuranPosition? {
        didSet {
            if let data = try? JSONEncoder().encode(lastSurahPosition) { local.set(data, forKey: "lastSurahPosition") }
        }
    }
    @Published private(set) var bookmarks: [QuranPosition] {
        didSet { if let data = try? JSONEncoder().encode(bookmarks) { local.set(data, forKey: "bookmarks") } }
    }
    /// After today's ayah is read, extra readings on the daily plan use this one (it changes after each).
    @Published private(set) var extraInsightID: String {
        didSet { local.set(extraInsightID, forKey: "extraInsightID"); refreshTodayReference() }
    }
    // Challenges and Kahf Fridays (on this phone only).
    @Published var challenges: [ChallengeEnrollment] {
        didSet { local.set(try? JSONEncoder().encode(challenges), forKey: "challenges") }
    }
    @Published var kahfFridays: Set<String> {
        didSet { local.set(Array(kahfFridays), forKey: "kahfFridays") }
    }
    /// Ayat of Al-Kahf seen today: [day key: ayah numbers].
    @Published var kahfAyat: [String: [Int]] {
        didSet { local.set(try? JSONEncoder().encode(kahfAyat), forKey: "kahfAyat") }
    }
    /// A challenge just completed, waiting to be celebrated on Home.
    @Published var challengeToCelebrate: ChallengeEnrollment?
    /// Set when the first screen appears; challenges are only closed after that.
    var challengesReady = false
    /// A surah to open on Home (from the Kahf reminder).
    @Published var requestedSurah: Int?

    /// Ramadan Live Activity on the Lock Screen (iftar / suhoor countdown).
    @Published var ramadanLiveActivity: Bool {
        didSet { local.set(ramadanLiveActivity, forKey: "ramadanLiveActivity"); refreshLiveActivity() }
    }

    @Published var dailyGoal: DailyGoal {
        didSet { local.set(dailyGoal.rawValue, forKey: "dailyGoal") }
    }

    @Published var readingPlan: ReadingPlan {
        didSet { local.set(readingPlan.rawValue, forKey: "readingPlan"); refreshTodayReference() }
    }
    /// Ayat per reading in the read-through plan.
    @Published var ayatPerSession: Int {
        didSet { local.set(ayatPerSession, forKey: "ayatPerSession"); refreshTodayReference() }
    }
    /// Where the read-through continues next.
    @Published var khatmPosition: QuranPosition {
        didSet {
            if let data = try? JSONEncoder().encode(khatmPosition) { local.set(data, forKey: "khatmPosition") }
            refreshTodayReference()
        }
    }
    @Published var isShowingReader = false
    @Published var prayerSettings: PrayerSettings {
        didSet {
            shared.prayerSettings = prayerSettings
            PrayerScheduler.refresh(settings: prayerSettings)
            rescheduleReminders()
            PauseEngine.apply(reason: "Prayer settings changed")
            refreshActivePrayer()
        }
    }
    /// Chosen reciter (Quran Foundation recitation id).
    @Published var reciterID: Int {
        didSet { local.set(reciterID, forKey: "reciterID") }
    }

    /// Recitation audio is a Plus feature and needs the Fikr API server to be configured.
    var isAudioAvailable: Bool { RecitationService.shared.isConfigured }

    /// Translation shown under the Arabic (defaults to the phone's language when available).
    @Published var translationCode: String {
        didSet {
            QuranContent.shared.setTranslation(code: translationCode)
            refreshTodayReference()
        }
    }
    @Published var ramadanSetting: RamadanModeSetting {
        didSet { local.set(ramadanSetting.rawValue, forKey: "ramadanSetting"); refreshTodayReference() }
    }
    /// Shift the Hijri date by ±2 days to match local moon sighting.
    @Published var hijriOffset: Int {
        didSet { local.set(hijriOffset, forKey: "hijriOffset"); refreshTodayReference() }
    }
    /// During Ramadan, each pause continues a 30-day khatm.
    @Published var ramadanKhatm: Bool {
        didSet { local.set(ramadanKhatm, forKey: "ramadanKhatm"); refreshTodayReference() }
    }
    @Published var ramadanAyatPerSession: Int {
        didSet { local.set(ramadanAyatPerSession, forKey: "ramadanAyatPerSession"); refreshTodayReference() }
    }
    /// The random ayah-with-context waiting for the next pause, and the ones shown recently.
    @Published private(set) var currentInsightID: String {
        didSet { local.set(currentInsightID, forKey: "currentInsightID"); refreshTodayReference() }
    }
    private var recentInsightIDs: [String] {
        get { local.stringArray(forKey: "recentInsightIDs") ?? [] }
        set { local.set(Array(newValue.suffix(15)), forKey: "recentInsightIDs") }
    }
    @Published private(set) var khatmsCompleted: Int {
        didSet { local.set(khatmsCompleted, forKey: "khatmsCompleted") }
    }
    /// Fikr Plus entitlement (from StoreManager via RootView).
    @Published private(set) var hasPlus = WidgetSnapshot.hasPlus
    #if DEBUG
    /// Testing only (Debug builds from Xcode): behave as if Plus were active.
    @Published var debugPretendPlus = UserDefaults.standard.bool(forKey: "debugPretendPlus") {
        didSet { UserDefaults.standard.set(debugPretendPlus, forKey: "debugPretendPlus"); plusDidChange() }
    }
    #endif

    /// Plus features unlocked (real purchase, or the Debug testing switch).
    var isPlus: Bool {
        #if DEBUG
        return hasPlus || debugPretendPlus
        #else
        return hasPlus
        #endif
    }

    func setPlus(_ value: Bool) {
        guard value != hasPlus else { return }
        hasPlus = value
        plusDidChange()
    }

    private func plusDidChange() {
        WidgetSnapshot.hasPlus = isPlus
        WidgetCenter.shared.reloadAllTimelines()
        refreshTodayReference()
    }

    /// The prayer whose pause is active now (mirrors the shared store, which the extension updates).
    @Published private(set) var activePrayer: Salah?
    /// What the pause rule says right now (shown in Settings › Pause diagnostics).
    @Published private(set) var pauseState: PauseEngine.State = .paused
    private let locationProvider = LocationProvider()
    @Published var authorizationError: String?

    init() {
        isOnboarded = local.bool(forKey: "isOnboarded")
        intentions = local.stringArray(forKey: "intentions") ?? ["Scroll less"]
        hardestApp = local.string(forKey: "hardestApp") ?? "Instagram"
        let hours = local.integer(forKey: "dailyHours")
        dailyHours = hours == 0 ? 4 : hours
        mode = SharedStore.shared.mode
        selection = SharedStore.shared.selection
        prayerSettings = SharedStore.shared.prayerSettings
        translationCode = QuranContent.shared.translation.code
        let savedReciter = local.integer(forKey: "reciterID")
        reciterID = savedReciter == 0 ? RecitationService.defaultReciterID : savedReciter
        ramadanSetting = RamadanModeSetting(rawValue: local.string(forKey: "ramadanSetting") ?? "") ?? .automatic
        hijriOffset = local.integer(forKey: "hijriOffset")
        ramadanKhatm = local.object(forKey: "ramadanKhatm") as? Bool ?? true
        let ramadanPerSession = local.integer(forKey: "ramadanAyatPerSession")
        ramadanAyatPerSession = ramadanPerSession == 0 ? 10 : ramadanPerSession
        khatmsCompleted = local.integer(forKey: "khatmsCompleted")
        currentInsightID = local.string(forKey: "currentInsightID")
            ?? QuranContent.shared.randomInsightID(excluding: []) ?? ""
        activePrayer = SharedStore.shared.activePrayer
        ramadanLiveActivity = local.object(forKey: "ramadanLiveActivity") as? Bool ?? true
        dailyGoal = DailyGoal(rawValue: local.string(forKey: "dailyGoal") ?? "") ?? .portion
        readingPlan = ReadingPlan(rawValue: local.string(forKey: "readingPlan") ?? "") ?? .daily
        let perSession = local.integer(forKey: "ayatPerSession")
        ayatPerSession = perSession == 0 ? 5 : perSession
        if let data = local.data(forKey: "khatmPosition"),
           let position = try? JSONDecoder().decode(QuranPosition.self, from: data) {
            khatmPosition = position
        } else {
            khatmPosition = .start
        }
        completedDays = SharedStore.shared.completedDays
        extraInsightID = local.string(forKey: "extraInsightID") ?? ""
        reminderSettings = ReminderSettings.load(local)
        lastSurahPosition = local.data(forKey: "lastSurahPosition")
            .flatMap { try? JSONDecoder().decode(QuranPosition?.self, from: $0) } ?? nil
        bookmarks = local.data(forKey: "bookmarks")
            .flatMap { try? JSONDecoder().decode([QuranPosition].self, from: $0) } ?? []
        challenges = local.data(forKey: "challenges")
            .flatMap { try? JSONDecoder().decode([ChallengeEnrollment].self, from: $0) } ?? []
        kahfFridays = Set(local.stringArray(forKey: "kahfFridays") ?? [])
        kahfAyat = local.data(forKey: "kahfAyat")
            .flatMap { try? JSONDecoder().decode([String: [Int]].self, from: $0) } ?? [:]
        readingLog.migrate(completedDays: completedDays)
        rolloverDailyAyah()
        refreshTodayReference()
        refreshStreak()
        rescheduleReminders()
    }

    // MARK: One ayah a day

    /// On the daily plan, today's ayah stays the same all day; a new one comes the next day.
    func rolloverDailyAyah() {
        let today = DayKey.today()
        let stored = local.string(forKey: "dailyAyahDay")
        if stored != nil && stored != today {
            recentInsightIDs = recentInsightIDs + [currentInsightID]
            currentInsightID = QuranContent.shared.randomInsightID(excluding: recentInsightIDs) ?? currentInsightID
        }
        if stored != today || extraInsightID.isEmpty || extraInsightID == currentInsightID {
            extraInsightID = QuranContent.shared.randomInsightID(excluding: recentInsightIDs + [currentInsightID]) ?? currentInsightID
        }
        local.set(today, forKey: "dailyAyahDay")
    }

    /// Today's ayah on the daily plan has been read: Home and the pause now offer another.
    var isReadingExtra: Bool {
        readingPlan == .daily && !isRamadanModeActive && isTodayCompleted
    }

    // MARK: Content

    /// What the next pause asks the user to read.
    var todayPortion: Portion {
        if isRamadanKhatmActive {
            return QuranContent.shared.khatmPortion(at: khatmPosition, size: ramadanAyatPerSession)
        }
        if isRamadanModeActive && readingPlan == .daily {
            return QuranContent.shared.ramadanPortion(day: ramadanStatus.day ?? 1)
        }
        switch readingPlan {
        case .daily:
            let id = isTodayCompleted ? extraInsightID : currentInsightID
            return QuranContent.shared.insightPortion(id: id) ?? QuranContent.shared.dailyPortion()
        case .khatm: return QuranContent.shared.khatmPortion(at: khatmPosition, size: ayatPerSession)
        }
    }

    /// Share of the Quran read so far in the read-through plan (0–1).
    var khatmProgress: Double { QuranContent.shared.progress(of: khatmPosition) }

    func refreshTodayReference() {
        let portion = todayPortion
        if isRamadanModeActive, let day = ramadanStatus.day {
            shared.todayReference = "Ramadan \(day) · \(portion.reference)"
        } else {
            shared.todayReference = portion.reference
        }
        let snapshot = WidgetSnapshot(
            reference: portion.reference,
            arabic: portion.ayat.prefix(2).map(\.arabic).joined(separator: " "),
            translation: portion.ayat.prefix(2).map(\.translation).joined(separator: " "),
            takeaway: portion.insight?.takeaway)
        if snapshot.save() { WidgetCenter.shared.reloadAllTimelines() }
        evaluateChallenges()
    }

    // MARK: Stats (all on-device)

    var isTodayCompleted: Bool { completedDays.contains(DayKey.today()) }

    /// Days in the current streak (grace and excused days keep it, but don't add to it).
    var currentStreak: Int { streak.current }

    /// Recomputes the streak (on launch, after reading, and when the app comes back: the day may have turned).
    func refreshStreak() {
        let today = DayKey.today()
        readingDays = readingLog.days
        excusedPause = readingLog.activePause(today: today)
        streak = readingLog.streak(today: today)
        journal = readingLog.journalEntries
        let recent = (0..<14).map { DayMath.adding(-$0, to: today) }.filter { readingLog.isRead($0) }
        let maghrib = PrayerCalculator.times(on: Date(), settings: prayerSettings).first { $0.salah == .maghrib }?.date
        let snapshot = StreakSnapshot(current: streak.current, readDays: recent, graceLeft: streak.graceLeft,
                                      maghrib: maghrib, writtenOn: today)
        if snapshot.save() { WidgetCenter.shared.reloadAllTimelines() }
    }

    /// Today's Fajr, when prayer times are set up (ends the late-night window that still counts for yesterday).
    private var todaysFajr: Date? {
        PrayerCalculator.times(on: Date(), settings: prayerSettings).first { $0.salah == .fajr }?.date
    }

    /// Records a reading toward the streak. Before Fajr it still counts for yesterday if yesterday is unread.
    private func logReading(ayat: Int, seconds: Int, source: ReadingSource, journal: JournalEntry? = nil) {
        let log = readingLog
        let day = StreakEngine.creditDay(now: Date(), fajr: todaysFajr) { log.isRead($0) }
        log.record(day: day, ayat: ayat, seconds: seconds, source: source, journal: journal)
        refreshStreak()
        if streak.isTodayRead { ReminderScheduler.cancelToday() }
        rescheduleReminders()
        WidgetCenter.shared.reloadAllTimelines()
    }

    /// What the completion screen celebrates.
    struct CompletionMoment: Equatable {
        /// Streak after this reading.
        var day: Int
        /// This reading added a new day (false for a second reading on the same day).
        var isNewDay: Bool
        var milestone: Int?
        /// This reading finished the whole Quran.
        var completedKhatm: Bool
    }

    /// Logs a gate reading (time read and the reflection) and returns what to celebrate.
    /// The unlock and the move to the next portion happen afterwards, in finishReading.
    func completeReading(portion: Portion, seconds: Int, answer: String?) -> CompletionMoment {
        let before = streak
        let trimmed = answer?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let entry = trimmed.isEmpty ? nil : JournalEntry(date: Date(), reference: portion.reference,
                                                          question: portion.reflection, answer: trimmed)
        logReading(ayat: portion.ayat.count, seconds: seconds, source: .portion, journal: entry)
        currentReadingLogged = true
        let finishesKhatm = isReadingThrough
            && QuranContent.shared.position(after: portion) == .start && khatmPosition != .start
        let isNewDay = streak.lifetime > before.lifetime
        let milestone = isNewDay ? StreakEngine.milestone(from: before.current, to: streak.current) : nil
        Analytics.signal("Reading.completed", ["source": "portion", "newDay": isNewDay ? "yes" : "no",
                                               "streak": Analytics.bucket(streak.current)])
        if let milestone { Analytics.signal("Streak.milestone", ["days": "\(milestone)"]) }
        if isNewDay && streak.current == 1 && before.lifetime > 0 { Analytics.signal("Streak.restarted") }
        return CompletionMoment(day: streak.current, isNewDay: isNewDay,
                                milestone: milestone,
                                completedKhatm: finishesKhatm)
    }

    /// Keeps the week's reminders in step with today's reading and the settings.
    func rescheduleReminders() {
        ReminderScheduler.reschedule(.init(settings: reminderSettings, prayerSettings: prayerSettings,
                                           isTodayRead: streak.isTodayRead, streak: streak.current,
                                           todayReference: todayPortion.reference,
                                           isKahfDoneToday: kahfFridays.contains(DayKey.today())))
    }

    // MARK: Continue reading and bookmarks

    func saveSurahPosition(surah: Int, ayah: Int) {
        lastSurahPosition = QuranPosition(surah: surah, ayah: ayah)
    }

    func isBookmarked(surah: Int, ayah: Int) -> Bool {
        bookmarks.contains(QuranPosition(surah: surah, ayah: ayah))
    }

    func toggleBookmark(surah: Int, ayah: Int) {
        let position = QuranPosition(surah: surah, ayah: ayah)
        if let index = bookmarks.firstIndex(of: position) {
            bookmarks.remove(at: index)
        } else {
            bookmarks.insert(position, at: 0)
        }
    }

    /// The first reflection in onboarding is day one of the streak (it doesn't open any apps).
    func recordOnboardingReading(ayat: Int, seconds: Int) {
        logReading(ayat: ayat, seconds: seconds, source: .portion)
    }

    /// Free reading in a surah counts once the user has read at least `minimumSurahAyat` ayat.
    static let minimumSurahAyat = 5

    func recordSurahReading(ayat: Int, seconds: Int) {
        logReading(ayat: ayat, seconds: seconds, source: .surah)
        Analytics.signal("Reading.completed", ["source": "surah", "streak": Analytics.bucket(streak.current)])
    }

    /// Ayat read after a surah reading already counted (toward the daily goal, not the streak).
    func recordSurahExtra(ayat: Int, seconds: Int) {
        guard ayat > 0 else { return }
        readingLog.record(day: DayKey.today(), ayat: ayat, seconds: seconds, source: .surah, countsAsPortion: false)
        refreshStreak()
    }

    var todayGoalProgress: Double { dailyGoal.progress(readingDays[DayKey.today()]) }

    // MARK: Excused pause

    func startExcusedPause(_ reason: ExcusedPause.Reason) {
        readingLog.startPause(reason: reason, today: DayKey.today())
        refreshStreak()
    }

    func endExcusedPause() {
        readingLog.endPause(today: DayKey.today())
        refreshStreak()
    }

    /// Last day of the running pause (it stops on its own after StreakEngine.maxExcusedDays).
    var excusedPauseLastDay: Date? {
        guard let pause = excusedPause else { return nil }
        return DayMath.startOfDay(DayMath.adding(StreakEngine.maxExcusedDays - 1, to: pause.start))
    }

    // MARK: Welcome back

    /// After a streak of 3+ days ended in the last week, Home welcomes the user back once.
    var shouldWelcomeBack: Bool {
        guard let brokenOn = streak.brokenOn, streak.lastBrokenStreak >= 3,
              streak.current <= 1, readingLog.welcomeBackSeen != brokenOn else { return false }
        return DayMath.days(from: brokenOn, to: DayKey.today()) <= 7
    }

    func dismissWelcomeBack() {
        objectWillChange.send()
        readingLog.welcomeBackSeen = streak.brokenOn
    }

    var pausedItemCount: Int {
        selection.applicationTokens.count + selection.categoryTokens.count + selection.webDomainTokens.count
    }

    // MARK: Screen Time

    var isScreenTimeAuthorized: Bool {
        AuthorizationCenter.shared.authorizationStatus == .approved
    }

    func requestScreenTimeAuthorization() async -> Bool {
        do {
            try await AuthorizationCenter.shared.requestAuthorization(for: .individual)
            authorizationError = nil
            return true
        } catch {
            authorizationError = "Screen Time access is off, so Fikr can't pause apps. You can change this anytime in Settings. Tap Continue to carry on."
            return false
        }
    }

    func requestNotificationPermission() async {
        _ = try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])
    }

    /// Called at the end of onboarding and whenever the chosen apps or mode change.
    func activatePause() {
        refreshTodayReference()
        PrayerScheduler.refresh(settings: prayerSettings)
        PauseEngine.apply(reason: "Settings changed")
        refreshActivePrayer()
    }

    func completeOnboarding() {
        Analytics.signal("Onboarding.completed", ["goal": dailyGoal.rawValue, "plan": readingPlan.rawValue,
                                                  "mode": "\(mode)", "reminders": reminderSettings.isEnabled ? "on" : "off"])
        isOnboarded = true
        activatePause()
    }

    // MARK: Reading

    enum AfterReading {
        /// Leave the apps paused.
        case stayPaused
        /// Open the apps (Gentle: for a short window; Firm: for the rest of today).
        case openApps
    }

    func finishReading(_ choice: AfterReading) {
        let portionRead = todayPortion
        if isReadingExtra {
            // Today's ayah stays for the day; the next extra reading brings a different one.
            recentInsightIDs = recentInsightIDs + [extraInsightID]
            extraInsightID = QuranContent.shared.randomInsightID(excluding: recentInsightIDs + [currentInsightID]) ?? extraInsightID
        }
        if isReadingThrough {
            let next = QuranContent.shared.position(after: todayPortion)
            if next == .start && khatmPosition != .start { khatmsCompleted += 1 }
            khatmPosition = next
            refreshLiveActivity()
        }
        shared.markTodayCompleted()
        completedDays = shared.completedDays
        if !currentReadingLogged {
            logReading(ayat: portionRead.ayat.count, seconds: 0, source: .portion)
        }
        currentReadingLogged = false
        refreshTodayReference()

        // Gentle: "Continue" opens the apps for a short window. Firm: today's reading being done
        // opens them until midnight. Either way the pause rule (PauseEngine) decides, and a prayer
        // time still pauses apps even inside an unlock window.
        if mode == .gentle && choice == .openApps {
            shared.unlockUntil = shared.unlockEnd(from: Date(), minutes: effectiveUnlockMinutes)
        } else {
            shared.unlockUntil = nil
        }
        WakeScheduler.reschedule()
        PauseEngine.apply(reason: "Reading finished")
        refreshActivePrayer()
        isShowingReader = false
    }

    /// Free: up to 30 minutes after reading. Plus: 1 h, 2 h, rest of day.
    static let freeUnlockOptions = [15, 30]
    static func isPlusUnlock(_ minutes: Int) -> Bool { minutes == SharedStore.restOfDay || minutes > 30 }

    /// The unlock length actually applied (a Plus choice falls back to 30 min without Plus).
    var effectiveUnlockMinutes: Int {
        let chosen = shared.unlockMinutes
        return !isPlus && Self.isPlusUnlock(chosen) ? 30 : chosen
    }

    /// After reading in Gentle mode, apps open for this long (minutes, or SharedStore.restOfDay).
    var unlockMinutes: Int {
        get { shared.unlockMinutes }
        set { objectWillChange.send(); shared.unlockMinutes = newValue }
    }

    // MARK: Take a break

    /// Opens the chosen apps until `until` (prayer-time pauses still apply).
    func takeBreak(until: Date) {
        shared.unlockUntil = until
        WakeScheduler.reschedule()
        PauseEngine.apply(reason: "Break until \(until.formatted(date: .omitted, time: .shortened))")
        refreshActivePrayer()
    }

    func takeBreak(hours: Int) {
        takeBreak(until: Date().addingTimeInterval(TimeInterval(hours * 3600)))
    }

    func takeBreakUntilTomorrow() {
        let calendar = Calendar.current
        let tomorrow = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: Date())) ?? Date()
        takeBreak(until: tomorrow.addingTimeInterval(-60))
    }

    func endBreak() {
        shared.unlockUntil = nil
        WakeScheduler.reschedule()
        PauseEngine.apply(reason: "Resumed")
        refreshActivePrayer()
    }

    var openUntil: Date? {
        guard let until = shared.unlockUntil, until > Date() else { return nil }
        return until
    }

    // MARK: Ramadan

    var ramadanStatus: RamadanStatus { RamadanCalendar.status(hijriOffset: hijriOffset) }

    /// Ramadan mode is a Plus feature.
    var isRamadanModeActive: Bool {
        guard isPlus else { return false }
        switch ramadanSetting {
        case .on: return true
        case .off: return false
        case .automatic: return ramadanStatus.isRamadan
        }
    }

    /// Ramadan (or the 60 days before it) without Plus: Home shows an invitation instead.
    var shouldOfferRamadanPlus: Bool {
        guard !isPlus, ramadanSetting != .off else { return false }
        return ramadanStatus.isRamadan || (ramadanStatus.daysUntil ?? 999) <= 60
    }

    var isRamadanKhatmActive: Bool { isRamadanModeActive && ramadanKhatm }

    /// Each pause continues the read-through (normal khatm plan, or Ramadan khatm).
    var isReadingThrough: Bool { readingPlan == .khatm || isRamadanKhatmActive }

    var currentJuz: Int { QuranContent.shared.juz(containing: khatmPosition) }

    /// Gentle progress line for a one-juz-a-day Ramadan khatm.
    var ramadanGoalSummary: String {
        guard let day = ramadanStatus.day else { return "Reading one juz a day completes the Quran in 30 days." }
        let goal = min(30, day)
        let done = currentJuz - 1
        if done >= goal { return "Ahead of schedule — MashaAllah. Today's goal: Juz \(goal)." }
        if currentJuz == goal { return "On track. Today's goal: finish Juz \(goal)." }
        let behind = goal - currentJuz
        return "Today's goal is Juz \(goal). You're \(behind) juz behind — every ayah counts, no pressure."
    }

    func startRamadanKhatm() {
        ramadanKhatm = true
        khatmPosition = .start
    }

    // MARK: Prayer times

    var todaysPrayers: [PrayerTime] { PrayerCalculator.times(on: Date(), settings: prayerSettings) }
    var nextPrayer: PrayerTime? { PrayerCalculator.next(settings: prayerSettings) }

    /// Asks for location once and stores it (rounded) for prayer-time calculation.
    @discardableResult
    func updatePrayerLocation() async -> Bool {
        guard let coordinate = await locationProvider.requestCoordinate() else { return false }
        prayerSettings.latitude = coordinate.latitude
        prayerSettings.longitude = coordinate.longitude
        return true
    }

    /// Honour system: ends the current prayer pause.
    func markPrayed() {
        if let window = shared.activePrayerWindow() { shared.markPrayed(window) }
        PauseEngine.apply(reason: "I've prayed (in app)")
        refreshActivePrayer()
    }

    func refreshActivePrayer() {
        activePrayer = shared.activePrayer
        pauseState = PauseEngine.state()
    }

    /// Self-healing: whenever the app becomes active, recompute prayer windows, refill the
    /// wake-ups and re-apply the pause rule.
    func refreshLiveActivity() {
        RamadanLiveActivityController.refresh(.init(
            isActive: isRamadanModeActive && ramadanLiveActivity,
            prayerSettings: prayerSettings,
            day: ramadanStatus.day,
            juz: isRamadanKhatmActive ? currentJuz : nil,
            juzProgress: khatmProgress))
    }

    func refreshPrayerSchedule() {
        PrayerScheduler.refresh(settings: prayerSettings)
        PauseEngine.apply(reason: "App opened")
        refreshActivePrayer()
    }

    // MARK: Deep links

    func handle(url: URL) {
        if url.host == ReadReminder.readerRoute { isShowingReader = true }
        if url.host == ReadReminder.kahfRoute { requestedSurah = 18 }
    }

    func openReaderIfRequested() {
        if PendingRoute.consumeReader() { isShowingReader = true }
        if PendingRoute.consumeKahf() { requestedSurah = 18 }
    }
}

/// Bridges a notification tap (which can arrive before the UI exists) to the app model.
enum PendingRoute {
    private static var reader = false
    static func requestReader() { reader = true }
    static func consumeReader() -> Bool {
        defer { reader = false }
        return reader
    }
    private static var kahf = false
    static func requestKahf() { kahf = true }
    static func consumeKahf() -> Bool {
        defer { kahf = false }
        return kahf
    }
}

extension Notification.Name {
    static let fikrOpenReader = Notification.Name("fikrOpenReader")
}

/// How the user moves through the Quran.
enum ReadingPlan: String, CaseIterable, Identifiable {
    /// A curated ayah with a reflection, the same for everyone each day.
    case daily
    /// Continue through the whole Quran in order, a few ayat at a time.
    case khatm

    var id: String { rawValue }
    var title: String { self == .daily ? "An ayah for you" : "Read the whole Quran" }
    var summary: String {
        switch self {
        case .daily: return "A different ayah each pause, with what's in it for you today."
        case .khatm: return "Continue through the Quran in order, a few ayat at every pause, until you complete a khatm."
        }
    }
}
