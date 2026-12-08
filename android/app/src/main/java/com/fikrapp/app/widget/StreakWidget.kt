package com.fikrapp.app.widget

import android.content.Context
import android.content.Intent
import androidx.compose.runtime.Composable
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.glance.GlanceId
import androidx.glance.GlanceModifier
import androidx.glance.action.clickable
import androidx.glance.appwidget.GlanceAppWidget
import androidx.glance.appwidget.GlanceAppWidgetReceiver
import androidx.glance.appwidget.action.actionStartActivity
import androidx.glance.appwidget.cornerRadius
import androidx.glance.appwidget.provideContent
import androidx.glance.background
import androidx.glance.layout.Alignment
import androidx.glance.layout.Box
import androidx.glance.layout.Column
import androidx.glance.layout.Row
import androidx.glance.layout.Spacer
import androidx.glance.layout.fillMaxSize
import androidx.glance.layout.padding
import androidx.glance.layout.size
import androidx.glance.layout.width
import androidx.glance.semantics.contentDescription
import androidx.glance.semantics.semantics
import androidx.glance.text.FontFamily
import androidx.glance.text.FontWeight
import androidx.glance.text.Text
import androidx.glance.text.TextStyle
import androidx.glance.unit.ColorProvider
import com.fikrapp.app.MainActivity
import com.fikrapp.app.data.DayMath
import com.fikrapp.app.data.FikrStore
import java.util.Calendar

/** Home-screen streak: days with the Quran and this week at a glance. Free, like on iOS. */
class StreakWidget : GlanceAppWidget() {
    override suspend fun provideGlance(context: Context, id: GlanceId) {
        val store = FikrStore(context)
        val today = DayMath.today()
        val readDays = store.streakReadDays
        val isTodayRead = today in readDays
        // The count is from the last time the app worked out the streak (grace days can still hold it).
        val current = store.streakCurrent
        val isEvening = Calendar.getInstance().get(Calendar.HOUR_OF_DAY) >= 19
        val week = (6 downTo 0).map { DayMath.adding(-it, today) }
        val open = Intent(context, MainActivity::class.java)
            .putExtra(MainActivity.EXTRA_OPEN_READER, true)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP)
        provideContent { Content(current, isTodayRead, isEvening, week, readDays, today, open) }
    }

    @Composable
    private fun Content(current: Int, isTodayRead: Boolean, isEvening: Boolean, week: List<String>, read: Set<String>,
                        today: String, open: Intent) {
        val parchment = Color(0xFFF5EFE3)
        val ink = ColorProvider(Color(0xFF1F2A2E))
        val inkSecondary = ColorProvider(Color(0xFF4A5459))
        val sage = Color(0xFF56705F)
        val amber = Color(0xFFC8874A)
        val line = Color(0xFFE3D9C6)
        val status = when {
            isTodayRead -> "Today is done ✓"
            isEvening -> "A minute before the day ends"
            current == 0 -> "One ayah starts it"
            else -> "Today's ayah is waiting"
        }
        Column(
            GlanceModifier.fillMaxSize().background(parchment).cornerRadius(20.dp).padding(14.dp)
                .clickable(actionStartActivity(open))
                .semantics { contentDescription = "$current days with the Quran. $status" },
        ) {
            Row(verticalAlignment = Alignment.Bottom) {
                Text("$current", style = TextStyle(color = ink, fontSize = 38.sp, fontFamily = FontFamily.Serif))
                Spacer(GlanceModifier.width(4.dp))
                Text(if (current == 1) "day" else "days", style = TextStyle(color = inkSecondary, fontSize = 12.sp, fontWeight = FontWeight.Medium),
                    modifier = GlanceModifier.padding(bottom = 8.dp))
            }
            Text(status, maxLines = 2, style = TextStyle(
                color = ColorProvider(if (isTodayRead) sage else if (isEvening) amber else Color(0xFF4A5459)),
                fontSize = 11.sp, fontWeight = FontWeight.Medium,
            ))
            Spacer(GlanceModifier.defaultWeight())
            Row {
                week.forEach { day ->
                    val isRead = day in read
                    // A filled dot for a day read; an amber ring for today, a faint one otherwise.
                    Box(
                        GlanceModifier.size(13.dp).cornerRadius(7.dp)
                            .background(if (isRead) sage else if (day == today) amber else line),
                        contentAlignment = Alignment.Center,
                    ) {
                        if (!isRead) Box(GlanceModifier.size(10.dp).cornerRadius(5.dp).background(parchment)) {}
                    }
                    Spacer(GlanceModifier.width(4.dp))
                }
            }
        }
    }
}

class StreakWidgetReceiver : GlanceAppWidgetReceiver() {
    override val glanceAppWidget: GlanceAppWidget = StreakWidget()
}
