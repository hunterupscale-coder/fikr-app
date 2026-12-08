package com.fikrapp.app.ui.screens

import android.Manifest
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.provider.Settings
import androidx.activity.compose.BackHandler
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.ArrowBack
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.LinearProgressIndicator
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import com.fikrapp.app.FikrModel
import com.fikrapp.app.data.DailyGoal
import com.fikrapp.app.data.GateMode
import com.fikrapp.app.reminders.ReminderSettings
import com.fikrapp.app.data.ReadingPlan
import com.fikrapp.app.prayer.LocationHelper
import com.fikrapp.app.store.StoreManager
import com.fikrapp.app.ui.theme.ChoiceRow
import com.fikrapp.app.ui.theme.DawnMark
import com.fikrapp.app.ui.theme.Eyebrow
import com.fikrapp.app.ui.theme.FikrColors
import com.fikrapp.app.ui.theme.FikrType
import com.fikrapp.app.ui.theme.PrimaryButton
import kotlinx.coroutines.launch

private enum class Step { WELCOME, INTENTION, LANGUAGE, HARDEST_APP, ESTIMATE, MIRROR, MODE, PLAN, DAILY_GOAL, PRAYER, PRIVACY, PERMISSIONS, CHOOSE_APPS, REMINDER, FIRST_REFLECTION, PAYWALL }

/** Onboarding, mirroring the approved prototype and the iOS app. Every answer becomes a setting. */
@Composable
fun OnboardingFlow(model: FikrModel, store: StoreManager) {
    var stepIndex by rememberSaveable { mutableStateOf(0) }
    val step = Step.entries[stepIndex]
    fun next() { if (stepIndex < Step.entries.lastIndex) stepIndex++ }
    fun back() { if (stepIndex > 0) stepIndex-- }
    BackHandler(enabled = stepIndex > 0) { back() }
    @Suppress("UNUSED_VARIABLE") val refresh = model.permissionsVersion

    Box(Modifier.fillMaxSize().background(FikrColors.parchment)) {
        when (step) {
            Step.WELCOME -> Welcome(::next)
            Step.INTENTION -> Page("Your niyyah", "What brings you here?", "Choose all that apply. We'll remind you of it when it matters.",
                ctaEnabled = model.intentions.isNotEmpty(), onCta = ::next) {
                listOf("Be more present in salah", "Understand the Quran", "Scroll less", "Prepare for Ramadan", "Build a daily habit").forEach { option ->
                    ChoiceRow(option, isSelected = option in model.intentions) {
                        model.intentions = if (option in model.intentions) model.intentions - option else model.intentions + option
                    }
                }
            }
            Step.LANGUAGE -> Page("Your language", "Read the meaning in your language",
                "The Arabic is always shown. Choose the translation underneath — you can change it any time.", onCta = ::next) {
                model.content.translations.forEach { t ->
                    ChoiceRow(t.nativeName, "${t.language} · ${t.translator}", isSelected = model.translationCode == t.code) { model.translationCode = t.code }
                }
            }
            Step.HARDEST_APP -> Page("Your pull", "Which app pulls you in most?", "You'll choose the exact apps in a moment.", onCta = ::next) {
                listOf("Instagram", "TikTok", "YouTube", "Snapchat", "X", "Reddit", "Netflix", "Games").forEach { app ->
                    ChoiceRow(app, isSelected = model.hardestApp == app) { model.hardestApp = app }
                }
            }
            Step.ESTIMATE -> Page("Be honest", "Roughly how many hours a day are you on your phone?", onCta = ::next) {
                Row(Modifier.fillMaxWidth().padding(top = 48.dp), horizontalArrangement = Arrangement.Center, verticalAlignment = Alignment.CenterVertically) {
                    RoundStepper("−", "Fewer hours") { model.dailyHours = (model.dailyHours - 1).coerceAtLeast(1) }
                    Column(Modifier.padding(horizontal = 32.dp), horizontalAlignment = Alignment.CenterHorizontally) {
                        Text("${model.dailyHours}", style = FikrType.serif(96), color = FikrColors.ink)
                        Text("hours a day", style = FikrType.ui(15), color = FikrColors.inkSecondary)
                    }
                    RoundStepper("+", "More hours") { model.dailyHours = (model.dailyHours + 1).coerceAtMost(14) }
                }
            }
            Step.MIRROR -> Page("A gentle mirror", "At ${model.dailyHours} hours a day, that's about", cta = "Let's change that", onCta = ::next) {
                Text("%.1f years".format(model.dailyHours * 50 / 24.0), style = FikrType.serif(80), color = FikrColors.amberText)
                Text("of the next fifty.", style = FikrType.serif(30), color = FikrColors.ink)
                Column(
                    Modifier.fillMaxWidth().background(FikrColors.heroCard, RoundedCornerShape(24.dp)).padding(24.dp),
                    verticalArrangement = Arrangement.spacedBy(10.dp),
                ) {
                    Eyebrow("Now the hopeful part", FikrColors.gold)
                    Text("Just 5 minutes a day with the Quran is 30 hours a year of reflection — taken from the scroll, not from your life.",
                        style = FikrType.ui(18), color = FikrColors.heroText)
                }
            }
            Step.MODE -> Page("Your pace", "How firm should we be?", onCta = ::next) {
                GateMode.entries.forEach { ChoiceRow(it.title, it.summary, isSelected = model.mode == it) { model.mode = it } }
                Text("Hard day? You can always change this. No guilt.", style = FikrType.ui(14), color = FikrColors.inkSecondary)
            }
            Step.PLAN -> Page("Your reading", "What should each pause bring?", onCta = ::next) {
                ReadingPlan.entries.forEach { ChoiceRow(it.title, it.summary, isSelected = model.readingPlan == it) { model.readingPlan = it } }
                Text("The whole Quran is always free to read in the app, whichever you choose.", style = FikrType.ui(14), color = FikrColors.inkSecondary)
            }
            // The daily minimum: small on purpose. One portion always keeps the streak.
            Step.DAILY_GOAL -> Page("Your daily minimum", "How much each day?",
                "Pick something you can do on your busiest day. One portion always keeps your streak; the goal just fills a ring.",
                onCta = ::next) {
                DailyGoal.entries.forEach { goal ->
                    ChoiceRow(goal.title, goal.detail, isSelected = model.dailyGoal == goal) { model.dailyGoal = goal }
                }
                Text("“The most beloved deeds to Allah are those done consistently, even if small.” · Bukhari",
                    style = FikrType.ui(14), color = FikrColors.inkSecondary, modifier = Modifier.padding(top = 6.dp))
            }
            Step.PRAYER -> PrayerStep(model, ::next)
            Step.PRIVACY -> Page(null, "Private by design. That's a promise.", onCta = ::next) {
                listOf(
                    "Fikr sees which app is in front only to pause the apps you choose. That never leaves your phone.",
                    "Your reflections never leave your device.",
                    "No ads. No trackers. We never sell data. Ever.",
                ).forEach { Promise(it) }
            }
            Step.PERMISSIONS -> PermissionsStep(model, ::next)
            Step.CHOOSE_APPS -> Page("Choose apps", "Pick what to pause",
                "Select ${model.hardestApp} and anything else that pulls you away. You can change this anytime.",
                cta = if (model.blockedPackages.isEmpty()) "Choose at least one app" else "Continue (${model.blockedPackages.size} chosen)",
                ctaEnabled = model.blockedPackages.isNotEmpty(), onCta = ::next) {
                InlineAppPicker(model)
            }
            Step.REMINDER -> ReminderStep(model, ::next)
            Step.FIRST_REFLECTION -> ReaderScreen(
                model = model, portion = model.content.welcome, context = ReaderContext.ONBOARDING,
                onFinish = { next() }, onClose = { next() },
                // The first reflection is day one of the streak.
                onRead = { seconds -> model.recordOnboardingReading(model.content.welcome.ayat.size, seconds) },
            )
            Step.PAYWALL -> PaywallScreen(store, onboarding = true) { model.completeOnboarding() }
        }

        val showProgress = step != Step.WELCOME && step != Step.FIRST_REFLECTION && step != Step.PAYWALL
        if (showProgress) {
            Row(Modifier.fillMaxWidth().statusBarsPadding().padding(horizontal = 8.dp), verticalAlignment = Alignment.CenterVertically) {
                IconButton(onClick = ::back) { Icon(Icons.AutoMirrored.Filled.ArrowBack, contentDescription = "Back", tint = FikrColors.ink) }
                LinearProgressIndicator(
                    progress = { stepIndex.toFloat() / Step.REMINDER.ordinal },
                    modifier = Modifier.weight(1f).padding(end = 16.dp), color = FikrColors.amber, trackColor = FikrColors.line,
                )
            }
        }
    }
}

@Composable
private fun ReminderStep(model: FikrModel, next: () -> Unit) {
    // The notification permission also lets reminders open today's ayah.
    val askNotifications = rememberNotificationPermission { next() }
    val settings = model.reminderSettings
    Page("A daily nudge", "When should we remind you?",
        "One gentle reminder a day, plus an evening one only if you haven't read yet. You can change this anytime.",
        cta = if (settings.isEnabled) "Turn on reminders" else "Continue without reminders",
        onCta = { if (model.reminderSettings.isEnabled) askNotifications() else next() }) {
        listOf(ReminderSettings.Anchor.AFTER_FAJR, ReminderSettings.Anchor.AFTER_ISHA).forEach { anchor ->
            ChoiceRow(anchor.title, if (anchor == ReminderSettings.Anchor.AFTER_FAJR) "Start the day with the Quran" else "End the day with the Quran",
                isSelected = settings.isEnabled && settings.anchor == anchor) {
                model.reminderSettings = settings.copy(anchor = anchor, isEnabled = true)
            }
        }
        ChoiceRow("No reminders", isSelected = !settings.isEnabled) { model.reminderSettings = settings.copy(isEnabled = false) }
    }
}

@Composable
private fun Page(
    eyebrow: String?, title: String, subtitle: String? = null, cta: String = "Continue", ctaEnabled: Boolean = true,
    onCta: () -> Unit, content: @Composable ColumnScope.() -> Unit,
) {
    Column(Modifier.fillMaxSize().statusBarsPadding().navigationBarsPadding()) {
        Column(
            Modifier.weight(1f).verticalScroll(rememberScrollState()).padding(start = 24.dp, end = 24.dp, top = 64.dp, bottom = 24.dp),
            verticalArrangement = Arrangement.spacedBy(12.dp),
        ) {
            if (eyebrow != null) Eyebrow(eyebrow)
            Text(title, style = FikrType.serif(32), color = FikrColors.ink)
            if (subtitle != null) Text(subtitle, style = FikrType.ui(15), color = FikrColors.inkSecondary)
            Spacer(Modifier.height(4.dp))
            content()
        }
        Box(Modifier.padding(horizontal = 24.dp, vertical = 16.dp)) { PrimaryButton(cta, enabled = ctaEnabled, onClick = onCta) }
    }
}

@Composable
private fun Welcome(onBegin: () -> Unit) {
    Column(
        Modifier.fillMaxSize().statusBarsPadding().navigationBarsPadding().padding(horizontal = 28.dp, vertical = 16.dp),
        verticalArrangement = Arrangement.spacedBy(28.dp),
    ) {
        Spacer(Modifier.weight(1f))
        DawnMark(88.dp)
        Text("Pause with the Quran before you scroll.", style = FikrType.serif(44), color = FikrColors.ink)
        Text("When you open Instagram or TikTok, Fikr gives you a quiet minute with today's ayah first — Arabic, meaning, and one question to carry.",
            style = FikrType.ui(17), color = FikrColors.inkSecondary)
        Spacer(Modifier.weight(1f))
        Column(horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(14.dp)) {
            PrimaryButton("Begin", onClick = onBegin)
            Text("No account needed. The Quran is always free here.", style = FikrType.ui(14), color = FikrColors.inkSecondary, textAlign = TextAlign.Center)
        }
    }
}

@Composable
private fun RoundStepper(symbol: String, label: String, onClick: () -> Unit) {
    Box(Modifier.size(64.dp).background(FikrColors.card, CircleShape).border(1.dp, FikrColors.line, CircleShape), contentAlignment = Alignment.Center) {
        TextButton(onClick = onClick) { Text(symbol, style = FikrType.ui(28), color = FikrColors.ink) }
    }
}

@Composable
private fun Promise(text: String) {
    Row(horizontalArrangement = Arrangement.spacedBy(14.dp)) {
        Box(Modifier.padding(top = 8.dp).size(8.dp).background(FikrColors.amber, CircleShape))
        Text(text, style = FikrType.ui(16), color = FikrColors.ink)
    }
}

@Composable
private fun PrayerStep(model: FikrModel, next: () -> Unit) {
    val context = LocalContext.current
    val scope = rememberCoroutineScope()
    var locating by remember { mutableStateOf(false) }
    var failed by remember { mutableStateOf(false) }
    val settings = model.prayerSettings

    fun locateThenContinue() {
        scope.launch {
            locating = true
            val coordinate = LocationHelper.currentCoordinate(context)
            locating = false
            if (coordinate == null) { failed = true; return@launch }
            model.updatePrayerSettings { it.copy(latitude = coordinate.first, longitude = coordinate.second) }
            next()
        }
    }
    val permission = rememberLauncherForActivityResult(ActivityResultContracts.RequestPermission()) { granted ->
        if (granted) locateThenContinue() else failed = true
    }

    Page(
        "Prayer times", "Pause your apps when it's time to pray",
        "At each salah, your chosen apps pause with \"It's time for Dhuhr\". Tap \"I've prayed\" to continue.",
        cta = when {
            locating -> "Finding your location…"
            !settings.isEnabled || settings.hasLocation || failed -> "Continue"
            else -> "Allow location & continue"
        },
        ctaEnabled = !locating,
        onCta = {
            when {
                !settings.isEnabled || settings.hasLocation || failed -> next()
                LocationHelper.hasPermission(context) -> locateThenContinue()
                else -> permission.launch(Manifest.permission.ACCESS_COARSE_LOCATION)
            }
        },
    ) {
        ChoiceRow("Yes, pause at prayer times", "Recommended. Times are calculated on your phone.", isSelected = settings.isEnabled) {
            model.updatePrayerSettings { it.copy(isEnabled = true) }; failed = false
        }
        ChoiceRow("Not now", "You can turn it on later in Settings › Prayer times.", isSelected = !settings.isEnabled) {
            model.updatePrayerSettings { it.copy(isEnabled = false) }; failed = false
        }
        Text("Your approximate location is used once to calculate prayer times. It's rounded to about 1 km and never leaves your phone.",
            style = FikrType.ui(13), color = FikrColors.inkSecondary)
        if (failed) Text("Location wasn't allowed, so we can't calculate prayer times yet. Tap Continue to carry on — you can set it later in Settings › Prayer times.",
            style = FikrType.ui(14), color = FikrColors.amberText)
    }
}

/** Android has no Screen Time: Fikr needs Usage access and Display over other apps to pause apps. */
@Composable
private fun PermissionsStep(model: FikrModel, next: () -> Unit) {
    val context = LocalContext.current
    val notifications = rememberLauncherForActivityResult(ActivityResultContracts.RequestPermission()) { model.onResume() }
    LaunchedEffect(Unit) {
        if (Build.VERSION.SDK_INT >= 33) notifications.launch(Manifest.permission.POST_NOTIFICATIONS)
    }
    Page(
        "Two permissions", "To pause ${model.hardestApp}, Fikr needs two switches",
        "Android will open its settings for each. Find Fikr and turn it on, then come back.",
        cta = if (model.isPausingReady) "Continue" else "Allow both to continue",
        ctaEnabled = model.isPausingReady, onCta = next,
    ) {
        PermissionRow("Usage access", "Lets Fikr notice when you open an app you chose. Nothing leaves your phone.", model.hasUsageAccess) {
            context.startActivity(Intent(Settings.ACTION_USAGE_ACCESS_SETTINGS))
        }
        PermissionRow("Display over other apps", "Lets Fikr show the pause screen over that app.", model.canDrawOverlays) {
            context.startActivity(Intent(Settings.ACTION_MANAGE_OVERLAY_PERMISSION, Uri.parse("package:${context.packageName}")))
        }
        Text("What we can't do: see what you watch, read your messages, or send anything anywhere.",
            style = FikrType.ui(14), color = FikrColors.inkSecondary)
    }
}

@Composable
private fun InlineAppPicker(model: FikrModel) {
    val context = LocalContext.current
    var apps by remember { mutableStateOf<List<LaunchableApp>?>(null) }
    LaunchedEffect(Unit) { apps = loadLaunchableApps(context) }
    val list = apps ?: run { Text("Loading your apps…", style = FikrType.ui(15), color = FikrColors.inkSecondary); return }
    list.forEach { app ->
        ChoiceRow(app.label, isSelected = app.packageName in model.blockedPackages) {
            model.blockedPackages = if (app.packageName in model.blockedPackages) model.blockedPackages - app.packageName
            else model.blockedPackages + app.packageName
        }
    }
}
