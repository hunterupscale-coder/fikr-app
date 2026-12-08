package com.fikrapp.app.ui.screens

import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.spring
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ExperimentalLayoutApi
import androidx.compose.foundation.layout.FlowRow
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.systemBarsPadding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.CheckCircle
import androidx.compose.material.icons.filled.Close
import androidx.compose.material.icons.filled.RadioButtonUnchecked
import androidx.compose.material.icons.filled.Verified
import androidx.compose.material.icons.filled.WbSunny
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.scale
import androidx.compose.ui.hapticfeedback.HapticFeedbackType
import androidx.compose.ui.platform.LocalHapticFeedback
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.navigation.NavController
import com.fikrapp.app.FikrModel
import com.fikrapp.app.data.ChallengeEngine
import com.fikrapp.app.data.ChallengeEnrollment
import com.fikrapp.app.data.DayMath
import com.fikrapp.app.ui.Routes
import com.fikrapp.app.ui.theme.Eyebrow
import com.fikrapp.app.ui.theme.FikrCard
import com.fikrapp.app.ui.theme.FikrColors
import com.fikrapp.app.ui.theme.FikrType
import com.fikrapp.app.ui.theme.PrimaryButton
import com.fikrapp.app.ui.theme.Surface

/** One dot per day of a challenge. */
@OptIn(ExperimentalLayoutApi::class)
@Composable
fun ChallengeDots(progress: ChallengeEngine.Progress, onNight: Boolean = false) {
    val size = if (progress.days.size > 12) 14.dp else 22.dp
    val empty = if (onNight) FikrColors.cream.copy(alpha = 0.25f) else FikrColors.line
    val filled = if (onNight) FikrColors.gold else FikrColors.sage
    FlowRow(
        horizontalArrangement = Arrangement.spacedBy(8.dp, if (onNight) Alignment.CenterHorizontally else Alignment.Start),
        verticalArrangement = Arrangement.spacedBy(8.dp),
        maxItemsInEachRow = minOf(progress.days.size, 10),
        modifier = Modifier.clearAndSetSemantics { contentDescription = "${progress.counted} of ${progress.days.size} days" },
    ) {
        progress.days.forEach { state ->
            val m = Modifier.size(size)
            when (state) {
                ChallengeEngine.DayState.READ -> Box(m.background(filled, CircleShape))
                ChallengeEngine.DayState.KEPT -> Box(m.background(filled.copy(alpha = 0.4f), CircleShape))
                ChallengeEngine.DayState.TODAY -> Box(m.border(2.5.dp, FikrColors.amber, CircleShape))
                ChallengeEngine.DayState.MISSED -> Box(m.background(empty, CircleShape), contentAlignment = Alignment.Center) {
                    Icon(Icons.Filled.Close, contentDescription = null, modifier = Modifier.size(size * 0.5f),
                        tint = if (onNight) FikrColors.creamSecondary else FikrColors.inkSecondary)
                }
                ChallengeEngine.DayState.UPCOMING -> Box(m.border(1.5.dp, empty, CircleShape))
            }
        }
    }
}

/** Home: the running challenge, or this season's invitation. */
@Composable
fun ChallengeCard(model: FikrModel, nav: NavController) {
    val running = model.activeChallenges.firstOrNull()
    val shape = RoundedCornerShape(24.dp)
    if (running != null) {
        val p = model.progress(running)
        Column(
            Modifier.fillMaxWidth().background(FikrColors.card, shape).border(1.dp, FikrColors.line, shape)
                .clickable { nav.navigate(Routes.CHALLENGES) }.padding(20.dp),
            verticalArrangement = Arrangement.spacedBy(12.dp),
        ) {
            Eyebrow(p.dayNumber?.let { "Day $it of ${running.kind.length}" } ?: "Starts soon", FikrColors.gold)
            Text(running.kind.title, style = FikrType.serif(22), color = FikrColors.ink)
            ChallengeDots(p)
            val left = running.kind.length - p.counted
            Text(
                if (ChallengeEngine.DayState.TODAY in p.days) "${p.counted} done · read today to keep going · $left to go"
                else "${p.counted} done · $left to go",
                style = FikrType.ui(14), color = FikrColors.inkSecondary,
            )
        }
        return
    }
    val offer = model.seasonalOffer ?: return
    val kind = offer.first
    Column(
        Modifier.fillMaxWidth().background(FikrColors.midnight, shape).padding(20.dp),
        verticalArrangement = Arrangement.spacedBy(10.dp),
    ) {
        Eyebrow("A challenge for this season", FikrColors.gold)
        Text(kind.title, style = FikrType.serif(22), color = FikrColors.cream)
        Text(kind.summary, style = FikrType.ui(15), color = FikrColors.creamSecondary)
        PillButton("Join · ${kind.length} days", filled = true, color = FikrColors.gold, textColor = FikrColors.midnight) { model.join(kind) }
    }
}

/** Home on Fridays: Surah Al-Kahf. */
@Composable
fun KahfCard(model: FikrModel, nav: NavController) {
    if (!model.isFriday) return
    val done = model.isKahfDoneToday
    val resume = if (done) 1 else model.kahfAyat[DayMath.today()]?.maxOrNull() ?: 1
    val run = model.kahfRun
    val runText = if (run > 1) " · $run Fridays in a row" else ""
    val seen = model.kahfAyatToday
    val subtitle = when {
        done -> "Light until next Friday, in sha Allah$runText"
        seen > 0 -> "$seen of 110 ayat · continue$runText"
        else -> "110 ayat · about 20 minutes$runText"
    }
    LinkRow(
        title = if (done) "Al-Kahf read this Friday" else "It's Friday: Surah Al-Kahf",
        subtitle = subtitle,
        icon = if (done) Icons.Filled.CheckCircle else Icons.Filled.WbSunny,
        iconTint = if (done) FikrColors.sage else FikrColors.amber,
    ) { nav.navigate(Routes.surah(18, resume)) }
}

/** Every challenge: running, on offer, Kahf Fridays and finished ones. */
@Composable
fun ChallengesScreen(model: FikrModel, nav: NavController) {
    var leaving by remember { mutableStateOf<ChallengeEnrollment?>(null) }
    Column(Modifier.fillMaxSize().background(FikrColors.parchment)) {
        FikrTopBar("Challenges", onBack = { nav.popBackStack() })
        Column(
            Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(24.dp),
            verticalArrangement = Arrangement.spacedBy(24.dp),
        ) {
            Column(verticalArrangement = Arrangement.spacedBy(6.dp)) {
                Text("Challenges", style = FikrType.serif(30), color = FikrColors.ink)
                Text("A set number of days, read together with your streak. Grace days and excused days count here too.",
                    style = FikrType.ui(15), color = FikrColors.inkSecondary)
            }
            if (model.activeChallenges.isNotEmpty()) Section("Running") {
                model.activeChallenges.forEach { c ->
                    val p = model.progress(c)
                    FikrCard {
                        Row {
                            Text(c.kind.title, style = FikrType.ui(16, semibold = true), color = FikrColors.ink, modifier = Modifier.weight(1f))
                            Text("${p.counted}/${c.kind.length}", style = FikrType.ui(14), color = FikrColors.inkSecondary)
                        }
                        ChallengeDots(p)
                        Text(dateRange(c), style = FikrType.ui(13), color = FikrColors.inkSecondary)
                        TextButton(onClick = { leaving = c }) {
                            Text("Leave challenge", style = FikrType.ui(13, semibold = true), color = FikrColors.inkSecondary)
                        }
                    }
                }
            }
            if (model.offeredChallenges.isNotEmpty()) Section("Join") {
                model.offeredChallenges.forEach { (kind, _) ->
                    FikrCard {
                        Text(kind.title, style = FikrType.ui(16, semibold = true), color = FikrColors.ink)
                        Text(kind.summary, style = FikrType.ui(14), color = FikrColors.inkSecondary)
                        PillButton("Join · ${kind.length} days", filled = true) { model.join(kind) }
                    }
                }
            }
            Section("Every week") {
                FikrCard {
                    Text("Kahf Fridays", style = FikrType.ui(16, semibold = true), color = FikrColors.ink)
                    Text("Read Surah Al-Kahf each Friday. It counts once you've read 100 of its 110 ayat, in one sitting or several.",
                        style = FikrType.ui(14), color = FikrColors.inkSecondary)
                    val run = model.kahfRun
                    Text(
                        when {
                            model.isFriday && model.isKahfDoneToday -> "Done this Friday · $run in a row"
                            run == 0 -> if (model.isFriday) "Today is Friday" else "Next Friday is your first"
                            else -> "$run Friday${if (run == 1) "" else "s"} in a row"
                        },
                        style = FikrType.ui(14, semibold = true), color = FikrColors.sage,
                    )
                    TextButton(onClick = { nav.navigate(Routes.surah(18, 1)) }) {
                        Text("Open Al-Kahf", style = FikrType.ui(14, semibold = true), color = FikrColors.sage)
                    }
                }
            }
            if (model.finishedChallenges.isNotEmpty()) Section("Finished") {
                model.finishedChallenges.forEach { c ->
                    val p = model.progress(c)
                    FikrCard {
                        Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                            Icon(if (c.completed) Icons.Filled.Verified else Icons.Filled.RadioButtonUnchecked, contentDescription = null,
                                tint = if (c.completed) FikrColors.gold else FikrColors.inkSecondary, modifier = Modifier.size(20.dp))
                            Text(c.kind.title, style = FikrType.ui(15, semibold = true), color = FikrColors.ink)
                        }
                        Text(
                            if (c.completed) "Completed · ${dateRange(c)}" else "Read ${p.read} of ${c.kind.length} days · ${dateRange(c)}",
                            style = FikrType.ui(13), color = FikrColors.inkSecondary,
                        )
                    }
                }
            }
            Text("Your challenges stay on this phone. There are no leaderboards.", style = FikrType.ui(13), color = FikrColors.inkSecondary)
        }
    }
    leaving?.let { c ->
        AlertDialog(
            onDismissRequest = { leaving = null },
            title = { Text("Leave this challenge?") },
            text = { Text("Your reading and your streak stay as they are.") },
            confirmButton = { TextButton(onClick = { model.leave(c); leaving = null }) { Text("Leave", color = FikrColors.amberText) } },
            dismissButton = { TextButton(onClick = { leaving = null }) { Text("Cancel") } },
        )
    }
}

@Composable
private fun Section(title: String, content: @Composable () -> Unit) {
    Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
        Eyebrow(title)
        content()
    }
}

private fun dateRange(c: ChallengeEnrollment) = "${shortDay(c.start)} – ${shortDay(c.end)}"

/** The moment a challenge is completed. */
@Composable
fun ChallengeCompleteScreen(model: FikrModel, challenge: ChallengeEnrollment, onDone: () -> Unit) {
    val shown = remember { Animatable(0f) }
    val haptics = LocalHapticFeedback.current
    LaunchedEffect(Unit) {
        haptics.performHapticFeedback(HapticFeedbackType.LongPress)
        shown.animateTo(1f, spring(dampingRatio = 0.7f))
    }
    Column(
        Modifier.fillMaxSize().background(FikrColors.midnight).systemBarsPadding().padding(24.dp),
        horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(18.dp),
    ) {
        Spacer(Modifier.weight(1f))
        Icon(Icons.Filled.Verified, contentDescription = null, tint = FikrColors.gold,
            modifier = Modifier.size(64.dp).scale(0.6f + 0.4f * shown.value))
        Eyebrow("Challenge complete", FikrColors.gold)
        Text(challenge.kind.title, style = FikrType.serif(34), color = FikrColors.cream, textAlign = TextAlign.Center)
        Text("${challenge.kind.length} of ${challenge.kind.length} days. MashaAllah.", style = FikrType.ui(16), color = FikrColors.creamSecondary)
        ChallengeDots(model.progress(challenge), onNight = true)
        Spacer(Modifier.weight(1f))
        Column(horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(4.dp)) {
            Text(challenge.kind.quote, style = FikrType.ui(15), color = FikrColors.cream, textAlign = TextAlign.Center)
            Text(challenge.kind.source, style = FikrType.ui(13), color = FikrColors.creamSecondary)
        }
        Text("Saved in your Journal.", style = FikrType.ui(13), color = FikrColors.creamSecondary)
        PrimaryButton("Alhamdulillah", Surface.NIGHT, onClick = onDone)
    }
}

