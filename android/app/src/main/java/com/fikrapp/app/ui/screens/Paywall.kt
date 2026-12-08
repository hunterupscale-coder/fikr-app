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

/** TODO before release: replace with the real support address. */
const val SUPPORT_EMAIL = "support@example.com"

/** "The Quran is always free. Plus supports the tools around it." */
@Composable
fun PaywallScreen(store: StoreManager, onboarding: Boolean = false, onDone: () -> Unit) {
    var selected by remember { mutableStateOf(StoreManager.ProductId.YEARLY) }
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
            Text("The Quran is always free. Plus supports the tools around it.", style = FikrType.serif(30), color = FikrColors.ink)
            Text("Free forever: the full Quran in 11 languages, an ayah for you each day, pausing your chosen apps, prayer-time pauses",
                style = FikrType.ui(15), color = FikrColors.ink)
            Text("Plus: Ramadan mode (30-day khatm, juz goals, iftar & suhoor times) · open apps for 1 h, 2 h or the rest of the day after reading · Take a break · Home-screen widget · recitation audio",
                style = FikrType.ui(15), color = FikrColors.ink)

            PlanRow(store, StoreManager.ProductId.YEARLY, "Yearly", "7 days free, then billed yearly", "$24.99", selected) { selected = it }
            PlanRow(store, StoreManager.ProductId.MONTHLY, "Monthly", "Cancel anytime", "$3.99", selected) { selected = it }
            PlanRow(store, StoreManager.ProductId.LIFETIME, "Lifetime", "Pay once, keep Plus forever", "$49.99", selected) { selected = it }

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
            store.lastError?.let { Text(it, style = FikrType.ui(14), color = FikrColors.amberText) }
            if (!store.isConfigured) Text("Purchases aren't set up in this build yet.", style = FikrType.ui(14), color = FikrColors.amberText)
        }
        Column(Modifier.padding(horizontal = 24.dp, vertical = 12.dp), horizontalAlignment = Alignment.CenterHorizontally) {
            PrimaryButton(
                when (selected) {
                    StoreManager.ProductId.YEARLY -> "Start 7-day free trial"
                    StoreManager.ProductId.MONTHLY -> "Subscribe monthly"
                    else -> "Get Lifetime Plus"
                },
                enabled = !store.isPurchasing && store.prices.containsKey(selected),
            ) {
                val activity = context.findActivity() ?: return@PrimaryButton
                scope.launch { store.purchase(activity, selected) }
            }
            TextButton(onClick = {
                runCatching {
                    context.startActivity(Intent(Intent.ACTION_SENDTO, Uri.parse("mailto:$SUPPORT_EMAIL?subject=Free%20Fikr%20Plus%20request")))
                }
            }) {
                Text("Can't afford it? Get Plus free — just ask", style = FikrType.ui(14).copy(textDecoration = TextDecoration.Underline), color = FikrColors.sage)
            }
            TextButton(onClick = { scope.launch { store.restore() } }) {
                Text("Restore purchases", style = FikrType.ui(13), color = FikrColors.inkSecondary)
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
