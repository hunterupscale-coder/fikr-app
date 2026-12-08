package com.fikrapp.app.ui.screens

import android.os.Build
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.layout.Box
import androidx.compose.material3.DropdownMenu
import androidx.compose.material3.DropdownMenuItem
import com.fikrapp.app.data.DailyGoal
import com.fikrapp.app.data.ExcusedPause
import com.fikrapp.app.data.StreakEngine
import com.fikrapp.app.reminders.ReminderSettings
import android.Manifest
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.provider.Settings
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.CheckCircle
import androidx.compose.material.icons.filled.ErrorOutline
import androidx.compose.material3.Checkbox
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.DropdownMenu
import androidx.compose.material3.DropdownMenuItem
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.Switch
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.ImageBitmap
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.unit.dp
import androidx.core.graphics.drawable.toBitmap
import androidx.navigation.NavController
import com.fikrapp.app.BuildConfig
import com.fikrapp.app.FikrModel
import com.fikrapp.app.audio.RecitationService
import com.fikrapp.app.data.FikrStore
import com.fikrapp.app.data.GateMode
import com.fikrapp.app.data.QuranPosition
import com.fikrapp.app.data.RamadanModeSetting
import com.fikrapp.app.data.ReadingPlan
import com.fikrapp.app.data.Salah
import com.fikrapp.app.prayer.LocationHelper
import com.fikrapp.app.prayer.PrayerCalculator
import com.fikrapp.app.store.StoreManager
import com.fikrapp.app.ui.Routes
import com.fikrapp.app.ui.theme.FikrColors
import com.fikrapp.app.ui.theme.FikrType
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import java.text.DateFormat
import java.util.Date

// MARK: - Building blocks

@Composable
fun SettingsPage(title: String, onBack: () -> Unit, content: @Composable ColumnScope.() -> Unit) {
    Column(Modifier.fillMaxSize().background(FikrColors.parchment)) {
        FikrTopBar(title, onBack)
        Column(
            Modifier.fillMaxSize().verticalScroll(rememberScrollState()).navigationBarsPadding().padding(bottom = 24.dp),
            content = content,
        )
    }
}

@Composable
fun SectionHeader(text: String) {
    Text(text.uppercase(), style = FikrType.ui(13, semibold = true), color = FikrColors.sage,
        modifier = Modifier.padding(start = 20.dp, end = 20.dp, top = 24.dp, bottom = 6.dp))
}

@Composable
fun Footnote(text: String, color: androidx.compose.ui.graphics.Color = FikrColors.inkSecondary) {
    Text(text, style = FikrType.ui(13), color = color, modifier = Modifier.padding(horizontal = 20.dp, vertical = 4.dp))
}

@Composable
fun SettingRow(title: String, value: String? = null, onClick: (() -> Unit)? = null) {
    Row(
        Modifier.fillMaxWidth().heightIn(min = 52.dp)
            .let { if (onClick != null) it.clickable(onClick = onClick) else it }
            .padding(horizontal = 20.dp, vertical = 10.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Text(title, style = FikrType.ui(16), color = if (onClick != null && value == null) FikrColors.sage else FikrColors.ink, modifier = Modifier.weight(1f))
        if (value != null) Text(value, style = FikrType.ui(15), color = FikrColors.inkSecondary)
    }
}

@Composable
fun SwitchRow(title: String, checked: Boolean, onChange: (Boolean) -> Unit) {
    Row(Modifier.fillMaxWidth().heightIn(min = 52.dp).padding(horizontal = 20.dp), verticalAlignment = Alignment.CenterVertically) {
        Text(title, style = FikrType.ui(16), color = FikrColors.ink, modifier = Modifier.weight(1f))
        Switch(checked = checked, onCheckedChange = onChange)
    }
}

/** A row that opens a menu of options. */
@Composable
fun <T> PickerRow(title: String, options: List<T>, selected: T, label: (T) -> String, onSelect: (T) -> Unit) {
    var open by remember { mutableStateOf(false) }
    Box {
        SettingRow(title, label(selected)) { open = true }
        DropdownMenu(expanded = open, onDismissRequest = { open = false }) {
            options.forEach { option ->
                DropdownMenuItem(text = { Text(label(option) + if (option == selected) "  ✓" else "") }, onClick = { onSelect(option); open = false })
            }
        }
    }
}

@Composable
fun StepperRow(title: String, value: Int, range: IntRange, format: (Int) -> String = { "$it" }, onChange: (Int) -> Unit) {
    Row(Modifier.fillMaxWidth().heightIn(min = 52.dp).padding(horizontal = 20.dp), verticalAlignment = Alignment.CenterVertically) {
        Text("$title: ${format(value)}", style = FikrType.ui(16), color = FikrColors.ink, modifier = Modifier.weight(1f))
        TextButton(onClick = { onChange((value - 1).coerceIn(range)) }, enabled = value > range.first) { Text("−", style = FikrType.ui(20)) }
        TextButton(onClick = { onChange((value + 1).coerceIn(range)) }, enabled = value < range.last) { Text("+", style = FikrType.ui(20)) }
    }
}

fun timeString(millis: Long): String = DateFormat.getTimeInstance(DateFormat.SHORT).format(Date(millis))

// MARK: - Settings

@Composable
fun SettingsScreen(model: FikrModel, store: StoreManager, nav: NavController) {
    val context = LocalContext.current
    @Suppress("UNUSED_VARIABLE") val refresh = model.permissionsVersion   // re-read permissions on return
    LaunchedEffect(Unit) { RecitationService.loadReciters() }

    SettingsPage("Settings", onBack = { nav.popBackStack() }) {
        SectionHeader("Pausing")
        SettingRow("Choose apps to pause", "${model.blockedPackages.size} chosen") { nav.navigate(Routes.APPS) }
        PickerRow("Mode", GateMode.entries, model.mode, { it.title }) { model.mode = it }
        Footnote(model.mode.summary)
        if (model.mode == GateMode.GENTLE) {
            PickerRow("After reading, open apps for", listOf(15, 30, 60, 120, FikrStore.REST_OF_DAY), model.effectiveUnlockMinutes,
                { FikrStore.unlockLabel(it) + if (model.isPlusUnlock(it) && !model.isPlus) " · Plus" else "" }) { minutes ->
                if (model.isPlusUnlock(minutes) && !model.isPlus) nav.navigate(Routes.PAYWALL) else model.unlockMinutes = minutes
            }
        }
        PermissionsSection(model, context)

        SectionHeader("Take a break")
        val openUntil = model.openUntil
        if (openUntil != null) {
            SettingRow("Apps open until", timeString(openUntil))
            SettingRow("Resume Fikr now") { model.endBreak() }
        } else {
            SettingRow("Take a break for 1 hour" + if (model.isPlus) "" else " · Plus") {
                if (model.isPlus) model.takeBreakHours(1) else nav.navigate(Routes.PAYWALL)
            }
            SettingRow("Take a break until tomorrow" + if (model.isPlus) "" else " · Plus") {
                if (model.isPlus) model.takeBreakUntilTomorrow() else nav.navigate(Routes.PAYWALL)
            }
        }
        Footnote("Opens your chosen apps without reading. Prayer-time pauses still apply.")

        ReminderSection(model)
        StreakSection(model, nav)

        SectionHeader("Prayer times")
        SettingRow("Pause at prayer times", if (model.prayerSettings.isEnabled) "On" else "Off") { nav.navigate(Routes.PRAYER) }

        SectionHeader("Ramadan")
        SettingRow("Ramadan mode", model.ramadanSetting.title) { nav.navigate(Routes.RAMADAN) }

        SectionHeader("Reading")
        PickerRow("Translation", model.content.translations, model.content.translations.first { it.code == model.translationCode },
            { "${it.nativeName} · ${it.translator}" }) { model.translationCode = it.code }
        if (RecitationService.isConfigured) {
            val reciters = RecitationService.reciters
            if (reciters.isEmpty()) SettingRow("Reciter", RecitationService.lastError ?: "Loading…")
            else PickerRow("Reciter", reciters, reciters.firstOrNull { it.id == model.reciterId } ?: reciters.first(), { it.title }) { model.reciterId = it.id }
        }
        PickerRow("Daily goal", DailyGoal.entries, model.dailyGoal, { it.title }) { model.dailyGoal = it }
        PickerRow("Each pause brings", ReadingPlan.entries, model.readingPlan, { it.title }) { model.readingPlan = it }
        if (model.readingPlan == ReadingPlan.KHATM) {
            StepperRow("Ayat per pause", model.ayatPerSession, 1..20) { model.ayatPerSession = it }
            Footnote("Next: ${model.todayPortion.reference}")
            SettingRow("Start the read-through again from Al-Fatiha") { model.khatmPosition = QuranPosition.START }
        }

        SectionHeader("Fikr Plus")
        if (store.hasPlus) SettingRow("Plus is active. Jazakallahu khairan.") else SettingRow("See Plus") { nav.navigate(Routes.PAYWALL) }
        if (BuildConfig.DEBUG) SwitchRow("Pretend Plus (testing only)", model.debugPretendPlus) { model.debugPretendPlus = it }

        SectionHeader("Support")
        SettingRow("Pause status & diagnostics") { nav.navigate(Routes.DIAGNOSTICS) }

        SectionHeader("Privacy")
        Footnote("Fikr sees which app is in front only to pause the apps you chose. That, your reflections and your location stay on this phone. No ads, no trackers.")
        SectionHeader("Content")
        Footnote("Arabic: Tanzil Quran Text (Uthmani 1.0.2), © Tanzil Project, CC BY 3.0, used verbatim — tanzil.net")
        Footnote("Translation: ${model.content.translation.language} — ${model.content.translation.translator}.")
    }
}

/** Asks for the notification permission (Android 13+); on older versions it's always granted. */
@Composable
fun rememberNotificationPermission(onResult: (Boolean) -> Unit = {}): () -> Unit {
    val launcher = rememberLauncherForActivityResult(ActivityResultContracts.RequestPermission()) { onResult(it) }
    return {
        if (Build.VERSION.SDK_INT >= 33) launcher.launch(android.Manifest.permission.POST_NOTIFICATIONS) else onResult(true)
    }
}

@Composable
private fun ReminderSection(model: FikrModel) {
    val context = LocalContext.current
    val settings = model.reminderSettings
    val askNotifications = rememberNotificationPermission()
    SectionHeader("Reminders")
    SwitchRow("Daily reminder", settings.isEnabled) { on ->
        if (on) askNotifications()
        model.reminderSettings = settings.copy(isEnabled = on)
    }
    if (settings.isEnabled) {
        PickerRow("When", ReminderSettings.Anchor.entries, settings.anchor, { it.title }) { model.reminderSettings = settings.copy(anchor = it) }
        if (settings.anchor == ReminderSettings.Anchor.CUSTOM) {
            SettingRow("Time", "%02d:%02d".format(settings.hour, settings.minute)) {
                android.app.TimePickerDialog(context, { _, h, m -> model.reminderSettings = model.reminderSettings.copy(hour = h, minute = m) },
                    settings.hour, settings.minute, android.text.format.DateFormat.is24HourFormat(context)).show()
            }
        }
        SwitchRow("Evening streak saver", settings.streakSaver) { model.reminderSettings = settings.copy(streakSaver = it) }
        SwitchRow("Al-Kahf on Fridays", settings.kahfFriday) { model.reminderSettings = settings.copy(kahfFriday = it) }
    }
    Footnote(
        if (settings.isEnabled) "At most two a day, and none once today's reading is done. The evening one comes at 9 pm. Al-Kahf comes at 10 am on Fridays."
        else "A gentle nudge for your daily reading. Never more than two a day."
    )
}

@Composable
private fun StreakSection(model: FikrModel, nav: NavController) {
    SectionHeader("Streak")
    val pause = model.excusedPause
    val last = model.excusedPauseLastDay
    if (pause != null && last != null) {
        SettingRow("Paused for ${pause.reason.title.lowercase()}", "until ${shortDay(last)}")
        SettingRow("End the pause") { model.endExcusedPause() }
    } else {
        var open by remember { mutableStateOf(false) }
        Box {
            SettingRow("Pause my streak") { open = true }
            DropdownMenu(expanded = open, onDismissRequest = { open = false }) {
                ExcusedPause.Reason.entries.forEach { reason ->
                    DropdownMenuItem(text = { Text(reason.title) }, onClick = { model.startExcusedPause(reason); open = false })
                }
            }
        }
    }
    SettingRow("Journal") { nav.navigate(Routes.JOURNAL) }
    SettingRow("Challenges") { nav.navigate(Routes.CHALLENGES) }
    Footnote("For days you can't read: menstruation, illness or travel. Up to ${StreakEngine.MAX_EXCUSED_DAYS} days. Your streak is kept and these days don't count against it.")
}

@Composable
private fun PermissionsSection(model: FikrModel, context: Context) {
    val notifications = rememberLauncherForActivityResult(ActivityResultContracts.RequestPermission()) { model.onResume() }
    SectionHeader("Permissions")
    PermissionRow("Usage access", "To notice when you open a chosen app", model.hasUsageAccess) {
        context.startActivity(Intent(Settings.ACTION_USAGE_ACCESS_SETTINGS))
    }
    PermissionRow("Display over other apps", "To show the pause screen", model.canDrawOverlays) {
        context.startActivity(Intent(Settings.ACTION_MANAGE_OVERLAY_PERMISSION, Uri.parse("package:${context.packageName}")))
    }
    if (Build.VERSION.SDK_INT >= 33) {
        val granted = context.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) == PackageManager.PERMISSION_GRANTED
        PermissionRow("Notifications", "Shows that Fikr is on (required by Android)", granted) {
            notifications.launch(Manifest.permission.POST_NOTIFICATIONS)
        }
    }
    SettingRow("Keep Fikr running (battery settings)") {
        runCatching { context.startActivity(Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS)) }
    }
    Footnote("Some phones stop background apps. If pausing stops working, set Fikr's battery usage to \"Unrestricted\".")
}

@Composable
fun PermissionRow(title: String, detail: String, granted: Boolean, onFix: () -> Unit) {
    Row(
        Modifier.fillMaxWidth().clickable(enabled = !granted, onClick = onFix).padding(horizontal = 20.dp, vertical = 10.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Icon(if (granted) Icons.Filled.CheckCircle else Icons.Filled.ErrorOutline, contentDescription = if (granted) "Allowed" else "Not allowed",
            tint = if (granted) FikrColors.sage else FikrColors.amberText, modifier = Modifier.size(22.dp))
        Column(Modifier.weight(1f).padding(start = 12.dp)) {
            Text(title, style = FikrType.ui(16), color = FikrColors.ink)
            Text(detail, style = FikrType.ui(13), color = FikrColors.inkSecondary)
        }
        if (!granted) Text("Allow", style = FikrType.ui(15, semibold = true), color = FikrColors.sage)
    }
}

// MARK: - App picker

data class LaunchableApp(val packageName: String, val label: String, val icon: ImageBitmap?)

/** Common distracting apps, listed first. */
val SUGGESTED_PACKAGES = listOf(
    "com.instagram.android", "com.zhiliaoapp.musically", "com.ss.android.ugc.trill", "com.google.android.youtube",
    "com.snapchat.android", "com.twitter.android", "com.facebook.katana", "com.reddit.frontpage", "com.netflix.mediaclient",
    "com.pinterest", "com.facebook.orca",
)

suspend fun loadLaunchableApps(context: Context): List<LaunchableApp> = withContext(Dispatchers.IO) {
    val pm = context.packageManager
    val intent = Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_LAUNCHER)
    @Suppress("DEPRECATION")
    pm.queryIntentActivities(intent, 0)
        .map { it.activityInfo.packageName to it }
        .distinctBy { it.first }
        .filter { it.first != context.packageName }
        .map { (pkg, info) ->
            LaunchableApp(pkg, info.loadLabel(pm).toString(),
                runCatching { info.loadIcon(pm).toBitmap(96, 96).asImageBitmap() }.getOrNull())
        }
        .sortedWith(compareBy<LaunchableApp> { if (it.packageName in SUGGESTED_PACKAGES) 0 else 1 }.thenBy { it.label.lowercase() })
}

@Composable
fun AppPickerScreen(model: FikrModel, onDone: () -> Unit) {
    val context = LocalContext.current
    var apps by remember { mutableStateOf<List<LaunchableApp>?>(null) }
    LaunchedEffect(Unit) { apps = loadLaunchableApps(context) }

    Column(Modifier.fillMaxSize().background(FikrColors.parchment)) {
        FikrTopBar("Choose apps to pause", onBack = onDone) {
            TextButton(onClick = onDone) { Text("Done", style = FikrType.ui(16, semibold = true), color = FikrColors.ink) }
        }
        val list = apps
        if (list == null) {
            Box(Modifier.fillMaxSize(), contentAlignment = Alignment.Center) { CircularProgressIndicator(color = FikrColors.ink) }
        } else {
            LazyColumn(Modifier.fillMaxSize().navigationBarsPadding()) {
                items(list, key = { it.packageName }) { app ->
                    val checked = app.packageName in model.blockedPackages
                    Row(
                        Modifier.fillMaxWidth().clickable {
                            model.blockedPackages = if (checked) model.blockedPackages - app.packageName else model.blockedPackages + app.packageName
                        }.padding(horizontal = 16.dp, vertical = 8.dp),
                        verticalAlignment = Alignment.CenterVertically,
                    ) {
                        if (app.icon != null) Image(app.icon, contentDescription = null, modifier = Modifier.size(40.dp))
                        else Box(Modifier.size(40.dp))
                        Text(app.label, style = FikrType.ui(16), color = FikrColors.ink, modifier = Modifier.weight(1f).padding(start = 14.dp))
                        Checkbox(checked = checked, onCheckedChange = null)
                    }
                    HorizontalDivider(color = FikrColors.line)
                }
            }
        }
    }
}

// MARK: - Prayer times

@Composable
fun PrayerSettingsScreen(model: FikrModel, nav: NavController) {
    val context = LocalContext.current
    val scope = rememberCoroutineScope()
    var locating by remember { mutableStateOf(false) }
    var failed by remember { mutableStateOf(false) }

    fun locate() {
        scope.launch {
            locating = true
            val coordinate = LocationHelper.currentCoordinate(context)
            failed = coordinate == null
            coordinate?.let { (lat, lon) -> model.updatePrayerSettings { it.copy(latitude = lat, longitude = lon) } }
            locating = false
        }
    }
    val permission = rememberLauncherForActivityResult(ActivityResultContracts.RequestPermission()) { granted ->
        if (granted) locate() else failed = true
    }
    fun requestLocation() {
        if (LocationHelper.hasPermission(context)) locate() else permission.launch(Manifest.permission.ACCESS_COARSE_LOCATION)
    }

    val settings = model.prayerSettings
    SettingsPage("Prayer times", onBack = { nav.popBackStack() }) {
        SwitchRow("Pause apps at prayer times", settings.isEnabled) { on ->
            model.updatePrayerSettings { it.copy(isEnabled = on) }
            if (on && !settings.hasLocation) requestLocation()
        }
        Footnote("At each prayer time your chosen apps pause with \"It's time for Dhuhr\". Tap \"I've prayed\" to continue.")

        SectionHeader("Location")
        SettingRow(if (settings.hasLocation) "Update my location" else "Use my location", if (locating) "Locating…" else null) { requestLocation() }
        if (settings.latitude != null && settings.longitude != null) Footnote("Set to %.2f, %.2f".format(settings.latitude, settings.longitude))
        if (failed) Footnote("Couldn't get your location. Allow location for Fikr in your phone's settings.", FikrColors.amberText)
        Footnote("Used only to calculate prayer times on this phone. Rounded to about 1 km and never sent anywhere.")

        SectionHeader("Calculation")
        PickerRow("Method", PrayerCalculator.methods, PrayerCalculator.methods.firstOrNull { it.first == settings.method } ?: PrayerCalculator.methods.first(),
            { it.second }) { m -> model.updatePrayerSettings { it.copy(method = m.first) } }
        SwitchRow("Hanafi Asr (later)", settings.hanafiAsr) { on -> model.updatePrayerSettings { it.copy(hanafiAsr = on) } }

        SectionHeader("Which prayers")
        PickerRow("Pause for", listOf(15, 20, 30, 45), settings.windowMinutes, { "$it minutes" }) { m -> model.updatePrayerSettings { it.copy(windowMinutes = m) } }
        Salah.entries.forEach { salah ->
            SwitchRow(salah.title, salah in settings.prayers) { on ->
                model.updatePrayerSettings { it.copy(prayers = if (on) it.prayers + salah else it.prayers - salah) }
            }
        }

        if (settings.hasLocation) {
            SectionHeader("Today")
            model.todaysPrayers.forEach { SettingRow(it.salah.title, timeString(it.time)) }
        }
    }
}

// MARK: - Ramadan

@Composable
fun RamadanSettingsScreen(model: FikrModel, nav: NavController) {
    SettingsPage("Ramadan", onBack = { nav.popBackStack() }) {
        if (!model.isPlus) {
            Footnote("Ramadan mode is part of Fikr Plus.")
            SettingRow("See Plus") { nav.navigate(Routes.PAYWALL) }
        }
        PickerRow("Ramadan mode", RamadanModeSetting.entries, model.ramadanSetting, { it.title }) { model.ramadanSetting = it }
        StepperRow("Hijri date adjustment", model.hijriOffset, -2..2, { if (it > 0) "+$it" else "$it" }) { model.hijriOffset = it }
        val status = model.ramadanStatus
        Footnote(
            when {
                status.day != null -> "Today is ${status.day} Ramadan."
                status.daysUntil != null && status.startMillis != null ->
                    "Ramadan in ${status.daysUntil} days (around ${DateFormat.getDateInstance(DateFormat.MEDIUM).format(Date(status.startMillis))})."
                else -> ""
            },
        )
        Footnote("Automatic follows the Umm al-Qura calendar. Adjust by a day or two to match moon sighting where you live.")

        SectionHeader("Ramadan khatm")
        SwitchRow("Ramadan khatm (one juz a day)", model.ramadanKhatm) { model.ramadanKhatm = it }
        if (model.ramadanKhatm) {
            StepperRow("Ayat per pause", model.ramadanAyatPerSession, 3..40) { model.ramadanAyatPerSession = it }
            Footnote("About 208 ayat a day completes the Quran in 30 days. Read more in the surah reader any time.")
            SettingRow("Start the khatm from Al-Fatiha") { model.startRamadanKhatm() }
        }
    }
}

// MARK: - Diagnostics

@Composable
fun DiagnosticsScreen(model: FikrModel, nav: NavController) {
    var tick by remember { mutableStateOf(0) }
    @Suppress("UNUSED_VARIABLE") val refresh = tick + model.permissionsVersion
    SettingsPage("Pause status", onBack = { nav.popBackStack() }) {
        SectionHeader("Right now")
        SettingRow("State", model.pauseState.summary)
        SettingRow("Usage access", if (model.hasUsageAccess) "Allowed" else "Not allowed")
        SettingRow("Display over apps", if (model.canDrawOverlays) "Allowed" else "Not allowed")
        SettingRow("Apps chosen", "${model.blockedPackages.size}")
        SettingRow("Mode", model.mode.title)
        SettingRow("Repair pause now") { model.onResume(); tick++ }

        SectionHeader("Prayer windows")
        val windows = model.store.prayerWindows
        if (!model.prayerSettings.isEnabled) Footnote("Prayer-time pauses are off.")
        else if (windows.isEmpty()) Footnote("No windows — set your location in Prayer times.")
        windows.forEach { w ->
            SettingRow(w.salah.title + if (model.store.hasPrayed(w)) "  ✓" else "",
                "${DateFormat.getDateTimeInstance(DateFormat.SHORT, DateFormat.SHORT).format(Date(w.start))} – ${timeString(w.end)}")
        }

        SectionHeader("Recent decisions")
        model.store.pauseEvents.forEach { Footnote(it) }
    }
}
