package com.fikrapp.app.ui.screens

import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.KeyboardArrowRight
import androidx.compose.material.icons.filled.Settings
import androidx.compose.material.icons.automirrored.filled.MenuBook
import androidx.compose.material.icons.outlined.Book
import androidx.compose.material.icons.outlined.Flag
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.LinearProgressIndicator
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableLongStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.navigation.NavController
import com.fikrapp.app.FikrModel
import com.fikrapp.app.data.DayMath
import com.fikrapp.app.data.ReadingPlan
import com.fikrapp.app.data.Salah
import com.fikrapp.app.ui.Routes
import com.fikrapp.app.ui.theme.DawnMark
import com.fikrapp.app.ui.theme.Eyebrow
import com.fikrapp.app.ui.theme.FikrCard
import com.fikrapp.app.ui.theme.FikrColors
import com.fikrapp.app.ui.theme.FikrType
import com.fikrapp.app.ui.theme.PrimaryButton
import kotlinx.coroutines.delay
import java.text.DateFormat
import java.util.Date

private fun timeOf(millis: Long): String = DateFormat.getTimeInstance(DateFormat.SHORT).format(Date(millis))

@Composable
fun HomeScreen(model: FikrModel, nav: NavController) {
    Column(
        Modifier.fillMaxSize().background(FikrColors.parchment).statusBarsPadding().navigationBarsPadding()
            .verticalScroll(rememberScrollState()).padding(horizontal = 24.dp, vertical = 16.dp),
        verticalArrangement = Arrangement.spacedBy(20.dp),
    ) {
        Row(verticalAlignment = Alignment.CenterVertically) {
            Column(Modifier.weight(1f)) {
                Text("As-salamu alaykum", style = FikrType.ui(14), color = FikrColors.inkSecondary)
                Text(longDay(DayMath.today()), style = FikrType.serif(28), color = FikrColors.ink)
                Text(hijriDate(model.hijriOffset), style = FikrType.ui(14), color = FikrColors.inkSecondary)
            }
            IconButton(onClick = { nav.navigate(Routes.SETTINGS) }) {
                Icon(Icons.Filled.Settings, contentDescription = "Settings", tint = FikrColors.ink)
            }
            DawnMark(size = 44.dp, showReflections = false)
        }

        if (!model.isPausingReady || model.blockedPackages.isEmpty()) SetupWarning(model, nav)
        if (model.shouldWelcomeBack) WelcomeBackCard(model)
        RamadanCard(model, nav)
        TodayCard(model)
        KahfCard(model, nav)
        StreakCard(model)
        SupportCard(model) { nav.navigate(Routes.PAYWALL) }
        ChallengeCard(model, nav)
        PrayerCard(model, nav)
        if (model.readingPlan == ReadingPlan.KHATM && !model.isRamadanKhatmActive) KhatmProgress(model)
        model.lastSurahPosition?.let { position ->
            val surah = model.content.surah(position.surah)
            LinkRow("Continue ${surah.name}", "${surah.number}:${position.ayah} · where you stopped", Icons.AutoMirrored.Filled.MenuBook) {
                nav.navigate(Routes.surah(position.surah, position.ayah))
            }
        }
        QuranLink(nav)
        LinkRow("Challenges", challengesSubtitle(model), Icons.Outlined.Flag) { nav.navigate(Routes.CHALLENGES) }
        LinkRow(
            "Journal",
            if (model.journal.isEmpty()) "Your reflections, kept on this phone"
            else "${model.journal.size} reflection${if (model.journal.size == 1) "" else "s"} · only on this phone",
            Icons.Outlined.Book,
        ) { nav.navigate(Routes.JOURNAL) }
        PausingStatus(model)
    }
}

private fun challengesSubtitle(model: FikrModel): String {
    val done = model.finishedChallenges.count { it.completed }
    return when {
        model.activeChallenges.isNotEmpty() -> "${model.activeChallenges.size} running · Kahf Fridays"
        done > 0 -> "$done completed · start another"
        else -> "40 days, Kahf Fridays and seasonal ones"
    }
}

/** Today's Hijri (Umm al-Qura) date, with the user's moon-sighting adjustment. */
private fun hijriDate(offset: Int): String = runCatching {
    val date = java.time.LocalDate.now().plusDays(offset.toLong())
    java.time.chrono.HijrahDate.from(date).format(
        java.time.format.DateTimeFormatter.ofLocalizedDate(java.time.format.FormatStyle.LONG)
            .withChronology(java.time.chrono.HijrahChronology.INSTANCE).withLocale(java.util.Locale.getDefault())
    )
}.getOrDefault("")

@Composable
private fun SetupWarning(model: FikrModel, nav: NavController) {
    FikrCard(background = FikrColors.card, border = FikrColors.amber) {
        Eyebrow("Pausing is off", FikrColors.amberText)
        Text(
            when {
                model.blockedPackages.isEmpty() -> "Choose the apps Fikr should pause."
                else -> "Fikr needs Usage access and Display over other apps to pause your apps."
            },
            style = FikrType.ui(15), color = FikrColors.ink,
        )
        TextButton(onClick = { nav.navigate(Routes.SETTINGS) }) { Text("Fix in Settings", style = FikrType.ui(15, semibold = true), color = FikrColors.sage) }
    }
}

@Composable
private fun TodayCard(model: FikrModel) {
    val portion = model.todayPortion
    val extra = model.isReadingExtra
    Column(
        Modifier.fillMaxWidth().background(FikrColors.heroCard, RoundedCornerShape(24.dp)).padding(24.dp),
        verticalArrangement = Arrangement.spacedBy(14.dp),
    ) {
        Eyebrow(if (extra) "Today's ayah ✓ · another for you" else "Today's ayah · ${portion.reference}", FikrColors.gold)
        Text(portion.ayat.firstOrNull()?.arabic.orEmpty(), style = FikrType.quran(24), color = FikrColors.heroText,
            textAlign = TextAlign.End, maxLines = 3, modifier = Modifier.fillMaxWidth())
        Text(
            when {
                extra -> "${portion.reference} · whenever you like"
                model.isReadingThrough -> "Next in your read-through · ${portion.ayat.size} ayat"
                else -> "About a minute · the ayah and what's in it for you"
            },
            style = FikrType.ui(15), color = FikrColors.creamSecondary,
        )
        Button(
            onClick = { model.isShowingReader = true },
            modifier = Modifier.fillMaxWidth().heightIn(min = 48.dp),
            colors = ButtonDefaults.buttonColors(containerColor = FikrColors.heroText, contentColor = androidx.compose.ui.graphics.Color(0xFF1F2A2E)),
        ) {
            Text(if (extra) "Read another" else if (model.isTodayCompleted) "Read again" else "Read now", style = FikrType.ui(16, semibold = true))
        }
    }
}

@Composable
private fun PrayerCard(model: FikrModel, nav: NavController) {
    FikrCard {
        val active = model.activePrayer
        val next = if (model.prayerSettings.isEnabled) model.nextPrayer else null
        when {
            active != null -> {
                Eyebrow("Prayer pause", FikrColors.amberText)
                Text("It's time for ${active.title}.", style = FikrType.serif(24), color = FikrColors.ink)
                Text("Your apps are paused until you've prayed.", style = FikrType.ui(14), color = FikrColors.inkSecondary)
                PrimaryButton("I've prayed") { model.markPrayed() }
            }
            next != null -> {
                Eyebrow("Next prayer")
                Row(verticalAlignment = Alignment.CenterVertically) {
                    Text(next.salah.title, style = FikrType.serif(24), color = FikrColors.ink, modifier = Modifier.weight(1f))
                    Text(timeOf(next.time), style = FikrType.ui(17, semibold = true), color = FikrColors.ink)
                }
                Text("Apps pause for ${model.prayerSettings.windowMinutes} minutes at each prayer time.",
                    style = FikrType.ui(13), color = FikrColors.inkSecondary)
            }
            else -> {
                Eyebrow("Prayer times")
                Text("Pause apps when it's time to pray.", style = FikrType.ui(16, semibold = true), color = FikrColors.ink)
                TextButton(onClick = { nav.navigate(Routes.PRAYER) }) { Text("Set up", style = FikrType.ui(15, semibold = true), color = FikrColors.sage) }
            }
        }
    }
}

@Composable
private fun KhatmProgress(model: FikrModel) {
    Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
        Eyebrow("Your khatm")
        LinearProgressIndicator(progress = { model.khatmProgress.toFloat() }, modifier = Modifier.fillMaxWidth(), color = FikrColors.amber, trackColor = FikrColors.line)
        Text("${(model.khatmProgress * 100).toInt()}% of the Quran · continuing at ${model.todayPortion.reference}",
            style = FikrType.ui(13), color = FikrColors.inkSecondary)
    }
}

@Composable
private fun QuranLink(nav: NavController) {
    FikrCard(Modifier.clickable { nav.navigate(Routes.QURAN) }) {
        Row(verticalAlignment = Alignment.CenterVertically) {
            Column(Modifier.weight(1f)) {
                Text("Read the Quran", style = FikrType.ui(16, semibold = true), color = FikrColors.ink)
                Text("All 114 surahs · always free", style = FikrType.ui(13), color = FikrColors.inkSecondary)
            }
            Icon(Icons.AutoMirrored.Filled.KeyboardArrowRight, contentDescription = null, tint = FikrColors.inkSecondary)
        }
    }
}

@Composable
private fun PausingStatus(model: FikrModel) {
    Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
        Eyebrow("Pausing · ${model.mode.title} mode")
        Text(model.pauseState.summary, style = FikrType.ui(16, semibold = true), color = FikrColors.ink)
        Text(model.mode.summary, style = FikrType.ui(15), color = FikrColors.inkSecondary)
    }
}

/** Ramadan: day, iftar/suhoor countdown, juz goal — or an invitation without Plus, or a countdown before. */
@Composable
private fun RamadanCard(model: FikrModel, nav: NavController) {
    val status = model.ramadanStatus
    when {
        model.isRamadanModeActive -> Column(
            Modifier.fillMaxWidth().background(FikrColors.midnight, RoundedCornerShape(24.dp)).padding(22.dp),
            verticalArrangement = Arrangement.spacedBy(12.dp),
        ) {
            Eyebrow(status.day?.let { "Ramadan Mubarak · Day $it of 30" } ?: "Ramadan mode", FikrColors.gold)
            if (status.isLastTenNights) Text("The last ten nights — seek Laylat al-Qadr.", style = FikrType.serif(20), color = FikrColors.cream)
            FastingTimes(model, nav)
            if (model.isRamadanKhatmActive) {
                Row {
                    Text("Ramadan khatm", style = FikrType.ui(15, semibold = true), color = FikrColors.cream, modifier = Modifier.weight(1f))
                    Text("Juz ${model.currentJuz} of 30", style = FikrType.ui(14), color = FikrColors.cream)
                }
                LinearProgressIndicator(progress = { model.khatmProgress.toFloat() }, modifier = Modifier.fillMaxWidth(), color = FikrColors.gold, trackColor = FikrColors.nightLine)
                Text(model.ramadanGoalSummary, style = FikrType.ui(13), color = FikrColors.creamSecondary)
                if (model.khatmsCompleted > 0) Text("Khatm completed ${model.khatmsCompleted}× — MashaAllah.", style = FikrType.ui(13, semibold = true), color = FikrColors.gold)
            }
        }
        model.shouldOfferRamadanPlus -> Column(
            Modifier.fillMaxWidth().background(FikrColors.midnight, RoundedCornerShape(24.dp)).padding(20.dp),
            verticalArrangement = Arrangement.spacedBy(10.dp),
        ) {
            Eyebrow(if (status.isRamadan) "Ramadan Mubarak · Day ${status.day}" else "Ramadan in ${status.daysUntil} days", FikrColors.gold)
            Text("Ramadan mode: a 30-day khatm with a juz a day, iftar and suhoor times, and the last ten nights.",
                style = FikrType.ui(15), color = FikrColors.cream)
            Button(
                onClick = { nav.navigate(Routes.PAYWALL) }, modifier = Modifier.fillMaxWidth().heightIn(min = 44.dp),
                colors = ButtonDefaults.buttonColors(containerColor = FikrColors.gold, contentColor = FikrColors.midnight),
            ) { Text("Unlock with Fikr Plus", style = FikrType.ui(15, semibold = true)) }
        }
        (status.daysUntil ?: 999) <= 60 && model.ramadanSetting != com.fikrapp.app.data.RamadanModeSetting.OFF -> FikrCard {
            Eyebrow(if ((status.daysUntil ?: 0) <= 1) "Ramadan begins tomorrow, in sha Allah" else "Ramadan in ${status.daysUntil} days")
            Text("Get ready for a Ramadan khatm: one juz a day, a few ayat at every pause.", style = FikrType.ui(15), color = FikrColors.ink)
        }
    }
}

@Composable
private fun FastingTimes(model: FikrModel, nav: NavController) {
    if (!model.prayerSettings.hasLocation) {
        TextButton(onClick = { nav.navigate(Routes.PRAYER) }) {
            Text("Set your location to see iftar and suhoor times", style = FikrType.ui(14, semibold = true), color = FikrColors.gold)
        }
        return
    }
    var now by remember { mutableLongStateOf(System.currentTimeMillis()) }
    LaunchedEffect(Unit) { while (true) { delay(60_000); now = System.currentTimeMillis() } }
    val today = com.fikrapp.app.prayer.PrayerCalculator.times(now, model.prayerSettings)
    val fajr = today.firstOrNull { it.salah == Salah.FAJR }?.time ?: return
    val maghrib = today.firstOrNull { it.salah == Salah.MAGHRIB }?.time ?: return
    val (label, time) = when {
        now < fajr -> "Suhoor ends (Fajr)" to fajr
        now < maghrib -> "Iftar (Maghrib)" to maghrib
        else -> "Suhoor ends tomorrow" to (com.fikrapp.app.prayer.PrayerCalculator.times(now + 86_400_000L, model.prayerSettings)
            .firstOrNull { it.salah == Salah.FAJR }?.time ?: return)
    }
    val minutes = ((time - now) / 60_000).coerceAtLeast(0)
    Row {
        Text(label, style = FikrType.ui(15), color = FikrColors.cream, modifier = Modifier.weight(1f))
        Text(timeOf(time), style = FikrType.ui(17, semibold = true), color = FikrColors.cream)
    }
    Text("in " + if (minutes >= 60) "${minutes / 60}h ${minutes % 60}m" else "${minutes}m", style = FikrType.ui(13), color = FikrColors.creamSecondary)
}
