package com.fikrapp.app.ui.screens

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.imePadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.systemBarsPadding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Close
import androidx.compose.material.icons.filled.Pause
import androidx.compose.material.icons.filled.PlayArrow
import androidx.compose.material.icons.filled.PlayCircleOutline
import androidx.compose.material.icons.filled.VolumeUp
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.LinearProgressIndicator
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.OutlinedTextFieldDefaults
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalLayoutDirection
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.LayoutDirection
import androidx.compose.ui.unit.dp
import androidx.lifecycle.Lifecycle
import androidx.lifecycle.compose.LocalLifecycleOwner
import com.fikrapp.app.FikrModel
import com.fikrapp.app.audio.AudioPlayer
import com.fikrapp.app.audio.RecitationService
import com.fikrapp.app.data.Ayah
import com.fikrapp.app.data.FikrStore
import com.fikrapp.app.data.GateMode
import com.fikrapp.app.data.Portion
import com.fikrapp.app.data.QuranContent
import com.fikrapp.app.ui.theme.ChoiceRow
import com.fikrapp.app.ui.theme.Eyebrow
import com.fikrapp.app.ui.theme.FikrColors
import com.fikrapp.app.ui.theme.FikrType
import com.fikrapp.app.ui.theme.PrimaryButton
import com.fikrapp.app.ui.theme.SecondaryButton
import com.fikrapp.app.ui.theme.Surface
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch

enum class ReaderContext { ONBOARDING, GATE }

/**
 * Reading + reflection. Reading time only counts while this screen is in front of the user, and
 * the user must scroll to the end — closing the "leave it running" loophole.
 */
@Composable
fun ReaderScreen(
    model: FikrModel,
    portion: Portion,
    context: ReaderContext,
    onFinish: (FikrModel.AfterReading) -> Unit,
    onClose: () -> Unit,
    onShowPaywall: () -> Unit = {},
    isExtra: Boolean = false,
    /** Onboarding: called with the seconds read, to start day one of the streak. */
    onRead: (Int) -> Unit = {},
) {
    val surface = if (context == ReaderContext.ONBOARDING) Surface.DAY else Surface.NIGHT
    val shown = remember(portion.reference) { portion }
    var secondsRead by remember(shown.reference) { mutableIntStateOf(0) }
    var reflecting by remember(shown.reference) { mutableStateOf(false) }
    var moment by remember(shown.reference) { mutableStateOf<FikrModel.CompletionMoment?>(null) }
    val lifecycle = LocalLifecycleOwner.current.lifecycle
    val scroll = rememberScrollState()
    val reachedEnd = scroll.maxValue == 0 || scroll.value >= scroll.maxValue - 24
    var reachedEndOnce by remember(shown.reference) { mutableStateOf(false) }
    if (reachedEnd) reachedEndOnce = true
    val canFinish = reachedEndOnce && secondsRead >= shown.minimumReadSeconds

    LaunchedEffect(shown.reference) {
        while (true) {
            delay(1_000)
            if (lifecycle.currentState.isAtLeast(Lifecycle.State.RESUMED) && !reflecting) secondsRead++
        }
    }
    DisposableEffect(Unit) { onDispose { AudioPlayer.stop() } }

    Box(Modifier.fillMaxSize().background(surface.background).systemBarsPadding()) {
        val done = moment
        if (done != null && context == ReaderContext.GATE) {
            CompletionScreen(
                model, done, primaryTitle = "I'm done for now", secondaryTitle = continueTitle(model),
                onPrimary = { onFinish(FikrModel.AfterReading.STAY_PAUSED) },
                onSecondary = { onFinish(FikrModel.AfterReading.OPEN_APPS) },
            )
            return@Box
        }
        if (reflecting && context == ReaderContext.GATE) {
            ReflectStep(shown, surface) { answer -> moment = model.completeReading(shown, secondsRead, answer) }
            return@Box
        }
        Column(Modifier.fillMaxSize()) {
            Row(Modifier.fillMaxWidth().padding(horizontal = 24.dp, vertical = 8.dp), verticalAlignment = Alignment.CenterVertically) {
                LinearProgressIndicator(
                    progress = { (secondsRead.toFloat() / shown.minimumReadSeconds.coerceAtLeast(1)).coerceAtMost(1f) * (if (reachedEndOnce) 1f else 0.9f) },
                    modifier = Modifier.weight(1f).height(2.dp), color = surface.accent, trackColor = surface.line,
                )
                Spacer(Modifier.size(12.dp))
                Text(shown.reference, style = FikrType.ui(13), color = surface.secondary)
                if (context == ReaderContext.GATE) {
                    IconButton(onClick = onClose) { Icon(Icons.Filled.Close, contentDescription = "Close", tint = surface.text) }
                }
            }
            Column(
                Modifier.weight(1f).verticalScroll(scroll).padding(24.dp),
                verticalArrangement = Arrangement.spacedBy(20.dp),
            ) {
                if (context == ReaderContext.ONBOARDING) Eyebrow("Your first reflection · ${shown.reference}")
                if (isExtra) Eyebrow("Today already counts · one more for you", FikrColors.gold)
                AyahBlock(model.content, shown, surface, arabicSize = 30)
                if (context == ReaderContext.GATE && RecitationService.isConfigured) {
                    ListenButton(model, shown, surface, onShowPaywall)
                }
                shown.insight?.let { InsightSection(it.takeaway, surface) }
                Column(
                    Modifier.fillMaxWidth().background(surface.card, RoundedCornerShape(18.dp)).padding(18.dp),
                    verticalArrangement = Arrangement.spacedBy(6.dp),
                ) {
                    Text(
                        if (context == ReaderContext.ONBOARDING) "Carry this today" else "Reflect",
                        style = FikrType.ui(13, semibold = true),
                        color = if (context == ReaderContext.ONBOARDING) FikrColors.amberText else FikrColors.gold,
                    )
                    Text(shown.reflection, style = FikrType.ui(16), color = surface.text)
                }
            }
            Box(Modifier.padding(horizontal = 24.dp, vertical = 16.dp)) {
                PrimaryButton(
                    title = when {
                        !canFinish -> "Take your time…"
                        context == ReaderContext.ONBOARDING -> "Alhamdulillah, continue"
                        else -> "I've read it"
                    },
                    surface = surface, enabled = canFinish,
                ) {
                    if (context == ReaderContext.ONBOARDING) {
                        onRead(secondsRead)
                        onFinish(FikrModel.AfterReading.STAY_PAUSED)
                    } else {
                        reflecting = true
                    }
                }
            }
        }
    }
}

private fun continueTitle(model: FikrModel) =
    if (model.mode == GateMode.GENTLE) "Continue to my apps · ${FikrStore.unlockLabel(model.effectiveUnlockMinutes)}"
    else "Open my apps for today"

private val REFLECTION_OPTIONS = listOf(
    "I need more dhikr in my day",
    "I've been looking for rest in the wrong places",
    "Remember Allah before I reach for my phone",
)

/** The passage's own question, with quick picks or the user's own words. Saved in the Journal. */
@Composable
private fun ReflectStep(portion: Portion, surface: Surface, onDone: (String?) -> Unit) {
    var chosen by remember { mutableStateOf<String?>(null) }
    var note by remember { mutableStateOf("") }
    val answer = note.trim().ifEmpty { chosen }
    Column(Modifier.fillMaxSize().imePadding()) {
        Column(
            Modifier.weight(1f).verticalScroll(rememberScrollState()).padding(horizontal = 24.dp).padding(top = 56.dp),
            verticalArrangement = Arrangement.spacedBy(12.dp),
        ) {
            Eyebrow("Reflect · ${portion.reference}", FikrColors.gold)
            Text(portion.reflection, style = FikrType.serif(28), color = surface.text, modifier = Modifier.padding(bottom = 8.dp))
            REFLECTION_OPTIONS.forEach { option ->
                ChoiceRow(option, isSelected = chosen == option && note.isEmpty(), surface = surface) {
                    chosen = if (chosen == option) null else option
                    note = ""
                }
            }
            OutlinedTextField(
                value = note,
                onValueChange = { note = it; if (it.isNotEmpty()) chosen = null },
                placeholder = { Text("Or in your own words…", color = surface.secondary) },
                textStyle = FikrType.ui(16).copy(color = surface.text),
                minLines = 2, maxLines = 5,
                shape = RoundedCornerShape(16.dp),
                colors = OutlinedTextFieldDefaults.colors(
                    focusedBorderColor = surface.accent, unfocusedBorderColor = surface.line,
                    focusedContainerColor = surface.card, unfocusedContainerColor = surface.card, cursorColor = surface.accent,
                ),
                modifier = Modifier.fillMaxWidth(),
            )
            Text("Saved only on this phone, in your Journal.", style = FikrType.ui(13), color = surface.secondary)
        }
        Box(Modifier.padding(horizontal = 24.dp, vertical = 16.dp)) {
            PrimaryButton(if (answer == null) "Finish" else "Save and finish", surface) { onDone(answer) }
        }
    }
}

@Composable
private fun ListenButton(model: FikrModel, portion: Portion, surface: Surface, onShowPaywall: () -> Unit) {
    val scope = rememberCoroutineScope()
    val context = LocalContext.current
    TextButton(onClick = {
        when {
            AudioPlayer.isPlaying -> AudioPlayer.pause()
            !model.isPlus -> onShowPaywall()
            else -> scope.launch {
                AudioPlayer.play(context, portion.surah.number, portion.ayat.first().number, portion.ayat.last().number, model.reciterId)
            }
        }
    }) {
        if (AudioPlayer.isLoading) CircularProgressIndicator(Modifier.size(18.dp), color = surface.accent, strokeWidth = 2.dp)
        else Icon(if (AudioPlayer.isPlaying) Icons.Filled.Pause else Icons.Filled.PlayArrow, contentDescription = null, tint = surface.accent)
        Spacer(Modifier.size(8.dp))
        Text(
            if (AudioPlayer.isPlaying) "Pause recitation" else "Listen" + if (model.isPlus) "" else " · Plus",
            style = FikrType.ui(15, semibold = true), color = surface.accent,
        )
    }
    AudioPlayer.errorMessage?.let { Text(it, style = FikrType.ui(14), color = FikrColors.amberText) }
}

/** "What's in it for you": the personal takeaway. */
@Composable
fun InsightSection(takeaway: String, surface: Surface) {
    Column(verticalArrangement = Arrangement.spacedBy(6.dp)) {
        Eyebrow("What's in it for you", if (surface == Surface.DAY) FikrColors.sage else FikrColors.gold)
        Text(takeaway, style = FikrType.serif(19), color = surface.text)
    }
}

/** Arabic + translation, one ayah per row. */
@Composable
fun AyahBlock(content: QuranContent, portion: Portion, surface: Surface, arabicSize: Int = 28) {
    Column(verticalArrangement = Arrangement.spacedBy(18.dp)) {
        if (portion.showBasmala) BasmalaHeading(surface)
        portion.ayat.forEach { AyahRow(it, surface, arabicSize) }
        Text("Translation of meaning · ${content.translation.translator}", style = FikrType.ui(12), color = surface.secondary)
    }
}

@Composable
fun BasmalaHeading(surface: Surface = Surface.DAY) {
    Text(QuranContent.BASMALA, style = FikrType.quran(20), color = surface.secondary,
        textAlign = TextAlign.Center, modifier = Modifier.fillMaxWidth())
}

@Composable
fun AyahRow(ayah: Ayah, surface: Surface = Surface.DAY, arabicSize: Int = 28, isCurrent: Boolean = false, onPlay: (() -> Unit)? = null) {
    Column(
        Modifier.fillMaxWidth()
            .background(if (isCurrent) surface.accent.copy(alpha = 0.12f) else Color.Transparent, RoundedCornerShape(14.dp))
            .padding(if (isCurrent) 12.dp else 0.dp),
        verticalArrangement = Arrangement.spacedBy(10.dp),
    ) {
        if (onPlay != null) {
            IconButton(onClick = onPlay, modifier = Modifier.size(40.dp)) {
                Icon(if (isCurrent) Icons.Filled.VolumeUp else Icons.Filled.PlayCircleOutline,
                    contentDescription = "Play from ayah ${ayah.number}", tint = surface.accent)
            }
        }
        Text(
            "${ayah.arabic} ﴿${arabicDigits(ayah.number)}﴾",
            style = FikrType.quran(arabicSize), color = surface.text, textAlign = TextAlign.End,
            modifier = Modifier.fillMaxWidth(),
        )
        CompositionLocalProvider(LocalLayoutDirection provides if (ayah.translationIsRtl) LayoutDirection.Rtl else LayoutDirection.Ltr) {
            Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                Text("${ayah.number}", style = FikrType.ui(12, semibold = true), color = surface.accent)
                Text(ayah.translation, style = FikrType.serif(19), color = surface.text, modifier = Modifier.weight(1f))
            }
        }
    }
}

fun arabicDigits(n: Int): String = n.toString().map { "٠١٢٣٤٥٦٧٨٩"[it - '0'] }.joinToString("")
