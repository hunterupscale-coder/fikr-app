import Foundation
import SwiftUI
import FamilyControls
import UserNotifications

/// Central app state. Settings live in the shared App Group so the extensions can read them.
@MainActor
final class AppModel: ObservableObject {
    private let shared = SharedStore.shared
    private let local = UserDefaults.standard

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
    @Published var completedDays: Set<String>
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
            PrayerScheduler.reschedule(settings: prayerSettings)
            refreshActivePrayer()
        }
    }
    /// The prayer whose pause is active now (mirrors the shared store, which the extension updates).
    @Published private(set) var activePrayer: Salah?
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
        activePrayer = SharedStore.shared.activePrayer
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
        refreshTodayReference()
    }

    // MARK: Content

    /// What the next pause asks the user to read.
    var todayPortion: Portion {
        switch readingPlan {
        case .daily: return QuranContent.shared.dailyPortion()
        case .khatm: return QuranContent.shared.khatmPortion(at: khatmPosition, size: ayatPerSession)
        }
    }

    /// Share of the Quran read so far in the read-through plan (0–1).
    var khatmProgress: Double { QuranContent.shared.progress(of: khatmPosition) }

    func refreshTodayReference() {
        shared.todayReference = todayPortion.reference
    }

    // MARK: Stats (all on-device)

    var isTodayCompleted: Bool { completedDays.contains(DayKey.today()) }

    /// Consecutive days ending today (or yesterday, so the count isn't lost before today's reading).
    var currentStreak: Int {
        let calendar = Calendar(identifier: .gregorian)
        var day = Date()
        if !completedDays.contains(DayKey.today(day)) {
            guard let yesterday = calendar.date(byAdding: .day, value: -1, to: day) else { return 0 }
            day = yesterday
        }
        var streak = 0
        while completedDays.contains(DayKey.today(day)) {
            streak += 1
            guard let previous = calendar.date(byAdding: .day, value: -1, to: day) else { break }
            day = previous
        }
        return streak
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
            authorizationError = "Screen Time access wasn't granted. You can allow it later in Settings › Screen Time."
            return false
        }
    }

    func requestNotificationPermission() async {
        _ = try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])
    }

    /// Called at the end of onboarding and whenever the chosen apps or mode change.
    func activatePause() {
        refreshTodayReference()
        if mode == .firm && isTodayCompleted {
            ShieldController.removeShields()
        } else {
            ShieldController.applyShields(selection)
        }
        try? PauseScheduler.startDailySchedule()
    }

    func completeOnboarding() {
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
        if readingPlan == .khatm {
            khatmPosition = QuranContent.shared.position(after: todayPortion)
        }
        shared.markTodayCompleted()
        completedDays = shared.completedDays

        switch (mode, choice) {
        case (.firm, _):
            // Firm: today's portion is done, so apps open until the daily schedule restarts at midnight.
            ShieldController.removeShields()
        case (.gentle, .openApps):
            ShieldController.removeShields()
            try? PauseScheduler.startUnlockWindow(minutes: shared.unlockMinutes)
        case (.gentle, .stayPaused):
            break
        }
        isShowingReader = false
    }

    var unlockMinutes: Int { shared.unlockMinutes }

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
        if let salah = shared.activePrayer { shared.markPrayed(salah) }
        ShieldController.restoreNormalState()
        refreshActivePrayer()
    }

    func refreshActivePrayer() {
        activePrayer = shared.activePrayer
    }

    /// Prayer times drift a little each day; reschedule whenever the app becomes active.
    func refreshPrayerSchedule() {
        PrayerScheduler.reschedule(settings: prayerSettings)
        refreshActivePrayer()
    }

    // MARK: Deep links

    func handle(url: URL) {
        if url.host == ReadReminder.readerRoute { isShowingReader = true }
    }

    func openReaderIfRequested() {
        if PendingRoute.consumeReader() { isShowingReader = true }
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
    var title: String { self == .daily ? "Ayah of the day" : "Read the whole Quran" }
    var summary: String {
        switch self {
        case .daily: return "A short, hand-picked passage with one reflection question. Gentle and quick."
        case .khatm: return "Continue through the Quran in order, a few ayat at every pause, until you complete a khatm."
        }
    }
}
