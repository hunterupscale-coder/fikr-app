package com.fikrapp.app.prayer

import com.batoulapps.adhan2.CalculationMethod
import com.batoulapps.adhan2.Coordinates
import com.batoulapps.adhan2.HighLatitudeRule
import com.batoulapps.adhan2.Madhab
import com.batoulapps.adhan2.PrayerTimes
import com.batoulapps.adhan2.data.DateComponents
import com.fikrapp.app.data.FikrStore
import com.fikrapp.app.data.PrayerSettings
import com.fikrapp.app.data.PrayerWindow
import com.fikrapp.app.data.Salah
import java.util.Calendar

data class PrayerTime(val salah: Salah, val time: Long)

/** Prayer times calculated on the phone with Adhan (MIT). No network, no server. */
object PrayerCalculator {
    val methods: List<Pair<String, String>> = listOf(
        "MUSLIM_WORLD_LEAGUE" to "Muslim World League",
        "NORTH_AMERICA" to "ISNA (North America)",
        "MOON_SIGHTING_COMMITTEE" to "Moonsighting Committee",
        "EGYPTIAN" to "Egyptian General Authority",
        "KARACHI" to "University of Islamic Sciences, Karachi",
        "UMM_AL_QURA" to "Umm al-Qura, Makkah",
        "DUBAI" to "Dubai",
        "KUWAIT" to "Kuwait",
        "QATAR" to "Qatar",
        "SINGAPORE" to "Singapore",
        "TURKEY" to "Diyanet (Turkey)",
    )

    fun times(dayMillis: Long, settings: PrayerSettings): List<PrayerTime> {
        val lat = settings.latitude ?: return emptyList()
        val lon = settings.longitude ?: return emptyList()
        return runCatching {
            val coordinates = Coordinates(lat, lon)
            val method = runCatching { CalculationMethod.valueOf(settings.method) }.getOrDefault(CalculationMethod.MUSLIM_WORLD_LEAGUE)
            val params = method.parameters.copy(
                madhab = if (settings.hanafiAsr) Madhab.HANAFI else Madhab.SHAFI,
                highLatitudeRule = HighLatitudeRule.recommendedFor(coordinates),
            )
            val cal = Calendar.getInstance().apply { timeInMillis = dayMillis }
            val date = DateComponents(cal.get(Calendar.YEAR), cal.get(Calendar.MONTH) + 1, cal.get(Calendar.DAY_OF_MONTH))
            val t = PrayerTimes(coordinates, date, params)
            listOf(
                PrayerTime(Salah.FAJR, t.fajr.toEpochMilliseconds()),
                PrayerTime(Salah.DHUHR, t.dhuhr.toEpochMilliseconds()),
                PrayerTime(Salah.ASR, t.asr.toEpochMilliseconds()),
                PrayerTime(Salah.MAGHRIB, t.maghrib.toEpochMilliseconds()),
                PrayerTime(Salah.ISHA, t.isha.toEpochMilliseconds()),
            )
        }.getOrDefault(emptyList())
    }

    fun next(now: Long, settings: PrayerSettings): PrayerTime? =
        times(now, settings).firstOrNull { it.time > now } ?: times(now + 86_400_000L, settings).firstOrNull()

    /** Recomputes today's and tomorrow's prayer windows and stores them for the monitor service. */
    fun refreshWindows(store: FikrStore, now: Long = System.currentTimeMillis()) {
        val settings = store.prayerSettings
        if (!settings.isEnabled || !settings.hasLocation) {
            store.prayerWindows = emptyList()
            return
        }
        val length = settings.windowMinutes.coerceAtLeast(5) * 60_000L
        val windows = (0..1).flatMap { offset ->
            times(now + offset * 86_400_000L, settings)
                .filter { it.salah in settings.prayers }
                .map { PrayerWindow(it.salah, it.time, it.time + length) }
        }
        store.prayerWindows = windows.filter { it.end > now }.sortedBy { it.start }
    }
}
