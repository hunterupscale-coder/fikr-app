package com.fikrapp.app.ui.screens

import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.Spring
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.spring
import androidx.compose.animation.core.tween
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.systemBarsPadding
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.KeyboardArrowRight
import androidx.compose.material.icons.filled.Check
import androidx.compose.material.icons.filled.Close
import androidx.compose.material.icons.filled.Spa
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.PathEffect
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.drawscope.clipRect
import androidx.compose.ui.hapticfeedback.HapticFeedbackType
import androidx.compose.ui.platform.LocalHapticFeedback
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.navigation.NavController
import com.fikrapp.app.FikrModel
import com.fikrapp.app.data.ChallengeKind
import com.fikrapp.app.data.DailyGoal
import com.fikrapp.app.data.DayMath
import com.fikrapp.app.data.JournalEntry
import com.fikrapp.app.data.ReadingDay
import com.fikrapp.app.data.StreakEngine
import com.fikrapp.app.ui.Routes
import com.fikrapp.app.ui.theme.Eyebrow
import com.fikrapp.app.ui.theme.FikrCard
import com.fikrapp.app.ui.theme.FikrColors
import com.fikrapp.app.ui.theme.FikrType
import com.fikrapp.app.ui.theme.PrimaryButton
import com.fikrapp.app.ui.theme.SecondaryButton
import com.fikrapp.app.ui.theme.Surface
import java.text.DateFormat
import java.time.LocalDate
import java.time.format.DateTimeFormatter
import java.time.format.TextStyle
import java.util.Date
import java.util.Locale

// MARK: Dates

/** "Tuesday 8 December" style, in the phone's language. */
fun longDay(key: String): String = runCatching {
    LocalDate.parse(key).format(DateTimeFormatter.ofPattern("EEEE d MMMM", Locale.getDefault()))
}.getOrDefault(key)

fun shortDay(key: String): String = runCatching {
    LocalDate.parse(key).format(DateTimeFormatter.ofPattern("d MMM", Locale.getDefault()))
}.getOrDefault(key)

private fun weekday(key: String, long: Boolean): String = runCatching {
    LocalDate.parse(key).dayOfWeek.getDisplayName(if (long) TextStyle.FULL else TextStyle.NARROW, Locale.getDefault())
}.getOrDefault("")

// MARK: Streak card

/** Home's streak: today's count, the last seven days, and totals that never reset. */
@Composable
fun StreakCard(model: FikrModel) {
    val streak = model.streak
    val today = DayMath.today()
    FikrCard(modifier = Modifier, background = FikrColors.card, border = FikrColors.line) {
        Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(10.dp)) {
            Text("${streak.current}", style = FikrType.serif(48), color = FikrColors.ink)
            Column(Modifier.weight(1f)) {
                Text(if (streak.current == 1) "day with the Quran" else "days with the Quran",
                    style = FikrType.ui(16, semibold = true), color = FikrColors.ink)
                Text(graceLine(streak), style = FikrType.ui(13), color = FikrColors.inkSecondary)
            }
            if (model.dailyGoal != DailyGoal.PORTION) GoalRing(model.dailyGoal, model.readingDays[today])
        }
        WeekStrip(streak, model.readingDays, model.readingLog.excusedDays(today))
        Text(statusLine(model), style = FikrType.ui(14),
            color = if (streak.needsMakeUp) FikrColors.amberText else FikrColors.inkSecondary)
        HorizontalDivider(color = FikrColors.line)
        Row {
            Total("${streak.lifetime}", "days read")
            Total("${streak.best}", "best streak")
            Total("${streak.thisMonth}", "this month")
            Total("${model.journal.size}", if (model.journal.size == 1) "reflection" else "reflections")
        }
    }
}

@Composable
private fun androidx.compose.foundation.layout.RowScope.Total(value: String, label: String) {
    Column(Modifier.weight(1f)) {
        Text(value, style = FikrType.serif(22), color = FikrColors.ink)
        Text(label, style = FikrType.ui(12), color = FikrColors.inkSecondary)
    }
}

private fun graceLine(streak: StreakEngine.State) = when (streak.graceLeft) {
    0 -> "No grace days left · one returns every 7 days read"
    1 -> "1 grace day ready"
    else -> "${streak.graceLeft} grace days ready"
}

private fun statusLine(model: FikrModel): String {
    val streak = model.streak
    val pause = model.excusedPause
    val last = model.excusedPauseLastDay
    if (pause != null && last != null) {
        return "Paused for ${pause.reason.title.lowercase()} until ${longDay(last)}. Your streak is kept."
    }
    if (streak.needsMakeUp) {
        return "Yesterday slipped by. Read ${if (streak.makeUpPortionsLeft == 1) "once more" else "twice"} today and your streak stays."
    }
    val graceYesterday = DayMath.adding(-1, DayMath.today()) in streak.graceDays
    if (streak.isTodayRead) return if (graceYesterday) "Today is done. A grace day covered yesterday." else "Today is done. Alhamdulillah."
    if (graceYesterday) return "A grace day covered yesterday, so your streak is safe. One portion today makes it ${streak.current + 1}."
    if (streak.current == 0) return "One portion today starts a new streak."
    return "One portion today makes it ${streak.current + 1}."
}

/** Today's progress toward the optional daily goal. */
@Composable
fun GoalRing(goal: DailyGoal, day: ReadingDay?) {
    val progress = goal.progress(day).toFloat()
    val animated by animateFloatAsState(progress, tween(400), label = "goal")
    val done = progress >= 1f
    val line = FikrColors.line
    val color = if (done) FikrColors.sage else FikrColors.amber
    Column(
        horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(4.dp),
        modifier = Modifier.clearAndSetSemantics { contentDescription = "Daily goal ${goal.title}: ${goal.label(day)}" },
    ) {
        Box(Modifier.size(46.dp), contentAlignment = Alignment.Center) {
            Canvas(Modifier.size(46.dp)) {
                val w = 5.dp.toPx()
                val inset = w / 2
                drawArc(line, 0f, 360f, false, Offset(inset, inset), Size(size.width - w, size.height - w), style = Stroke(w))
                drawArc(color, -90f, 360f * animated, false, Offset(inset, inset), Size(size.width - w, size.height - w),
                    style = Stroke(w, cap = StrokeCap.Round))
            }
            if (done) Icon(Icons.Filled.Check, contentDescription = null, tint = FikrColors.sage, modifier = Modifier.size(16.dp))
            else Text("${(progress * 100).toInt()}%", style = FikrType.ui(11, semibold = true), color = FikrColors.ink)
        }
        Text(goal.title, style = FikrType.ui(11), color = FikrColors.inkSecondary)
    }
}

/** The last seven days, ending today. */
@Composable
fun WeekStrip(
    streak: StreakEngine.State,
    days: Map<String, ReadingDay>,
    excused: Set<String>,
    onNight: Boolean = false,
) {
    val filled = if (onNight) FikrColors.gold else FikrColors.sage
    val empty = if (onNight) FikrColors.nightLine else FikrColors.line
    val labelColor = if (onNight) FikrColors.creamSecondary else FikrColors.inkSecondary
    val strong = if (onNight) FikrColors.cream else FikrColors.ink
    val check = if (onNight) FikrColors.midnight else FikrColors.parchment
    val today = DayMath.today()
    Row(Modifier.fillMaxWidth()) {
        (6 downTo 0).map { DayMath.adding(-it, today) }.forEach { key ->
            val mark = when {
                (days[key]?.portions ?: 0) > 0 -> "read"
                key in streak.graceDays -> "grace day"
                key in streak.madeUpDays -> "made up"
                key in excused -> "paused"
                key == today -> "not read yet"
                else -> "not read"
            }
            Column(
                Modifier.weight(1f).clearAndSetSemantics { contentDescription = "${weekday(key, true)}: $mark" },
                horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(6.dp),
            ) {
                Box(Modifier.size(28.dp), contentAlignment = Alignment.Center) {
                    when (mark) {
                        "read", "made up" -> {
                            Box(Modifier.size(28.dp).background(filled, CircleShape))
                            Icon(Icons.Filled.Check, contentDescription = null, tint = check, modifier = Modifier.size(14.dp))
                        }
                        "grace day" -> {
                            Canvas(Modifier.size(28.dp)) {
                                drawCircle(filled, style = Stroke(1.5.dp.toPx(), pathEffect = PathEffect.dashPathEffect(floatArrayOf(8f, 8f))))
                            }
                            Icon(Icons.Filled.Spa, contentDescription = null, tint = filled, modifier = Modifier.size(13.dp))
                        }
                        "paused" -> Box(Modifier.size(28.dp).background(empty, CircleShape))
                        "not read yet" -> Box(Modifier.size(28.dp).border(2.dp, FikrColors.amber, CircleShape))
                        else -> Box(Modifier.size(28.dp).border(1.5.dp, empty, CircleShape))
                    }
                }
                Text(weekday(key, false), style = FikrType.ui(11, semibold = key == today),
                    color = if (key == today) strong else labelColor)
            }
        }
    }
}

// MARK: Welcome back

/** Shown once after a streak of 3+ days ends: no shame, just the way back. */
@Composable
fun WelcomeBackCard(model: FikrModel) {
    val shape = RoundedCornerShape(24.dp)
    Column(
        Modifier.fillMaxWidth().background(FikrColors.card, shape).border(1.dp, FikrColors.sage.copy(alpha = 0.5f), shape).padding(20.dp),
        verticalArrangement = Arrangement.spacedBy(10.dp),
    ) {
        Row(verticalAlignment = Alignment.CenterVertically) {
            Box(Modifier.weight(1f)) { Eyebrow("Welcome back", FikrColors.sage) }
            IconButton(onClick = { model.dismissWelcomeBack() }, modifier = Modifier.size(32.dp)) {
                Icon(Icons.Filled.Close, contentDescription = "Dismiss", tint = FikrColors.inkSecondary, modifier = Modifier.size(16.dp))
            }
        }
        Text("Your ${model.streak.lifetime} days with the Quran are still yours.", style = FikrType.serif(22), color = FikrColors.ink)
        Text("Begin again today. One portion is enough, or take a gentle 7-day return.", style = FikrType.ui(15), color = FikrColors.inkSecondary)
        if (model.activeChallenges.none { it.kind == ChallengeKind.COMEBACK }) {
            PillButton("Start a 7-day return", filled = true) {
                model.join(ChallengeKind.COMEBACK)
                model.dismissWelcomeBack()
                if (!model.streak.isTodayRead) model.isShowingReader = true
            }
        }
        if (!model.streak.isTodayRead) {
            PillButton("Just read today's portion", filled = false) {
                model.dismissWelcomeBack()
                model.isShowingReader = true
            }
        }
    }
}

/** Sage capsule button used by Home cards. */
@Composable
fun PillButton(title: String, filled: Boolean, color: Color = FikrColors.sage, textColor: Color = FikrColors.parchment,
               modifier: Modifier = Modifier.fillMaxWidth(), onClick: () -> Unit) {
    if (filled) {
        Button(onClick = onClick, modifier = modifier.heightIn(min = 44.dp), shape = CircleShape,
            colors = ButtonDefaults.buttonColors(containerColor = color, contentColor = textColor)) {
            Text(title, style = FikrType.ui(15, semibold = true))
        }
    } else {
        OutlinedButton(onClick = onClick, modifier = modifier.heightIn(min = 44.dp), shape = CircleShape,
            border = androidx.compose.foundation.BorderStroke(1.dp, if (color == FikrColors.sage) FikrColors.sage else FikrColors.line),
            colors = ButtonDefaults.outlinedButtonColors(contentColor = color)) {
            Text(title, style = FikrType.ui(15, semibold = true))
        }
    }
}

// MARK: Support card

/**
 * A gentle invitation to Plus, shown only after the app has helped: once a 7-day streak is reached.
 * "Not now" hides it for 30 days. Never shown during the Ramadan invitation, or to Plus members.
 */
@Composable
fun SupportCard(model: FikrModel, onSeePlus: () -> Unit) {
    if (!model.shouldShowSupportCard) return
    val shape = RoundedCornerShape(24.dp)
    Column(
        Modifier.fillMaxWidth().background(FikrColors.card, shape).border(1.dp, FikrColors.line, shape).padding(20.dp),
        verticalArrangement = Arrangement.spacedBy(10.dp),
    ) {
        Eyebrow("Your best streak: ${model.streak.best} days", FikrColors.sage)
        Text("If Fikr is helping, help keep it going.", style = FikrType.serif(22), color = FikrColors.ink)
        Text("The Quran stays free here, always. Plus keeps Fikr free of ads, and lets us give it free to anyone who can't afford it.",
            style = FikrType.ui(15), color = FikrColors.inkSecondary)
        Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
            PillButton("See Plus", filled = true, modifier = Modifier.weight(1f), onClick = onSeePlus)
            PillButton("Not now", filled = false, color = FikrColors.inkSecondary, modifier = Modifier.weight(1f)) {
                model.supportHiddenUntil = System.currentTimeMillis() + 30L * 86_400_000L
            }
        }
    }
}

// MARK: Completion

/**
 * The moment after a reading: the sun rises, today's dot fills, and the day is named.
 * Milestones (3, 7, 30, 40, 100, 365 days) and a finished khatm get a bigger, golden moment.
 */
@Composable
fun CompletionScreen(
    model: FikrModel,
    moment: FikrModel.CompletionMoment,
    primaryTitle: String,
    secondaryTitle: String,
    onPrimary: () -> Unit,
    onSecondary: () -> Unit,
) {
    val isBig = moment.milestone != null || moment.completedKhatm
    val sunColor = if (isBig) FikrColors.gold else FikrColors.amber
    val rise = remember { Animatable(0f) }
    val haptics = LocalHapticFeedback.current
    LaunchedEffect(Unit) {
        haptics.performHapticFeedback(HapticFeedbackType.LongPress)
        rise.animateTo(1f, spring(dampingRatio = 0.85f, stiffness = Spring.StiffnessVeryLow))
    }
    val risen = rise.value
    val today = DayMath.today()
    // Before the sun rises, today's dot is still empty so it can fill in.
    val days = if (risen < 0.6f && moment.isNewDay) model.readingDays - today else model.readingDays

    val eyebrow = when {
        moment.completedKhatm -> "Khatm complete"
        moment.milestone != null -> if (moment.milestone == 365) "A year with the Quran" else "${moment.milestone} days"
        else -> null
    }
    val title = when {
        moment.completedKhatm -> "You've read the whole Quran. MashaAllah."
        !moment.isNewDay -> "Another reading today"
        else -> "Day ${moment.day} with the Quran"
    }
    val subtitle = when {
        isBig -> "“The most beloved deeds to Allah are those done consistently, even if small.” · Bukhari"
        !moment.isNewDay -> "Today already counts. This one is extra."
        moment.day == 1 -> "One small reading. Come back tomorrow for day 2."
        else -> null
    }

    Column(
        Modifier.fillMaxSize()
            .background(FikrColors.midnight)
            .background(Brush.radialGradient(listOf(sunColor.copy(alpha = 0.22f * risen), Color.Transparent), radius = 1100f,
                center = Offset(540f, 300f)))
            .systemBarsPadding().padding(horizontal = 24.dp).padding(bottom = 16.dp),
        horizontalAlignment = Alignment.CenterHorizontally,
    ) {
        Spacer(Modifier.weight(1f))
        Canvas(Modifier.size(160.dp, 90.dp)) {
            val w = size.width
            val h = size.height
            val radius = w * 0.28f
            val horizon = h * 0.72f
            clipRect(bottom = horizon) {
                drawCircle(sunColor, radius, Offset(w / 2, horizon + (1 - risen) * radius * 1.1f))
            }
            drawLine(FikrColors.cream, Offset(w * 0.08f, horizon), Offset(w * 0.92f, horizon), 3.dp.toPx(), StrokeCap.Round)
            drawLine(FikrColors.cream.copy(alpha = 0.45f), Offset(w * 0.25f, horizon + 10.dp.toPx()), Offset(w * 0.75f, horizon + 10.dp.toPx()), 2.dp.toPx(), StrokeCap.Round)
        }
        Spacer(Modifier.height(28.dp))
        Column(
            Modifier.padding(horizontal = 8.dp).semantics(mergeDescendants = true) {},
            horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(10.dp),
        ) {
            if (eyebrow != null) Eyebrow(eyebrow, FikrColors.gold)
            Text(title, style = FikrType.serif(if (isBig) 38 else 34), color = FikrColors.cream.copy(alpha = risen.coerceIn(0f, 1f)),
                textAlign = TextAlign.Center)
            if (subtitle != null) Text(subtitle, style = FikrType.ui(16), color = FikrColors.creamSecondary.copy(alpha = risen.coerceIn(0f, 1f)),
                textAlign = TextAlign.Center)
        }
        Spacer(Modifier.height(28.dp))
        WeekStrip(model.streak, days, model.readingLog.excusedDays(today), onNight = true)
        model.intentions.firstOrNull()?.let {
            Text("Your intention: $it", style = FikrType.ui(14), color = FikrColors.creamSecondary, modifier = Modifier.padding(top = 20.dp))
        }
        Spacer(Modifier.weight(1f))
        Text("رَّبِّ زِدْنِى عِلْمًا", style = FikrType.quran(24), color = FikrColors.cream)
        Text("My Lord, increase me in knowledge. · Ta-Ha 20:114", style = FikrType.ui(13), color = FikrColors.creamSecondary,
            textAlign = TextAlign.Center)
        Spacer(Modifier.height(24.dp))
        PrimaryButton(primaryTitle, Surface.NIGHT, onClick = onPrimary)
        Spacer(Modifier.height(4.dp))
        SecondaryButton(secondaryTitle, Surface.NIGHT, onClick = onSecondary)
    }
}

// MARK: Journal

/** Every reflection the user saved, by day. Private: it never leaves the phone. */
@Composable
fun JournalScreen(model: FikrModel, nav: NavController) {
    val groups = remember(model.journal) {
        model.journal.groupBy { DayMath.key(it.date) }.toSortedMap(compareByDescending { it }).toList()
    }
    Column(Modifier.fillMaxSize().background(FikrColors.parchment)) {
        FikrTopBar("Journal", onBack = { nav.popBackStack() })
        LazyColumn(contentPadding = androidx.compose.foundation.layout.PaddingValues(24.dp), verticalArrangement = Arrangement.spacedBy(24.dp)) {
            item {
                Column(verticalArrangement = Arrangement.spacedBy(6.dp)) {
                    Text("Your year with the Quran", style = FikrType.serif(28), color = FikrColors.ink)
                    val days = model.streak.lifetime
                    val count = model.journal.size
                    Text("$days day${if (days == 1) "" else "s"} read · $count reflection${if (count == 1) "" else "s"} · only on this phone",
                        style = FikrType.ui(14), color = FikrColors.inkSecondary)
                }
            }
            if (groups.isEmpty()) {
                item {
                    FikrCard {
                        Text("After each reading, write a line about what stayed with you. It appears here, so you can look back on it.",
                            style = FikrType.ui(16), color = FikrColors.inkSecondary)
                    }
                }
            }
            items(groups, key = { it.first }) { (day, entries) ->
                Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
                    val today = DayMath.today()
                    Eyebrow(when (day) { today -> "Today"; DayMath.adding(-1, today) -> "Yesterday"; else -> longDay(day) })
                    entries.forEach { JournalCard(it) }
                }
            }
        }
    }
}

@Composable
private fun JournalCard(entry: JournalEntry) {
    FikrCard(Modifier.semantics(mergeDescendants = true) {}) {
        Row {
            Text(entry.reference, style = FikrType.ui(13, semibold = true), color = FikrColors.sage, modifier = Modifier.weight(1f))
            Text(DateFormat.getTimeInstance(DateFormat.SHORT).format(Date(entry.date)), style = FikrType.ui(12), color = FikrColors.inkSecondary)
        }
        Text(entry.question, style = FikrType.ui(14), color = FikrColors.inkSecondary)
        Text(entry.answer, style = FikrType.serif(19), color = FikrColors.ink)
    }
}

/** Small helper so Home rows share one look. */
@Composable
fun LinkRow(title: String, subtitle: String, icon: androidx.compose.ui.graphics.vector.ImageVector, iconTint: Color = FikrColors.sage,
            onClick: () -> Unit) {
    val shape = RoundedCornerShape(18.dp)
    Row(
        Modifier.fillMaxWidth().clip(shape).background(FikrColors.card, shape).border(1.dp, FikrColors.line, shape)
            .clickable(onClick = onClick).padding(18.dp),
        verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(14.dp),
    ) {
        Icon(icon, contentDescription = null, tint = iconTint, modifier = Modifier.size(22.dp))
        Column(Modifier.weight(1f)) {
            Text(title, style = FikrType.ui(16, semibold = true), color = FikrColors.ink)
            Text(subtitle, style = FikrType.ui(13), color = FikrColors.inkSecondary)
        }
        Icon(Icons.AutoMirrored.Filled.KeyboardArrowRight, contentDescription = null, tint = FikrColors.inkSecondary)
    }
}

