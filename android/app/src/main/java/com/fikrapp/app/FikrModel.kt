package com.fikrapp.app

import android.app.AppOpsManager
import android.content.Context
import android.os.Build
import android.os.Process
import android.provider.Settings
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.core.content.ContextCompat
import com.fikrapp.app.data.ChallengeEngine
import com.fikrapp.app.data.ChallengeEnrollment
import com.fikrapp.app.data.ChallengeKind
import com.fikrapp.app.data.DailyGoal
import com.fikrapp.app.data.DayMath
import com.fikrapp.app.data.ExcusedPause
import com.fikrapp.app.data.FikrStore
import com.fikrapp.app.data.JournalEntry
import com.fikrapp.app.data.ReadingDay
import com.fikrapp.app.data.ReadingLog
import com.fikrapp.app.data.ReadingSource
import com.fikrapp.app.data.StreakEngine
import com.fikrapp.app.data.GateMode
import com.fikrapp.app.data.Portion
import com.fikrapp.app.data.PrayerSettings
import com.fikrapp.app.data.QuranContent
import com.fikrapp.app.data.QuranPosition
import com.fikrapp.app.data.RamadanCalendar
import com.fikrapp.app.data.RamadanModeSetting
import com.fikrapp.app.data.RamadanStatus
import com.fikrapp.app.data.ReadingPlan
import com.fikrapp.app.data.Salah
import com.fikrapp.app.data.WidgetSnapshot
import com.fikrapp.app.pause.AppMonitorService
import com.fikrapp.app.pause.PauseEngine
import com.fikrapp.app.prayer.PrayerCalculator
import com.fikrapp.app.prayer.PrayerTime
import com.fikrapp.app.widget.FikrWidget
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.launch
import java.util.Calendar
import kotlin.properties.ReadWriteProperty
import kotlin.reflect.KProperty

/** A Compose-observable value that is saved to FikrStore whenever it changes. */
private class Persisted<T>(initial: T, private val save: (T) -> Unit, private val after: () -> Unit = {}) :
    ReadWriteProperty<Any?, T> {
    private val state = mutableStateOf(initial)
    override fun getValue(thisRef: Any?, property: KProperty<*>): T = state.value
    override fun setValue(thisRef: Any?, property: KProperty<*>, value: T) {
        state.value = value
        save(value)
        after()
    }
}

/** Central app state — the Android counterpart of the iOS AppModel. */
class FikrModel(private val context: Context, private val scope: CoroutineScope) {
    val store = FikrStore(context)
    val content = QuranContent(context)
    val readingLog = ReadingLog(context)

    var isOnboarded by Persisted(store.isOnboarded, { store.isOnboarded = it })
    var intentions by Persisted(store.intentions, { store.intentions = it })
    var hardestApp by Persisted(store.hardestApp, { store.hardestApp = it })
    var dailyHours by Persisted(store.dailyHours, { store.dailyHours = it })
    var mode by Persisted(store.mode, { store.mode = it }, { applyPause("Mode changed") })
    var blockedPackages by Persisted(store.blockedPackages, { store.blockedPackages = it }, { ensureMonitor() })

    var readingPlan by Persisted(store.readingPlan, { store.readingPlan = it }, { refreshTodayReference() })
    var ayatPerSession by Persisted(store.ayatPerSession, { store.ayatPerSession = it }, { refreshTodayReference() })
    var khatmPosition by Persisted(store.khatmPosition, { store.khatmPosition = it }, { refreshTodayReference() })
    var khatmsCompleted by Persisted(store.khatmsCompleted, { store.khatmsCompleted = it })
    var completedDays by Persisted(store.completedDays, { store.completedDays = it })
    var currentInsightId by Persisted(
        store.currentInsightId ?: content.randomInsightId(emptyList()).orEmpty(),
        { store.currentInsightId = it }, { refreshTodayReference() })
    var translationCode by Persisted(content.translation.code, { content.setTranslation(it) }, { refreshTodayReference() })

    var ramadanSetting by Persisted(store.ramadanSetting, { store.ramadanSetting = it }, { refreshTodayReference() })
    var hijriOffset by Persisted(store.hijriOffset, { store.hijriOffset = it }, { refreshTodayReference() })
    var ramadanKhatm by Persisted(store.ramadanKhatm, { store.ramadanKhatm = it }, { refreshTodayReference() })
    var ramadanAyatPerSession by Persisted(store.ramadanAyatPerSession, { store.ramadanAyatPerSession = it }, { refreshTodayReference() })

    var prayerSettings by Persisted(store.prayerSettings, { store.prayerSettings = it }, {
        PrayerCalculator.refreshWindows(store)
        applyPause("Prayer settings changed")
    })
    var reciterId by Persisted(store.reciterId, { store.reciterId = it })
    var unlockMinutes by Persisted(store.unlockMinutes, { store.unlockMinutes = it })

    // Streak & daily loop (port of iOS phases 1–5)
    var dailyGoal by Persisted(store.dailyGoal, { store.dailyGoal = it })
    var reminderSettings by Persisted(store.reminderSettings, { store.reminderSettings = it }, { rescheduleReminders() })
    var extraInsightId by Persisted(store.extraInsightId.orEmpty(), { store.extraInsightId = it }, { refreshTodayReference() })
        private set
    var bookmarks by Persisted(store.bookmarks, { store.bookmarks = it })
        private set
    var lastSurahPosition by Persisted(store.lastSurahPosition, { store.lastSurahPosition = it })
        private set
    var challenges by Persisted(store.challenges, { store.challenges = it })
    var kahfFridays by Persisted(store.kahfFridays, { store.kahfFridays = it })
        private set
    var kahfAyat by Persisted(store.kahfAyat, { store.kahfAyat = it })
        private set
    var streak by mutableStateOf(StreakEngine.State())
        private set
    var readingDays by mutableStateOf<Map<String, ReadingDay>>(emptyMap())
        private set
    var journal by mutableStateOf<List<JournalEntry>>(emptyList())
        private set
    var excusedPause by mutableStateOf<ExcusedPause?>(null)
        private set
    var welcomeBackSeen by mutableStateOf(readingLog.welcomeBackSeen)
        private set
    var challengeToCelebrate by mutableStateOf<ChallengeEnrollment?>(null)
    var supportHiddenUntil by Persisted(store.supportHiddenUntil, { store.supportHiddenUntil = it })
    private var currentReadingLogged = false

    var hasPlus by Persisted(store.hasPlus, { store.hasPlus = it }, { plusChanged() })
        private set
    var debugPretendPlus by Persisted(store.debugPretendPlus, { store.debugPretendPlus = it }, { plusChanged() })

    /** Plus features unlocked (purchase, or the Debug testing switch). */
    val isPlus: Boolean get() = hasPlus || (BuildConfig.DEBUG && debugPretendPlus)

    // Live state
    var pauseState by mutableStateOf<PauseEngine.State>(PauseEngine.State.Paused)
        private set
    var activePrayer by mutableStateOf<Salah?>(null)
        private set
    var unlockUntil by mutableStateOf(store.unlockUntil)
        private set
    /** Set to open the reader (from the pause screen, widget, or Home). */
    var isShowingReader by mutableStateOf(false)
    var permissionsVersion by mutableStateOf(0)
    /** A surah to open (from an app shortcut or the Kahf reminder). */
    var requestedSurah by mutableStateOf<Int?>(null)
    /** A screen to open (from an app shortcut). */
    var requestedRoute by mutableStateOf<String?>(null)
        private set

    init {
        readingLog.migrate(store.completedDays)
        rolloverDailyAyah()
        refreshStreak()
        refreshTodayReference()
        PrayerCalculator.refreshWindows(store)
        refreshPauseState()
    }

    fun setPlus(value: Boolean) { if (value != hasPlus) hasPlus = value }

    private fun plusChanged() {
        refreshTodayReference()
        updateWidget()
    }

    // MARK: Content

    val todayPortion: Portion
        get() {
            if (isRamadanKhatmActive) return content.khatmPortion(khatmPosition, ramadanAyatPerSession)
            if (isRamadanModeActive && readingPlan == ReadingPlan.DAILY) return content.ramadanPortion(ramadanStatus.day ?: 1)
            return when (readingPlan) {
                ReadingPlan.DAILY -> content.insightPortion(if (isTodayCompleted) extraInsightId else currentInsightId)
                    ?: content.dailyPortion()
                ReadingPlan.KHATM -> content.khatmPortion(khatmPosition, ayatPerSession)
            }
        }

    val khatmProgress: Double get() = content.progress(khatmPosition)
    val currentJuz: Int get() = content.juzContaining(khatmPosition)
    val isTodayCompleted: Boolean get() = com.fikrapp.app.data.DayKey.today() in completedDays

    fun refreshTodayReference() {
        val portion = todayPortion
        val day = ramadanStatus.day
        store.todayReference = if (isRamadanModeActive && day != null) "Ramadan $day · ${portion.reference}" else portion.reference
        val snapshot = WidgetSnapshot(
            reference = portion.reference,
            arabic = portion.ayat.take(2).joinToString(" ") { it.arabic },
            translation = portion.ayat.take(2).joinToString(" ") { it.translation },
            takeaway = portion.insight?.takeaway,
        )
        if (store.widgetSnapshot != snapshot) {
            store.widgetSnapshot = snapshot
            updateWidget()
        }
    }

    val currentStreak: Int
        get() {
            val cal = Calendar.getInstance()
            if (com.fikrapp.app.data.DayKey.of(cal.timeInMillis) !in completedDays) cal.add(Calendar.DAY_OF_YEAR, -1)
            var streak = 0
            while (com.fikrapp.app.data.DayKey.of(cal.timeInMillis) in completedDays) {
                streak++
                cal.add(Calendar.DAY_OF_YEAR, -1)
            }
            return streak
        }

    // MARK: Reading

    enum class AfterReading { STAY_PAUSED, OPEN_APPS }

    /** On the daily plan, today's ayah stays the same all day; a new one comes the next day. */
    fun rolloverDailyAyah() {
        val today = DayMath.today()
        val stored = store.dailyAyahDay
        if (stored != null && stored != today) {
            store.recentInsightIds = store.recentInsightIds + currentInsightId
            currentInsightId = content.randomInsightId(store.recentInsightIds) ?: currentInsightId
        }
        if (stored != today || extraInsightId.isEmpty() || extraInsightId == currentInsightId) {
            extraInsightId = content.randomInsightId(store.recentInsightIds + currentInsightId) ?: currentInsightId
        }
        store.dailyAyahDay = today
    }

    /** Today's ayah on the daily plan has been read: Home and the pause now offer another. */
    val isReadingExtra: Boolean get() = readingPlan == ReadingPlan.DAILY && !isRamadanModeActive && isTodayCompleted

    /** Recomputes the streak (on launch, after reading, and when the app comes back). */
    fun refreshStreak() {
        val today = DayMath.today()
        readingDays = readingLog.days
        excusedPause = readingLog.activePause(today)
        streak = readingLog.streak(today)
        journal = readingLog.journalEntries
        store.recordStreakForWidget(streak.current, streak.isTodayRead,
            (0 until 7).map { DayMath.adding(-it, today) }.filter { readingLog.isRead(it) })
        updateWidget()
    }

    private val todaysFajr: Long? get() = todaysPrayers.firstOrNull { it.salah == Salah.FAJR }?.time

    /** Records a reading toward the streak. Before Fajr it still counts for yesterday if yesterday is unread. */
    private fun logReading(ayat: Int, seconds: Int, source: ReadingSource, journal: JournalEntry? = null) {
        val day = StreakEngine.creditDay(System.currentTimeMillis(), todaysFajr) { readingLog.isRead(it) }
        readingLog.record(day, ayat, seconds, source, journal = journal)
        refreshStreak()
        evaluateChallenges()
        onReadingLogged()
    }

    /** After a reading: today's reminders are no longer needed. */
    var onReadingLogged: () -> Unit = {
        com.fikrapp.app.reminders.ReminderReceiver.clearToday(context)
        rescheduleReminders()
    }

    /** Replaces the scheduled reminders with the next week's (cheap; called often). */
    fun rescheduleReminders() {
        runCatching {
            com.fikrapp.app.reminders.ReminderScheduler.reschedule(context, com.fikrapp.app.reminders.ReminderScheduler.Context(
                settings = reminderSettings, prayerSettings = prayerSettings, isTodayRead = streak.isTodayRead,
                streak = streak.current, todayReference = todayPortion.reference, isKahfDoneToday = isKahfDoneToday,
            ))
        }
    }

    data class CompletionMoment(val day: Int, val isNewDay: Boolean, val milestone: Int?, val completedKhatm: Boolean)

    /** Logs a gate reading (time read and the reflection) and returns what to celebrate. */
    fun completeReading(portion: Portion, seconds: Int, answer: String?): CompletionMoment {
        val before = streak
        val trimmed = answer?.trim().orEmpty()
        val entry = if (trimmed.isEmpty()) null else JournalEntry(date = System.currentTimeMillis(), reference = portion.reference,
            question = portion.reflection, answer = trimmed)
        logReading(portion.ayat.size, seconds, ReadingSource.PORTION, entry)
        currentReadingLogged = true
        val finishesKhatm = isReadingThrough && content.positionAfter(portion) == QuranPosition.START && khatmPosition != QuranPosition.START
        val isNewDay = streak.lifetime > before.lifetime
        val milestone = if (isNewDay) StreakEngine.milestone(before.current, streak.current) else null
        return CompletionMoment(streak.current, isNewDay, milestone, finishesKhatm)
    }

    /** The first reflection in onboarding is day one of the streak. */
    fun recordOnboardingReading(ayat: Int, seconds: Int) = logReading(ayat, seconds, ReadingSource.PORTION)

    /** Free reading in a surah counts once at least MINIMUM_SURAH_AYAT ayat were read. */
    fun recordSurahReading(ayat: Int, seconds: Int) = logReading(ayat, seconds, ReadingSource.SURAH)

    /** Ayat read after a surah reading already counted (toward the daily goal, not the streak). */
    fun recordSurahExtra(ayat: Int, seconds: Int) {
        if (ayat <= 0) return
        readingLog.record(DayMath.today(), ayat, seconds, ReadingSource.SURAH, countsAsPortion = false)
        refreshStreak()
    }

    val todayGoalProgress: Double get() = dailyGoal.progress(readingDays[DayMath.today()])

    // Continue reading & bookmarks

    fun saveSurahPosition(surah: Int, ayah: Int) { lastSurahPosition = QuranPosition(surah, ayah) }
    fun isBookmarked(surah: Int, ayah: Int) = QuranPosition(surah, ayah) in bookmarks
    fun toggleBookmark(surah: Int, ayah: Int) {
        val position = QuranPosition(surah, ayah)
        bookmarks = if (position in bookmarks) bookmarks - position else listOf(position) + bookmarks
    }

    // Excused pause

    fun startExcusedPause(reason: ExcusedPause.Reason) { readingLog.startPause(reason, DayMath.today()); refreshStreak() }
    fun endExcusedPause() { readingLog.endPause(DayMath.today()); refreshStreak() }
    val excusedPauseLastDay: String? get() = excusedPause?.let { DayMath.adding(StreakEngine.MAX_EXCUSED_DAYS - 1, it.start) }

    // Welcome back

    /** After a streak of 3+ days ended in the last week, Home welcomes the user back once. */
    val shouldWelcomeBack: Boolean
        get() {
            val brokenOn = streak.brokenOn ?: return false
            if (streak.lastBrokenStreak < 3 || streak.current > 1 || welcomeBackSeen == brokenOn) return false
            return DayMath.days(brokenOn, DayMath.today()) <= 7
        }

    fun dismissWelcomeBack() {
        readingLog.welcomeBackSeen = streak.brokenOn
        welcomeBackSeen = streak.brokenOn
    }

    // Challenges

    val activeChallenges: List<ChallengeEnrollment> get() = challenges.filter { it.finishedOn == null }
    val finishedChallenges: List<ChallengeEnrollment> get() = challenges.filter { it.finishedOn != null }.sortedByDescending { it.finishedOn }

    /** Challenges that can be joined today, with the day each would start. */
    val offeredChallenges: List<Pair<ChallengeKind, String>>
        get() = ChallengeKind.entries.filter { it != ChallengeKind.COMEBACK }.mapNotNull { kind ->
            val start = ChallengeEngine.offer(kind, DayMath.today(), hijriOffset) ?: return@mapNotNull null
            // One of each at a time, and a seasonal one only once a season.
            if (challenges.any { it.kind == kind && (it.finishedOn == null || it.start == start) }) null else kind to start
        }

    val seasonalOffer: Pair<ChallengeKind, String>? get() = offeredChallenges.firstOrNull { it.first != ChallengeKind.FORTY }

    fun progress(challenge: ChallengeEnrollment): ChallengeEngine.Progress {
        val today = DayMath.today()
        val read = readingDays.filter { it.value.portions > 0 }.keys
        val kept = streak.graceDays + streak.madeUpDays + readingLog.excusedDays(today)
        return ChallengeEngine.progress(challenge, read, kept, today)
    }

    fun join(kind: ChallengeKind) {
        if (activeChallenges.any { it.kind == kind }) return
        val start = ChallengeEngine.offer(kind, DayMath.today(), hijriOffset) ?: return
        challenges = challenges + ChallengeEnrollment(kind = kind, start = start, joinedOn = DayMath.today())
        evaluateChallenges()
    }

    fun leave(challenge: ChallengeEnrollment) { challenges = challenges.filter { it.id != challenge.id } }

    /** Closes challenges that were completed, missed or ran out, and records each in the Journal. */
    fun evaluateChallenges() {
        if (readingLog.days.isEmpty()) return
        readingDays = readingLog.days
        val today = DayMath.today()
        var celebrate: ChallengeEnrollment? = null
        val updated = challenges.map { c ->
            if (c.finishedOn != null) return@map c
            val p = progress(c)
            if (!(p.isComplete || p.isBroken || p.isOver)) return@map c
            val answer = if (p.isComplete) "Completed: ${c.kind.length} of ${c.kind.length} days." else "Read ${p.read} of ${c.kind.length} days."
            readingLog.addJournal(JournalEntry(date = System.currentTimeMillis(), reference = c.kind.title,
                question = if (p.isComplete) "Challenge complete" else "Challenge ended", answer = answer), today)
            val done = c.copy(finishedOn = today, completed = p.isComplete)
            if (p.isComplete) celebrate = done
            done
        }
        if (updated == challenges) return
        challenges = updated
        journal = readingLog.journalEntries
        readingDays = readingLog.days
        celebrate?.let { challengeToCelebrate = it }
    }

    // Kahf Fridays

    val isFriday: Boolean get() = ChallengeEngine.isFriday(DayMath.today())
    val isKahfDoneToday: Boolean get() = DayMath.today() in kahfFridays
    val kahfAyatToday: Int get() = kahfAyat[DayMath.today()]?.size ?: 0
    val kahfRun: Int get() = ChallengeEngine.kahfRun(kahfFridays, DayMath.today())

    /** Called as the reader shows ayat of Al-Kahf. On a Friday, reading 100 of its 110 ayat counts. */
    fun noteKahf(ayat: Set<Int>) {
        if (!isFriday || isKahfDoneToday) return
        val today = DayMath.today()
        val seen = (kahfAyat[today].orEmpty().toSet() + ayat)
        if (seen.size == kahfAyat[today]?.size) return
        kahfAyat = mapOf(today to seen.sorted())   // only today's are kept
        if (seen.size >= ChallengeEngine.KAHF_AYAT_NEEDED) {
            kahfFridays = kahfFridays + today
            onReadingLogged()
        }
    }

    /** Gentle support card on Home once a 7-day streak is reached; "Not now" hides it for 30 days. */
    val shouldShowSupportCard: Boolean
        get() = !isPlus && !shouldOfferRamadanPlus && streak.best >= 7 && System.currentTimeMillis() > supportHiddenUntil

    fun finishReading(choice: AfterReading) {
        val portionRead = todayPortion
        if (isReadingExtra) {
            // Today's ayah stays for the day; the next extra reading brings a different one.
            store.recentInsightIds = store.recentInsightIds + extraInsightId
            extraInsightId = content.randomInsightId(store.recentInsightIds + currentInsightId) ?: extraInsightId
        }
        if (isReadingThrough) {
            val next = content.positionAfter(todayPortion)
            if (next == QuranPosition.START && khatmPosition != QuranPosition.START) khatmsCompleted += 1
            khatmPosition = next
        }
        store.markTodayCompleted()
        completedDays = store.completedDays
        if (!currentReadingLogged) logReading(portionRead.ayat.size, 0, ReadingSource.PORTION)
        currentReadingLogged = false
        refreshTodayReference()

        store.unlockUntil = if (mode == GateMode.GENTLE && choice == AfterReading.OPEN_APPS)
            store.unlockEnd(System.currentTimeMillis(), effectiveUnlockMinutes) else 0L
        applyPause("Reading finished")
        isShowingReader = false
    }

    /** Free: up to 30 minutes after reading. Plus: 1 h, 2 h, rest of day. */
    fun isPlusUnlock(minutes: Int) = minutes == FikrStore.REST_OF_DAY || minutes > 30
    val effectiveUnlockMinutes: Int get() = if (!isPlus && isPlusUnlock(unlockMinutes)) 30 else unlockMinutes

    // MARK: Breaks (Plus)

    fun takeBreak(untilMillis: Long) {
        store.unlockUntil = untilMillis
        applyPause("Break")
    }

    fun takeBreakHours(hours: Int) = takeBreak(System.currentTimeMillis() + hours * 3_600_000L)

    fun takeBreakUntilTomorrow() {
        val cal = Calendar.getInstance().apply {
            add(Calendar.DAY_OF_YEAR, 1); set(Calendar.HOUR_OF_DAY, 0); set(Calendar.MINUTE, 0); set(Calendar.SECOND, 0)
        }
        takeBreak(cal.timeInMillis - 60_000L)
    }

    fun endBreak() {
        store.unlockUntil = 0L
        applyPause("Resumed")
    }

    val openUntil: Long? get() = unlockUntil.takeIf { it > System.currentTimeMillis() }

    // MARK: Ramadan (Plus)

    val ramadanStatus: RamadanStatus get() = RamadanCalendar.status(hijriOffset = hijriOffset)

    val isRamadanModeActive: Boolean
        get() {
            if (!isPlus) return false
            return when (ramadanSetting) {
                RamadanModeSetting.ON -> true
                RamadanModeSetting.OFF -> false
                RamadanModeSetting.AUTOMATIC -> ramadanStatus.isRamadan
            }
        }

    val shouldOfferRamadanPlus: Boolean
        get() = !isPlus && ramadanSetting != RamadanModeSetting.OFF &&
            (ramadanStatus.isRamadan || (ramadanStatus.daysUntil ?: 999) <= 60)

    val isRamadanKhatmActive: Boolean get() = isRamadanModeActive && ramadanKhatm
    val isReadingThrough: Boolean get() = readingPlan == ReadingPlan.KHATM || isRamadanKhatmActive

    val ramadanGoalSummary: String
        get() {
            val day = ramadanStatus.day ?: return "Reading one juz a day completes the Quran in 30 days."
            val goal = minOf(30, day)
            val done = currentJuz - 1
            return when {
                done >= goal -> "Ahead of schedule — MashaAllah. Today's goal: Juz $goal."
                currentJuz == goal -> "On track. Today's goal: finish Juz $goal."
                else -> "Today's goal is Juz $goal. You're ${goal - currentJuz} juz behind — every ayah counts, no pressure."
            }
        }

    fun startRamadanKhatm() {
        ramadanKhatm = true
        khatmPosition = QuranPosition.START
    }

    // MARK: Prayer

    val todaysPrayers: List<PrayerTime> get() = PrayerCalculator.times(System.currentTimeMillis(), prayerSettings)
    val nextPrayer: PrayerTime? get() = PrayerCalculator.next(System.currentTimeMillis(), prayerSettings)

    fun updatePrayerSettings(transform: (PrayerSettings) -> PrayerSettings) { prayerSettings = transform(prayerSettings) }

    fun markPrayed() {
        store.activePrayerWindow()?.let { store.markPrayed(it) }
        applyPause("I've prayed (in app)")
    }

    // MARK: Pause state & monitor

    fun applyPause(reason: String) {
        val state = PauseEngine.state(store)
        store.recordEvent("$reason → ${state.summary}")
        refreshPauseState()
    }

    fun refreshPauseState() {
        pauseState = PauseEngine.state(store)
        activePrayer = store.activePrayerWindow()?.salah
        unlockUntil = store.unlockUntil
    }

    /** Called whenever the app comes to the front: self-heal everything. */
    fun onResume() {
        rolloverDailyAyah()
        refreshStreak()
        evaluateChallenges()
        PrayerCalculator.refreshWindows(store)
        refreshTodayReference()
        refreshPauseState()
        permissionsVersion++
        ensureMonitor()
        rescheduleReminders()
        com.fikrapp.app.ramadan.RamadanNotification.update(context, this)
    }

    fun completeOnboarding() {
        isOnboarded = true
        PrayerCalculator.refreshWindows(store)
        applyPause("Onboarding finished")
        ensureMonitor()
        rescheduleReminders()
    }

    val hasUsageAccess: Boolean
        get() {
            val ops = context.getSystemService(Context.APP_OPS_SERVICE) as AppOpsManager
            val mode = if (Build.VERSION.SDK_INT >= 29) {
                ops.unsafeCheckOpNoThrow(AppOpsManager.OPSTR_GET_USAGE_STATS, Process.myUid(), context.packageName)
            } else {
                @Suppress("DEPRECATION")
                ops.checkOpNoThrow(AppOpsManager.OPSTR_GET_USAGE_STATS, Process.myUid(), context.packageName)
            }
            return mode == AppOpsManager.MODE_ALLOWED
        }

    val canDrawOverlays: Boolean get() = Settings.canDrawOverlays(context)
    val isPausingReady: Boolean get() = hasUsageAccess && canDrawOverlays

    /** Starts the background monitor when everything it needs is in place. */
    fun ensureMonitor() {
        if (isOnboarded && blockedPackages.isNotEmpty() && isPausingReady) {
            runCatching { ContextCompat.startForegroundService(context, android.content.Intent(context, AppMonitorService::class.java)) }
        }
    }

    companion object {
        /** Free reading in a surah counts toward the streak after this many ayat (and 30 s). */
        const val MINIMUM_SURAH_AYAT = 5
        const val MINIMUM_SURAH_SECONDS = 30
    }

    private fun updateWidget() {
        scope.launch { runCatching { FikrWidget.refresh(context) } }
    }
}
