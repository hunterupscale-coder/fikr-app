package com.fikrapp.app.ui.theme

import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Check
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.material3.darkColorScheme
import androidx.compose.material3.lightColorScheme
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.selected
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.Font
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.fikrapp.app.R

/**
 * Brand colours from the approved brand board ("Fajr" day, "Layl" night). In dark mode the day
 * colours turn into the Layl palette, as on iOS, so the app stays on-brand. `isDark` is Compose
 * state set by [FikrTheme], so screens recompose when the system theme changes.
 */
object FikrColors {
    var isDark by mutableStateOf(false)
    private fun pick(light: Long, dark: Long) = Color(if (isDark) dark else light)

    val parchment get() = pick(0xFFF5EFE3, 0xFF0D1424)
    val card get() = pick(0xFFFBF8F1, 0xFF18223A)
    val ink get() = pick(0xFF1F2A2E, 0xFFEEE7D9)
    val inkSecondary get() = pick(0xFF4A5459, 0xFFC9C2B3)
    val amber = Color(0xFFC8874A)
    val amberText get() = pick(0xFF8A5420, 0xFFE2A56B)
    val sage get() = pick(0xFF56705F, 0xFF8DB39A)
    val line get() = pick(0xFFE3D9C6, 0xFF2A3550)
    /** The dark "Today" card: ink by day, a lifted indigo at night. */
    val heroCard get() = pick(0xFF1F2A2E, 0xFF22305A)
    val heroText = Color(0xFFF5EFE3)
    val midnight = Color(0xFF0D1424)
    val indigo = Color(0xFF18223A)
    val nightLine = Color(0xFF2A3550)
    val cream = Color(0xFFEEE7D9)
    val creamSecondary = Color(0xFFC9C2B3)
    val gold = Color(0xFFC9A85C)
}

object FikrType {
    val quranFamily = FontFamily(Font(R.font.amiri_quran))
    val serifFamily = FontFamily(Font(R.font.newsreader))
    val uiFamily = FontFamily(Font(R.font.inter, FontWeight.Normal), Font(R.font.inter, FontWeight.SemiBold), Font(R.font.inter, FontWeight.Bold))

    fun quran(size: Int) = TextStyle(fontFamily = quranFamily, fontSize = size.sp, lineHeight = (size * 2.0).sp)
    fun serif(size: Int) = TextStyle(fontFamily = serifFamily, fontSize = size.sp, lineHeight = (size * 1.35).sp)
    fun ui(size: Int, bold: Boolean = false, semibold: Boolean = false) = TextStyle(
        fontFamily = uiFamily, fontSize = size.sp, lineHeight = (size * 1.4).sp,
        fontWeight = when { bold -> FontWeight.Bold; semibold -> FontWeight.SemiBold; else -> FontWeight.Normal },
    )
}

/** Light (Fajr) or night (Layl) surface. DAY follows dark mode; NIGHT is always night. */
enum class Surface {
    DAY, NIGHT;

    private val day get() = this == DAY
    val background get() = if (day) FikrColors.parchment else FikrColors.midnight
    val text get() = if (day) FikrColors.ink else FikrColors.cream
    val secondary get() = if (day) FikrColors.inkSecondary else FikrColors.creamSecondary
    val card get() = if (day) FikrColors.card else FikrColors.indigo
    val line get() = if (day) FikrColors.line else FikrColors.nightLine
    val accent get() = if (day) FikrColors.amber else FikrColors.gold
    val buttonBackground get() = if (day) FikrColors.ink else FikrColors.gold
    val buttonText get() = if (day) FikrColors.parchment else FikrColors.midnight
}

@Composable
fun FikrTheme(content: @Composable () -> Unit) {
    val dark = isSystemInDarkTheme()
    if (FikrColors.isDark != dark) FikrColors.isDark = dark
    MaterialTheme(
        colorScheme = if (dark) darkColorScheme(
            primary = FikrColors.ink, onPrimary = FikrColors.parchment, background = FikrColors.parchment,
            surface = FikrColors.card, onSurface = FikrColors.ink, onBackground = FikrColors.ink, secondary = FikrColors.sage,
            surfaceVariant = FikrColors.card, onSurfaceVariant = FikrColors.inkSecondary, outline = FikrColors.line,
        ) else lightColorScheme(
            primary = FikrColors.ink, onPrimary = FikrColors.parchment, background = FikrColors.parchment,
            surface = FikrColors.parchment, onSurface = FikrColors.ink, secondary = FikrColors.sage,
        ),
        content = content,
    )
}

/** The dawn-over-the-horizon brand mark. */
@Composable
fun DawnMark(
    size: Dp = 88.dp, tile: Color = FikrColors.ink, sun: Color = FikrColors.amber,
    lines: Color = FikrColors.parchment, showReflections: Boolean = true,
) {
    Canvas(Modifier.size(size)) {
        val s = this.size.width / 100f
        drawRoundRect(tile, cornerRadius = CornerRadius(23 * s, 23 * s))
        drawArc(sun, 180f, 180f, useCenter = true, topLeft = Offset(32 * s, 40 * s), size = Size(36 * s, 36 * s))
        fun line(x1: Float, x2: Float, y: Float, w: Float, alpha: Float) =
            drawLine(lines.copy(alpha = alpha), Offset(x1 * s, y * s), Offset(x2 * s, y * s), strokeWidth = w * s, cap = StrokeCap.Round)
        line(22f, 78f, 58f, 3f, 1f)
        if (showReflections) {
            line(32f, 68f, 68f, 2.5f, 0.45f)
            line(40f, 60f, 76f, 2.5f, 0.25f)
        }
    }
}

@Composable
fun PrimaryButton(title: String, surface: Surface = Surface.DAY, enabled: Boolean = true, onClick: () -> Unit) {
    Button(
        onClick = onClick, enabled = enabled,
        modifier = Modifier.fillMaxWidth().heightIn(min = 56.dp),
        shape = RoundedCornerShape(if (surface == Surface.DAY) 28.dp else 16.dp),
        colors = ButtonDefaults.buttonColors(
            containerColor = surface.buttonBackground, contentColor = surface.buttonText,
            disabledContainerColor = surface.buttonBackground.copy(alpha = 0.35f), disabledContentColor = surface.buttonText,
        ),
    ) { Text(title, style = FikrType.ui(17, semibold = true)) }
}

@Composable
fun SecondaryButton(title: String, surface: Surface = Surface.DAY, onClick: () -> Unit) {
    OutlinedButton(
        onClick = onClick, modifier = Modifier.fillMaxWidth().heightIn(min = 50.dp),
        shape = RoundedCornerShape(if (surface == Surface.DAY) 25.dp else 16.dp),
        border = BorderStroke(1.dp, surface.line),
        colors = ButtonDefaults.outlinedButtonColors(contentColor = surface.text),
    ) { Text(title, style = FikrType.ui(16)) }
}

@Composable
fun SecondaryTextButton(title: String, surface: Surface = Surface.DAY, onClick: () -> Unit) {
    TextButton(onClick = onClick, modifier = Modifier.fillMaxWidth().heightIn(min = 50.dp)) {
        Text(title, style = FikrType.ui(16), color = surface.text)
    }
}

@Composable
fun Eyebrow(text: String, color: Color = FikrColors.sage) {
    Text(text.uppercase(), style = FikrType.ui(13, semibold = true).copy(letterSpacing = 1.2.sp), color = color)
}

/** Selectable row used for intentions, apps, modes, plans and reflections. */
@Composable
fun ChoiceRow(title: String, subtitle: String? = null, isSelected: Boolean, surface: Surface = Surface.DAY, onClick: () -> Unit) {
    val selectedBg = if (surface == Surface.DAY) FikrColors.ink else FikrColors.gold
    val selectedText = if (surface == Surface.DAY) FikrColors.parchment else FikrColors.midnight
    val shape = RoundedCornerShape(16.dp)
    Row(
        modifier = Modifier
            .fillMaxWidth()
            .heightIn(min = 56.dp)
            .background(if (isSelected) selectedBg else surface.card, shape)
            .border(1.dp, if (isSelected) selectedBg else surface.line, shape)
            .clickable(role = Role.Button, onClick = onClick)
            .semantics { selected = isSelected }
            .padding(horizontal = 18.dp, vertical = 14.dp),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(12.dp),
    ) {
        Column(Modifier.weight(1f)) {
            Text(title, style = FikrType.ui(16, semibold = true), color = if (isSelected) selectedText else surface.text)
            if (subtitle != null) {
                Text(subtitle, style = FikrType.ui(15), color = if (isSelected) selectedText.copy(alpha = 0.8f) else surface.secondary)
            }
        }
        if (isSelected) Icon(Icons.Filled.Check, contentDescription = null, tint = selectedText)
    }
}

/** Card container used across Home and Settings. */
@Composable
fun FikrCard(modifier: Modifier = Modifier, background: Color = FikrColors.card, border: Color? = FikrColors.line, content: @Composable () -> Unit) {
    val shape = RoundedCornerShape(18.dp)
    Column(
        modifier = modifier.fillMaxWidth().background(background, shape)
            .let { if (border != null) it.border(1.dp, border, shape) else it }
            .padding(18.dp),
        verticalArrangement = Arrangement.spacedBy(10.dp),
    ) { content() }
}
