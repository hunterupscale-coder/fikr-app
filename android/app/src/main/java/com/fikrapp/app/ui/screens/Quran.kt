package com.fikrapp.app.ui.screens

import androidx.compose.foundation.background
import androidx.compose.foundation.ExperimentalFoundationApi
import androidx.compose.foundation.combinedClickable
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.material.icons.filled.Bookmark
import androidx.compose.material.icons.filled.CheckCircle
import androidx.compose.material.icons.filled.Close
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.snapshotFlow
import androidx.lifecycle.Lifecycle
import androidx.lifecycle.compose.LocalLifecycleOwner
import com.fikrapp.app.ui.theme.Eyebrow
import kotlinx.coroutines.delay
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
            if (query.isBlank() && model.bookmarks.isNotEmpty()) {
                item { Box(Modifier.padding(start = 16.dp, top = 8.dp, bottom = 4.dp)) { Eyebrow("Bookmarks") } }
                items(model.bookmarks, key = { "b${it.surah}:${it.ayah}" }) { mark ->
                    val surah = model.content.surah(mark.surah)
                    Row(
                        Modifier.fillMaxWidth().clickable { nav.navigate(Routes.surah(mark.surah, mark.ayah)) }
                            .padding(horizontal = 16.dp, vertical = 10.dp),
                        verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(12.dp),
                    ) {
                        Icon(Icons.Filled.Bookmark, contentDescription = null, tint = FikrColors.amber, modifier = Modifier.size(20.dp))
                        Text("${surah.name} ${mark.surah}:${mark.ayah}", style = FikrType.ui(16), color = FikrColors.ink, modifier = Modifier.weight(1f))
                        IconButton(onClick = { model.toggleBookmark(mark.surah, mark.ayah) }) {
                            Icon(Icons.Filled.Close, contentDescription = "Remove bookmark", tint = FikrColors.inkSecondary, modifier = Modifier.size(18.dp))
                        }
                    }
                }
                item { Box(Modifier.padding(start = 16.dp, top = 16.dp, bottom = 4.dp)) { Eyebrow("Surahs") } }
            }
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

/**
 * A whole surah. Reading here counts toward the streak once enough ayat were seen for long enough;
 * the reader also remembers where you stopped, keeps bookmarks (long-press an ayah) and tracks
 * Al-Kahf on Fridays.
 */
@OptIn(ExperimentalFoundationApi::class)
@Composable
fun SurahReaderScreen(model: FikrModel, nav: NavController, number: Int, startAyah: Int = 0) {
    val surah = model.content.surah(number)
    val ayat: List<Ayah> = remember(number, model.translationCode) { model.content.ayat(number, 1, surah.ayahCount) }
    // Header items come first, so ayah n is item n.
    val listState = rememberLazyListState(initialFirstVisibleItemIndex = if (startAyah > 1) startAyah.coerceAtMost(surah.ayahCount) else 0)
    val scope = rememberCoroutineScope()
    val context = LocalContext.current
    val lifecycle = LocalLifecycleOwner.current.lifecycle

    val seen = remember(number) { mutableSetOf<Int>() }
    var secondsHere by remember(number) { mutableIntStateOf(0) }
    var hasCounted by remember(number) { mutableStateOf(false) }
    var countedAyat by remember(number) { mutableIntStateOf(0) }
    var toast by remember { mutableStateOf<String?>(null) }

    fun visibleAyat(): List<Int> = listState.layoutInfo.visibleItemsInfo.map { it.index }.filter { it in 1..surah.ayahCount }

    fun countIfRead() {
        val needed = minOf(FikrModel.MINIMUM_SURAH_AYAT, surah.ayahCount)
        if (hasCounted || seen.size < needed || secondsHere < FikrModel.MINIMUM_SURAH_SECONDS) return
        hasCounted = true
        countedAyat = seen.size
        val wasRead = model.streak.isTodayRead
        model.recordSurahReading(seen.size, secondsHere)
        if (!wasRead) {
            toast = if (model.streak.current > 1) "Today counts · ${model.streak.current} days" else "Today counts"
            scope.launch { delay(3_000); toast = null }
        }
    }

    // Track which ayat came on screen.
    LaunchedEffect(number, listState) {
        snapshotFlow { visibleAyat() }.collect { visible ->
            val fresh = visible.filter { seen.add(it) }
            if (number == 18 && fresh.isNotEmpty()) model.noteKahf(fresh.toSet())
            countIfRead()
        }
    }
    // Time only counts while this screen is in front.
    LaunchedEffect(number) {
        while (true) {
            delay(1_000)
            if (!hasCounted && lifecycle.currentState.isAtLeast(Lifecycle.State.RESUMED)) {
                secondsHere++
                countIfRead()
            }
        }
    }

    fun play(from: Int) {
        if (!model.isPlus) { nav.navigate(Routes.PAYWALL); return }
        scope.launch { AudioPlayer.play(context, number, from, recitation = model.reciterId) }
    }

    // Keep the ayah being recited on screen.
    LaunchedEffect(AudioPlayer.currentKey) {
        val key = AudioPlayer.currentKey ?: return@LaunchedEffect
        if (!key.startsWith("$number:")) return@LaunchedEffect
        val ayah = key.substringAfter(":").toIntOrNull() ?: return@LaunchedEffect
        listState.animateScrollToItem(ayah)
    }
    DisposableEffect(number) {
        onDispose {
            AudioPlayer.stop()
            // Remember where the reader stopped, once they've actually read a little.
            val top = visibleAyat().minOrNull()
            if (top != null && (seen.size >= 3 || top > 1)) model.saveSurahPosition(number, top)
            if (hasCounted && seen.size > countedAyat) model.recordSurahExtra(seen.size - countedAyat, 0)
        }
    }

    Box(Modifier.fillMaxSize().background(FikrColors.parchment)) {
        Column(Modifier.fillMaxSize()) {
            FikrTopBar(surah.name, onBack = { nav.popBackStack() }) {
                if (RecitationService.isConfigured) {
                    if (AudioPlayer.isLoading) {
                        CircularProgressIndicator(Modifier.size(22.dp).padding(2.dp), color = FikrColors.ink, strokeWidth = 2.dp)
                    } else {
                        IconButton(onClick = {
                            when {
                                AudioPlayer.isPlaying -> AudioPlayer.pause()
                                AudioPlayer.hasSession && AudioPlayer.currentKey?.startsWith("$number:") == true -> AudioPlayer.resume()
                                else -> play(visibleAyat().minOrNull() ?: 1)
                            }
                        }) {
                            Icon(if (AudioPlayer.isPlaying) Icons.Filled.PauseCircle else Icons.Filled.PlayCircle,
                                contentDescription = if (AudioPlayer.isPlaying) "Pause recitation" else "Play recitation", tint = FikrColors.ink)
                        }
                    }
                }
                TranslationMenu(model)
            }
            LazyColumn(state = listState, modifier = Modifier.fillMaxSize(), contentPadding = PaddingValues(24.dp),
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
                    val marked = model.isBookmarked(number, ayah.number)
                    Column(
                        Modifier.combinedClickable(
                            onClick = {},
                            onLongClick = { model.toggleBookmark(number, ayah.number) },
                            onLongClickLabel = if (marked) "Remove bookmark" else "Bookmark this ayah",
                        ),
                        verticalArrangement = Arrangement.spacedBy(22.dp),
                    ) {
                        if (marked) {
                            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                                Icon(Icons.Filled.Bookmark, contentDescription = null, tint = FikrColors.amber, modifier = Modifier.size(16.dp))
                                Text("Bookmarked", style = FikrType.ui(12, semibold = true), color = FikrColors.amberText)
                            }
                        }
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
                        "Long-press an ayah to bookmark it. Arabic: Tanzil Quran Text (tanzil.net). Translation of meaning: ${model.content.translation.translator}." +
                            if (RecitationService.isConfigured) " Recitation: Quran Foundation." else "",
                        style = FikrType.ui(12), color = FikrColors.inkSecondary,
                    )
                }
            }
        }
        toast?.let {
            Row(
                Modifier.align(Alignment.BottomCenter).navigationBarsPadding().padding(bottom = 24.dp)
                    .background(FikrColors.ink, CircleShape).padding(horizontal = 18.dp, vertical = 12.dp),
                verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(8.dp),
            ) {
                Icon(Icons.Filled.CheckCircle, contentDescription = null, tint = FikrColors.parchment, modifier = Modifier.size(18.dp))
                Text(it, style = FikrType.ui(15, semibold = true), color = FikrColors.parchment)
            }
        }
    }
}
