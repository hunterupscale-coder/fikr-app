package com.fikrapp.app.ui.screens

import android.content.Intent
import android.net.Uri
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.material.icons.filled.Check
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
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
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.selected
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.style.TextDecoration
import androidx.compose.ui.unit.dp
import com.fikrapp.app.store.StoreManager
import com.fikrapp.app.ui.findActivity
import com.fikrapp.app.ui.theme.FikrColors
import com.fikrapp.app.ui.theme.FikrType
import com.fikrapp.app.ui.theme.PrimaryButton
import kotlinx.coroutines.launch

/** Where free-Plus requests and support mail go (same as iOS). */
const val SUPPORT_EMAIL = "hello@jiqmedia.com"

/**
 * Honest by design: visible "Continue free", lifetime first (no subscription needed), a trial
 * timeline, and free Plus for anyone who asks.
 */
@Composable
fun PaywallScreen(store: StoreManager, onboarding: Boolean = false, onDone: () -> Unit) {
    var selected by remember { mutableStateOf(StoreManager.ProductId.LIFETIME) }
    val scope = rememberCoroutineScope()
    val context = LocalContext.current

    LaunchedEffect(store.hasPlus) { if (store.hasPlus) onDone() }

    Column(Modifier.fillMaxSize().background(FikrColors.parchment).statusBarsPadding().navigationBarsPadding()) {
        Row(Modifier.fillMaxWidth().padding(horizontal = 12.dp)) {
            androidx.compose.foundation.layout.Spacer(Modifier.weight(1f))
            TextButton(onClick = onDone) {
                Text(if (onboarding) "Continue free" else "Close", style = FikrType.ui(15).copy(textDecoration = TextDecoration.Underline),
                    color = FikrColors.inkSecondary)
            }
        }
        Column(Modifier.weight(1f).verticalScroll(rememberScrollState()).padding(24.dp), verticalArrangement = Arrangement.spacedBy(16.dp)) {
            Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
                Text("The Quran is free in Fikr. Always.", style = FikrType.serif(32), color = FikrColors.ink)
                Text("Plus pays for the tools that pull you away from the scroll, and keeps Fikr free of ads.",
                    style = FikrType.ui(16), color = FikrColors.inkSecondary)
            }
            FeatureCard("Free for everyone, forever", FikrColors.sage, listOf(
                "All 114 surahs, in 11 languages",
                "An ayah for you every day",
                "Pausing your chosen apps, and at prayer times",
                "Your streak, reminders, Journal and challenges",
                "The streak widget",
            ))
            FeatureCard("Plus adds", FikrColors.amber, listOf(
                "Ramadan mode: 30-day khatm, iftar & suhoor times, a live countdown notification",
                "Open apps for 1 h, 2 h or the rest of the day after reading",
                "Take a break when you need one",
                "Recitation audio",
                "Today's ayah widget for your Home screen",
            ))
            Text("No ads. No selling your data. Your subscription keeps Fikr running, and keeps it free for those who can't pay.",
                style = FikrType.ui(14), color = FikrColors.inkSecondary)

            PlanRow(store, StoreManager.ProductId.LIFETIME, "Lifetime", "Pay once · no subscription", "$49.99", selected) { selected = it }
            PlanRow(store, StoreManager.ProductId.YEARLY, "Yearly", "7 days free, then billed yearly", "$24.99", selected) { selected = it }
            PlanRow(store, StoreManager.ProductId.MONTHLY, "Monthly", "Cancel anytime", "$3.99", selected) { selected = it }

            if (selected == StoreManager.ProductId.YEARLY) {
                Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    listOf("Today" to "Full access", "Day 5" to "We remind you", "Day 7" to "Billed, cancel anytime").forEach { (t, d) ->
                        Column(Modifier.weight(1f)) {
                            Text(t, style = FikrType.ui(12, semibold = true), color = FikrColors.ink)
                            Text(d, style = FikrType.ui(12), color = FikrColors.inkSecondary)
                        }
                    }
                }
            }
            // Nobody is turned away: free Plus on request, no questions.
            Column(
                Modifier.fillMaxWidth().background(FikrColors.sage.copy(alpha = 0.08f), RoundedCornerShape(18.dp)).padding(18.dp),
                verticalArrangement = Arrangement.spacedBy(8.dp),
            ) {
                Text("Can't afford Plus?", style = FikrType.ui(16, semibold = true), color = FikrColors.ink)
                Text("Ask, and we'll give it to you free. No questions, no proof.", style = FikrType.ui(14), color = FikrColors.inkSecondary)
                PillButton("Ask for free Plus", filled = false) {
                    runCatching {
                        context.startActivity(Intent(Intent.ACTION_SENDTO, Uri.parse("mailto:$SUPPORT_EMAIL?subject=Free%20Fikr%20Plus%20request")))
                    }
                }
            }
            store.lastError?.let { Text(it, style = FikrType.ui(14), color = FikrColors.amberText) }
            if (!store.isConfigured) Text("Purchases aren't set up in this build yet.", style = FikrType.ui(14), color = FikrColors.amberText)
        }
        Column(Modifier.padding(horizontal = 24.dp, vertical = 12.dp), horizontalAlignment = Alignment.CenterHorizontally) {
            PrimaryButton(
                when (selected) {
                    StoreManager.ProductId.YEARLY -> "Start 7-day free trial"
                    StoreManager.ProductId.MONTHLY -> "Subscribe monthly"
                    else -> "Get Plus for life"
                },
                enabled = !store.isPurchasing && store.prices.containsKey(selected),
            ) {
                val activity = context.findActivity() ?: return@PrimaryButton
                scope.launch { store.purchase(activity, selected) }
            }
            TextButton(onClick = { scope.launch { store.restore() } }) {
                Text("Restore purchases", style = FikrType.ui(13), color = FikrColors.inkSecondary)
            }
        }
    }
}

@Composable
private fun FeatureCard(title: String, tint: androidx.compose.ui.graphics.Color, items: List<String>) {
    val shape = RoundedCornerShape(18.dp)
    Column(
        Modifier.fillMaxWidth().background(FikrColors.card, shape).border(1.dp, FikrColors.line, shape).padding(18.dp),
        verticalArrangement = Arrangement.spacedBy(10.dp),
    ) {
        Text(title, style = FikrType.ui(15, semibold = true), color = if (tint == FikrColors.amber) FikrColors.amberText else FikrColors.sage)
        items.forEach { item ->
            Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                androidx.compose.material3.Icon(androidx.compose.material.icons.Icons.Filled.Check, contentDescription = null, tint = tint,
                    modifier = Modifier.padding(top = 3.dp).size(14.dp))
                Text(item, style = FikrType.ui(15), color = FikrColors.ink)
            }
        }
    }
}

@Composable
private fun PlanRow(store: StoreManager, id: String, name: String, note: String, fallback: String, selected: String, onSelect: (String) -> Unit) {
    val isSelected = selected == id
    val shape = RoundedCornerShape(16.dp)
    Row(
        Modifier.fillMaxWidth().heightIn(min = 60.dp)
            .background(FikrColors.card, shape)
            .border(2.dp, if (isSelected) FikrColors.ink else FikrColors.line, shape)
            .clickable(role = Role.RadioButton) { onSelect(id) }
            .semantics { this.selected = isSelected }
            .padding(horizontal = 18.dp, vertical = 10.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Column(Modifier.weight(1f)) {
            Text(name, style = FikrType.ui(16, semibold = true), color = FikrColors.ink)
            Text(note, style = FikrType.ui(13), color = FikrColors.inkSecondary)
        }
        Text(store.prices[id] ?: fallback, style = FikrType.ui(16, semibold = true), color = FikrColors.ink)
    }
}
