package com.fikrapp.app.data

import android.icu.util.IslamicCalendar
import android.icu.util.Calendar as IcuCalendar
import java.util.Calendar

/** Where we are relative to Ramadan, from the Umm al-Qura Hijri calendar (±2 days for moon sighting). */
data class RamadanStatus(val day: Int?, val daysUntil: Int?, val startMillis: Long?) {
    val isRamadan: Boolean get() = day != null
    val isLastTenNights: Boolean get() = (day ?: 0) >= 21
}

object RamadanCalendar {
    fun status(now: Long = System.currentTimeMillis(), hijriOffset: Int = 0): RamadanStatus {
        val shifted = now + hijriOffset * 86_400_000L
        val hijri = IslamicCalendar().apply {
            calculationType = IslamicCalendar.CalculationType.ISLAMIC_UMALQURA
            timeInMillis = shifted
        }
        val year = hijri.get(IcuCalendar.YEAR)
        val month = hijri.get(IcuCalendar.MONTH)  // 0-based: RAMADAN = 8
        val day = hijri.get(IcuCalendar.DAY_OF_MONTH)

        val start = IslamicCalendar().apply {
            calculationType = IslamicCalendar.CalculationType.ISLAMIC_UMALQURA
            clear()
            set(if (month > IslamicCalendar.RAMADAN) year + 1 else year, IslamicCalendar.RAMADAN, 1)
        }.timeInMillis - hijriOffset * 86_400_000L

        if (month == IslamicCalendar.RAMADAN) return RamadanStatus(day, null, start)
        val days = ((startOfDay(start) - startOfDay(now)) / 86_400_000L).toInt()
        return RamadanStatus(null, days, start)
    }

    private fun startOfDay(millis: Long): Long = Calendar.getInstance().apply {
        timeInMillis = millis; set(Calendar.HOUR_OF_DAY, 0); set(Calendar.MINUTE, 0); set(Calendar.SECOND, 0); set(Calendar.MILLISECOND, 0)
    }.timeInMillis
}
