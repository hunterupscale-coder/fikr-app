package com.fikrapp.app.data

import android.content.Context
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.Json
import java.util.Calendar
import java.util.Locale
import kotlin.math.abs

/**
 * The full Quran, bundled and offline — the same files as the iOS app (ios/Fikr/Resources/Quran):
 * Arabic: Tanzil Uthmani text (verbatim, CC BY 3.0); translations per translations.json.
 */
class QuranContent(private val context: Context) {

    companion object {
        const val BASMALA = "بِسْمِ ٱللَّهِ ٱلرَّحْمَٰنِ ٱلرَّحِيمِ"
        private val json = Json { ignoreUnknownKeys = true }
    }

    @Serializable private data class CuratedPortion(val surah: Int, val from: Int, val to: Int, val reflection: String)
    @Serializable private data class Reflections(
        val welcome: CuratedPortion,
        val daily: List<CuratedPortion>,
        val khatmPrompts: List<String>,
        val ramadan: List<CuratedPortion>,
    )
    @Serializable private data class InsightFile(val insights: List<AyahInsight>)
    @Serializable private data class JuzStart(val juz: Int, val surah: Int, val ayah: Int)

    val surahs: List<Surah> = json.decodeFromString(asset("surahs.json"))
    private val reflections: Reflections = json.decodeFromString(asset("daily_reflections.json"))
    val insights: List<AyahInsight> = json.decodeFromString<InsightFile>(asset("ayah_insights.json")).insights
    val juzStarts: List<QuranPosition> =
        json.decodeFromString<List<JuzStart>>(asset("juz.json")).map { QuranPosition(it.surah, it.ayah) }
    private val arabic: Map<Int, List<String>> = loadVerses("quran-uthmani.txt")
    val translations: List<TranslationInfo> = json.decodeFromString(asset("translations.json"))

    var translation: TranslationInfo
        private set
    private var translated: Map<Int, List<String>>

    init {
        val saved = FikrStore(context).translationCode
        val device = Locale.getDefault().language.lowercase()
        translation = translations.firstOrNull { it.code == saved }
            ?: translations.firstOrNull { it.code == device }
            ?: translations.first()
        translated = loadVerses("${translation.file}.txt")
        check(surahs.size == 114 && arabic.size == 114 && translated.size == 114 && juzStarts.size == 30) {
            "Quran content incomplete"
        }
    }

    fun setTranslation(code: String) {
        if (code == translation.code) return
        val info = translations.firstOrNull { it.code == code } ?: return
        val verses = loadVerses("${info.file}.txt")
        if (verses.size != 114) return
        translated = verses
        translation = info
        FikrStore(context).translationCode = code
    }

    // MARK: Lookup

    fun surah(number: Int): Surah = surahs[number.coerceIn(1, 114) - 1]

    fun ayah(surah: Int, number: Int): Ayah {
        var text = arabic[surah]?.getOrNull(number - 1).orEmpty()
        if (number == 1 && surah(surah).opensWithBasmala) {
            // Tanzil prefixes the basmala to ayah 1; show it as a heading instead (display only).
            val words = text.split(" ").filter { it.isNotEmpty() }
            if (words.size > 4) text = words.drop(4).joinToString(" ")
        }
        return Ayah(surah, number, text, translated[surah]?.getOrNull(number - 1).orEmpty(), translation.rtl)
    }

    fun ayat(surah: Int, from: Int, to: Int): List<Ayah> {
        val count = surah(surah).ayahCount
        val lower = from.coerceIn(1, count)
        val upper = to.coerceIn(lower, count)
        return (lower..upper).map { ayah(surah, it) }
    }

    // MARK: Portions

    val welcome: Portion get() = portion(reflections.welcome)

    fun dailyPortion(timeMillis: Long = System.currentTimeMillis()): Portion =
        portion(reflections.daily[dayIndex(timeMillis) % reflections.daily.size])

    fun randomInsightId(excluding: List<String>): String? {
        val fresh = insights.filter { it.id !in excluding }
        return (fresh.ifEmpty { insights }).randomOrNull()?.id
    }

    fun insightPortion(id: String): Portion? {
        val insight = insights.firstOrNull { it.id == id } ?: return null
        return Portion(surah(insight.surah), ayat(insight.surah, insight.from, insight.to), insight.question, insight)
    }

    fun ramadanPortion(day: Int): Portion = portion(reflections.ramadan[(day - 1).coerceAtLeast(0) % reflections.ramadan.size])

    fun juzContaining(position: QuranPosition): Int {
        val index = juzStarts.indexOfLast { it.surah < position.surah || (it.surah == position.surah && it.ayah <= position.ayah) }
        return index.coerceAtLeast(0) + 1
    }

    /** Next portion of a read-through, never crossing into the next surah. */
    fun khatmPortion(position: QuranPosition, size: Int): Portion {
        val s = surah(position.surah)
        val from = position.ayah.coerceIn(1, s.ayahCount)
        val to = minOf(s.ayahCount, from + size.coerceAtLeast(1) - 1)
        val prompts = reflections.khatmPrompts
        return Portion(s, ayat(s.number, from, to), prompts[(position.surah * 31 + from) % prompts.size])
    }

    fun positionAfter(portion: Portion): QuranPosition {
        val last = portion.ayat.lastOrNull()?.number ?: return QuranPosition.START
        if (last < portion.surah.ayahCount) return QuranPosition(portion.surah.number, last + 1)
        return if (portion.surah.number >= 114) QuranPosition.START else QuranPosition(portion.surah.number + 1, 1)
    }

    fun progress(position: QuranPosition): Double {
        val before = surahs.take(position.surah - 1).sumOf { it.ayahCount } + (position.ayah - 1)
        return before / 6236.0
    }

    private fun portion(c: CuratedPortion) = Portion(
        surah(c.surah), ayat(c.surah, c.from, c.to), c.reflection,
        insights.firstOrNull { it.surah == c.surah && it.from == c.from && it.to == c.to },
    )

    // MARK: Loading

    private fun asset(name: String): String = context.assets.open(name).bufferedReader(Charsets.UTF_8).use { it.readText() }

    /** Parses "sura|aya|text" lines, skipping blank lines and "#" comments (Tanzil's licence block). */
    private fun loadVerses(name: String): Map<Int, List<String>> {
        val result = HashMap<Int, MutableList<String>>()
        context.assets.open(name).bufferedReader(Charsets.UTF_8).useLines { lines ->
            lines.forEach { line ->
                if (line.isEmpty() || line.startsWith("#")) return@forEach
                val parts = line.split("|", limit = 3)
                if (parts.size != 3) return@forEach
                val s = parts[0].toIntOrNull() ?: return@forEach
                result.getOrPut(s) { mutableListOf() }.add(parts[2])
            }
        }
        return result
    }

    private fun dayIndex(timeMillis: Long): Int {
        val ref = Calendar.getInstance().apply { set(2026, Calendar.JANUARY, 1, 0, 0, 0); set(Calendar.MILLISECOND, 0) }
        return abs(((timeMillis - ref.timeInMillis) / 86_400_000L).toInt())
    }
}
