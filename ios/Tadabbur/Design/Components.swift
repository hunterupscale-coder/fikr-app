import SwiftUI

/// The dawn-over-the-horizon mark from the brand board.
struct DawnMark: View {
    var size: CGFloat = 88
    var tile: Color = .ink
    var sun: Color = .amber
    var lines: Color = .parchment
    var showReflections = true

    var body: some View {
        Canvas { context, canvasSize in
            let s = canvasSize.width / 100
            let tileRect = CGRect(origin: .zero, size: canvasSize)
            context.fill(Path(roundedRect: tileRect, cornerRadius: 23 * s), with: .color(tile))

            var half = Path()
            half.addArc(center: CGPoint(x: 50 * s, y: 58 * s), radius: 18 * s,
                        startAngle: .degrees(180), endAngle: .degrees(0), clockwise: false)
            half.closeSubpath()
            context.fill(half, with: .color(sun))

            // (x1, x2, y, width, opacity) on the 100-unit grid
            var horizon: [(CGFloat, CGFloat, CGFloat, CGFloat, Double)] = [(22, 78, 58, 3, 1)]
            if showReflections {
                horizon.append((32, 68, 68, 2.5, 0.45))
                horizon.append((40, 60, 76, 2.5, 0.25))
            }
            for (x1, x2, y, width, opacity) in horizon {
                var p = Path()
                p.move(to: CGPoint(x: x1 * s, y: y * s))
                p.addLine(to: CGPoint(x: x2 * s, y: y * s))
                context.stroke(p, with: .color(lines.opacity(opacity)),
                               style: StrokeStyle(lineWidth: width * s, lineCap: .round))
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

struct PrimaryButton: View {
    let title: String
    var surface: Surface = .day
    var isEnabled = true
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(TFont.ui(17, weight: .semibold))
                .frame(maxWidth: .infinity, minHeight: 56)
                .foregroundStyle(surface.buttonText)
                .background(surface.buttonBackground.opacity(isEnabled ? 1 : 0.35),
                            in: RoundedRectangle(cornerRadius: surface == .day ? 28 : 16))
        }
        .disabled(!isEnabled)
    }
}

struct SecondaryButton: View {
    let title: String
    var surface: Surface = .day
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(TFont.ui(16))
                .frame(maxWidth: .infinity, minHeight: 50)
                .foregroundStyle(surface.text)
                .overlay(RoundedRectangle(cornerRadius: surface == .day ? 25 : 16).stroke(surface.line))
        }
    }
}

struct Eyebrow: View {
    let text: String
    var color: Color = .sage

    var body: some View {
        Text(text.uppercased())
            .font(TFont.ui(13, weight: .semibold, relativeTo: .caption))
            .tracking(1.2)
            .foregroundStyle(color)
    }
}

/// Selectable row used for intentions, apps, modes and reflections.
struct ChoiceRow: View {
    let title: String
    var subtitle: String?
    let isSelected: Bool
    var surface: Surface = .day
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(alignment: .center, spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(title).font(TFont.ui(16, weight: .medium))
                    if let subtitle {
                        Text(subtitle)
                            .font(TFont.ui(15))
                            .foregroundStyle(isSelected ? selectedText.opacity(0.8) : surface.secondary)
                            .multilineTextAlignment(.leading)
                    }
                }
                Spacer(minLength: 0)
                if isSelected { Image(systemName: "checkmark").font(.body.weight(.semibold)) }
            }
            .foregroundStyle(isSelected ? selectedText : surface.text)
            .padding(.horizontal, 18)
            .padding(.vertical, 16)
            .frame(maxWidth: .infinity, minHeight: 56, alignment: .leading)
            .background(isSelected ? selectedBackground : surface.card, in: RoundedRectangle(cornerRadius: 16))
            .overlay(RoundedRectangle(cornerRadius: 16).stroke(isSelected ? selectedBackground : surface.line))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private var selectedBackground: Color { surface == .day ? .ink : .gold }
    private var selectedText: Color { surface == .day ? .parchment : .midnight }
}

/// Arabic + translation block, respecting RTL for the Arabic.
struct AyahBlock: View {
    let portion: Portion
    var surface: Surface = .day
    var arabicSize: CGFloat = 28

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            if portion.showBismillah && portion.surahNumber != 9 {
                Text("بِسْمِ اللَّهِ الرَّحْمَٰنِ الرَّحِيمِ")
                    .font(TFont.quran(18))
                    .foregroundStyle(surface.secondary)
                    .frame(maxWidth: .infinity)
            }

            Text(arabicText)
                .font(TFont.quran(arabicSize))
                .lineSpacing(arabicSize * 0.6)
                .multilineTextAlignment(.trailing)
                .frame(maxWidth: .infinity, alignment: .trailing)
                .accessibilityLabel(Text(arabicText))

            Text(portion.ayat.map(\.translation).joined(separator: " "))
                .font(TFont.serif(20))
                .lineSpacing(5)

            Text("Translation of meaning · \(portion.translator)")
                .font(TFont.ui(12, relativeTo: .caption))
                .foregroundStyle(surface.secondary)
        }
        .foregroundStyle(surface.text)
    }

    /// Each ayah followed by its end marker, e.g. ﴿٢٨﴾
    private var arabicText: String {
        portion.ayat.map { "\($0.arabic) ﴿\(Self.arabicDigits($0.number))﴾" }.joined(separator: " ")
    }

    static func arabicDigits(_ n: Int) -> String {
        let digits = ["٠", "١", "٢", "٣", "٤", "٥", "٦", "٧", "٨", "٩"]
        return String(n).compactMap { $0.wholeNumberValue.map { digits[$0] } }.joined()
    }
}
