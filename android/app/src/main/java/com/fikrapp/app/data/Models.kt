package com.fikrapp.app.data

import kotlinx.serialization.Serializable

@Serializable
data class Surah(
    val number: Int,
    val name: String,
    val englishName: String,
    val arabicName: String,
    val ayahCount: Int,
    val revelation: String,
) {
    /** Every surah except Al-Fatiha (where it is ayah 1) and At-Tawbah opens with the basmala. */
    val opensWithBasmala: Boolean get() = number != 1 && number != 9
}

data class Ayah(
    val surah: Int,
    val number: Int,
    /** Arabic for display (the basmala prefix of ayah 1 is shown separately as a heading). */
    val arabic: String,
    val translation: String,
    val translationIsRtl: Boolean,
) {
    val key: String get() = "$surah:$number"
}

@Serializable
data class AyahInsight(
    val id: String,
    val surah: Int,
    val from: Int,
    val to: Int,
    val reason: String? = null,
    val context: String? = null,
    val meaning: String = "",
    val takeaway: String,
    val question: String,
    val sources: List<String> = emptyList(),
)

data class Portion(
    val surah: Surah,
    val ayat: List<Ayah>,
    val reflection: String,
    val insight: AyahInsight? = null,
) {
    val showBasmala: Boolean get() = surah.opensWithBasmala && ayat.firstOrNull()?.number == 1

    /** e.g. "Al-Asr 103:1–3" or "Ar-Ra'd 13:28" */
    val reference: String
        get() {
            val first = ayat.firstOrNull()?.number ?: return surah.name
            val last = ayat.last().number
            val range = if (first == last) "$first" else "$first–$last"
            return "${surah.name} ${surah.number}:$range"
        }

    /** Rough minimum reading time, counted only while the reader is on screen. */
    val minimumReadSeconds: Int
        get() {
            var words = ayat.sumOf { it.translation.split(" ").size }
            insight?.let { words += it.takeaway.split(" ").size }
            return (words / 4).coerceIn(12, 75)
        }
}

@Serializable
data class TranslationInfo(
    val code: String,
    val language: String,
    val nativeName: String,
    val translator: String,
    val file: String,
    val rtl: Boolean,
)

@Serializable
data class QuranPosition(val surah: Int, val ayah: Int) {
    companion object { val START = QuranPosition(1, 1) }
}

enum class GateMode(val title: String, val summary: String) {
    GENTLE("Gentle", "A pause with an ayah every time you open a chosen app. Continue whenever you are ready."),
    FIRM("Firm", "Apps stay paused until you have read and reflected on today's portion."),
}

enum class ReadingPlan(val title: String, val summary: String) {
    DAILY("An ayah for you", "A different ayah each pause, with what's in it for you today."),
    KHATM("Read the whole Quran", "Continue through the Quran in order, a few ayat at every pause, until you complete a khatm."),
}

enum class RamadanModeSetting(val title: String) { AUTOMATIC("Automatic"), ON("Always on"), OFF("Off") }

@Serializable
enum class Salah(val title: String) {
    FAJR("Fajr"), DHUHR("Dhuhr"), ASR("Asr"), MAGHRIB("Maghrib"), ISHA("Isha")
}

@Serializable
data class PrayerSettings(
    /** On by default: apps pause at each prayer time once a location is set. */
    val isEnabled: Boolean = true,
    val latitude: Double? = null,
    val longitude: Double? = null,
    /** Adhan CalculationMethod name. */
    val method: String = "MUSLIM_WORLD_LEAGUE",
    val hanafiAsr: Boolean = false,
    val windowMinutes: Int = 20,
    val prayers: Set<Salah> = Salah.entries.toSet(),
) {
    val hasLocation: Boolean get() = latitude != null && longitude != null
}

@Serializable
data class PrayerWindow(val salah: Salah, val start: Long, val end: Long) {
    val dayKey: String get() = DayKey.of(start)
}

@Serializable
data class WidgetSnapshot(
    val reference: String,
    val arabic: String,
    val translation: String,
    val takeaway: String? = null,
)
