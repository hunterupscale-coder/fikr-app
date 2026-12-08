package com.fikrapp.app.ui.screens

import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.RowScope
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.ArrowBack
import androidx.compose.material.icons.filled.MenuBook
import androidx.compose.material.icons.filled.PauseCircle
import androidx.compose.material.icons.filled.PlayCircle
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.DropdownMenu
import androidx.compose.material3.DropdownMenuItem
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.input.ImeAction
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.navigation.NavController
import com.fikrapp.app.FikrModel
import com.fikrapp.app.audio.AudioPlayer
import com.fikrapp.app.audio.RecitationService
import com.fikrapp.app.data.Ayah
import com.fikrapp.app.ui.Routes
import com.fikrapp.app.ui.theme.FikrColors
import com.fikrapp.app.ui.theme.FikrType
import kotlinx.coroutines.launch

/** Simple top bar used by every pushed screen. */
@Composable
fun FikrTopBar(title: String, onBack: (() -> Unit)?, actions: @Composable RowScope.() -> Unit = {}) {
    Row(
        Modifier.fillMaxWidth().background(FikrColors.parchment).statusBarsPadding().heightIn(min = 56.dp).padding(horizontal = 4.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        if (onBack != null) {
            IconButton(onClick = onBack) { Icon(Icons.AutoMirrored.Filled.ArrowBack, contentDescription = "Back", tint = FikrColors.ink) }
        } else {
            Box(Modifier.width(16.dp))
        }
        Text(title, style = FikrType.ui(18, semibold = true), color = FikrColors.ink, modifier = Modifier.weight(1f))
        actions()
    }
}

@Composable
fun TranslationMenu(model: FikrModel) {
    var open by remember { mutableStateOf(false) }
    Box {
        IconButton(onClick = { open = true }) { Icon(Icons.Filled.MenuBook, contentDescription = "Translation language", tint = FikrColors.ink) }
        DropdownMenu(expanded = open, onDismissRequest = { open = false }) {
            model.content.translations.forEach { t ->
                DropdownMenuItem(
                    text = { Text("${t.nativeName} · ${t.translator}" + if (t.code == model.translationCode) "  ✓" else "") },
                    onClick = { model.translationCode = t.code; open = false },
                )
            }
        }
    }
}

@Composable
fun SurahListScreen(model: FikrModel, nav: NavController) {
    var query by remember { mutableStateOf("") }
    val surahs = remember(query) {
        val q = query.trim().lowercase()
        if (q.isEmpty()) model.content.surahs
        else model.content.surahs.filter {
            "${it.number}" == q || it.name.lowercase().contains(q) || it.englishName.lowercase().contains(q) || it.arabicName.contains(q)
        }
    }
    Column(Modifier.fillMaxSize().background(FikrColors.parchment)) {
        FikrTopBar("The Quran", onBack = { nav.popBackStack() }) { TranslationMenu(model) }
        OutlinedTextField(
            value = query, onValueChange = { query = it }, singleLine = true,
            placeholder = { Text("Search surahs") },
            keyboardOptions = KeyboardOptions(imeAction = ImeAction.Search),
            modifier = Modifier.fillMaxWidth().padding(horizontal = 16.dp, vertical = 8.dp),
        )
        LazyColumn(Modifier.fillMaxSize()) {
            items(surahs, key = { it.number }) { surah ->
                Row(
                    Modifier.fillMaxWidth().clickable { nav.navigate(Routes.surah(surah.number)) }.padding(horizontal = 16.dp, vertical = 12.dp),
                    verticalAlignment = Alignment.CenterVertically,
                ) {
                    Text("${surah.number}", style = FikrType.ui(13, semibold = true), color = FikrColors.sage, modifier = Modifier.width(40.dp))
                    Column(Modifier.weight(1f)) {
                        Text(surah.name, style = FikrType.ui(16, semibold = true), color = FikrColors.ink)
                        Text("${surah.englishName} · ${surah.ayahCount} ayat · ${surah.revelation}", style = FikrType.ui(13), color = FikrColors.inkSecondary)
                    }
                    Text(surah.arabicName, style = FikrType.quran(20), color = FikrColors.ink)
                }
                HorizontalDivider(color = FikrColors.line)
            }
        }
    }
}

@Composable
fun SurahReaderScreen(model: FikrModel, nav: NavController, number: Int) {
    val surah = model.content.surah(number)
    val ayat: List<Ayah> = remember(number, model.translationCode) { model.content.ayat(number, 1, surah.ayahCount) }
    val listState = rememberLazyListState()
    val scope = rememberCoroutineScope()
    val context = LocalContext.current

    fun play(from: Int) {
        if (!model.isPlus) { nav.navigate(Routes.PAYWALL); return }
        scope.launch { AudioPlayer.play(context, number, from, recitation = model.reciterId) }
    }

    // Keep the ayah being recited on screen (header items come first).
    LaunchedEffect(AudioPlayer.currentKey) {
        val key = AudioPlayer.currentKey ?: return@LaunchedEffect
        if (!key.startsWith("$number:")) return@LaunchedEffect
        val ayah = key.substringAfter(":").toIntOrNull() ?: return@LaunchedEffect
        listState.animateScrollToItem((ayah - 1) + 1)
    }
    DisposableEffect(number) { onDispose { AudioPlayer.stop() } }

    Column(Modifier.fillMaxSize().background(FikrColors.parchment)) {
        FikrTopBar(surah.name, onBack = { nav.popBackStack() }) {
            if (RecitationService.isConfigured) {
                if (AudioPlayer.isLoading) {
                    CircularProgressIndicator(Modifier.size(22.dp).padding(2.dp), color = FikrColors.ink, strokeWidth = 2.dp)
                } else {
                    IconButton(onClick = {
                        when {
                            AudioPlayer.isPlaying -> AudioPlayer.pause()
                            AudioPlayer.hasSession && AudioPlayer.currentKey?.startsWith("$number:") == true -> AudioPlayer.resume()
                            else -> play(1)
                        }
                    }) {
                        Icon(if (AudioPlayer.isPlaying) Icons.Filled.PauseCircle else Icons.Filled.PlayCircle,
                            contentDescription = if (AudioPlayer.isPlaying) "Pause recitation" else "Play recitation", tint = FikrColors.ink)
                    }
                }
            }
            TranslationMenu(model)
        }
        LazyColumn(state = listState, modifier = Modifier.fillMaxSize(), contentPadding = androidx.compose.foundation.layout.PaddingValues(24.dp),
            verticalArrangement = Arrangement.spacedBy(22.dp)) {
            item {
                Column(Modifier.fillMaxWidth(), horizontalAlignment = Alignment.CenterHorizontally) {
                    Text(surah.arabicName, style = FikrType.quran(30), color = FikrColors.ink)
                    Text("${surah.englishName} · ${surah.ayahCount} ayat · ${surah.revelation}", style = FikrType.ui(13), color = FikrColors.inkSecondary)
                    AudioPlayer.errorMessage?.let { Text(it, style = FikrType.ui(14), color = FikrColors.amberText, textAlign = TextAlign.Center) }
                    if (surah.opensWithBasmala) BasmalaHeading()
                }
            }
            items(ayat, key = { it.key }) { ayah ->
                Column(verticalArrangement = Arrangement.spacedBy(22.dp)) {
                    AyahRow(
                        ayah, arabicSize = 26,
                        isCurrent = AudioPlayer.isCurrent(number, ayah.number),
                        onPlay = if (RecitationService.isConfigured) ({ play(ayah.number) }) else null,
                    )
                    HorizontalDivider(color = FikrColors.line)
                }
            }
            item {
                Text(
                    "Arabic: Tanzil Quran Text (tanzil.net). Translation of meaning: ${model.content.translation.translator}." +
                        if (RecitationService.isConfigured) " Recitation: Quran Foundation." else "",
                    style = FikrType.ui(12), color = FikrColors.inkSecondary,
                )
            }
        }
    }
}
