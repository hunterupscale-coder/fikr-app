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
import com.fikrapp.app.data.FikrStore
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
        private set

    init {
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
                ReadingPlan.DAILY -> content.insightPortion(currentInsightId) ?: content.dailyPortion()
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

    fun finishReading(choice: AfterReading) {
        if (readingPlan == ReadingPlan.DAILY && !isRamadanModeActive) {
            store.recentInsightIds = store.recentInsightIds + currentInsightId
            currentInsightId = content.randomInsightId(store.recentInsightIds) ?: currentInsightId
        }
        if (isReadingThrough) {
            val next = content.positionAfter(todayPortion)
            if (next == QuranPosition.START && khatmPosition != QuranPosition.START) khatmsCompleted += 1
            khatmPosition = next
        }
        store.markTodayCompleted()
        completedDays = store.completedDays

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
        PrayerCalculator.refreshWindows(store)
        refreshTodayReference()
        refreshPauseState()
        permissionsVersion++
        ensureMonitor()
    }

    fun completeOnboarding() {
        isOnboarded = true
        PrayerCalculator.refreshWindows(store)
        applyPause("Onboarding finished")
        ensureMonitor()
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

    private fun updateWidget() {
        scope.launch { runCatching { FikrWidget.refresh(context) } }
    }
}
