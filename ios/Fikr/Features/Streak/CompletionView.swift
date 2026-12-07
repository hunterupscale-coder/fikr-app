import SwiftUI
import UIKit

/// The moment after a reading: the sun rises, today's dot fills, and the day is named.
/// Milestones (3, 7, 30, 40, 100, 365 days) and a finished khatm get a bigger, golden moment.
struct CompletionView: View {
    let moment: AppModel.CompletionMoment
    let primaryTitle: String
    let secondaryTitle: String
    let onPrimary: () -> Void
    let onSecondary: () -> Void

    @EnvironmentObject private var model: AppModel
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var risen = false

    private var isBig: Bool { moment.milestone != nil || moment.completedKhatm }

    var body: some View {
        VStack(spacing: 0) {
            Spacer(minLength: 24)
            RisingSun(risen: risen, color: isBig ? .gold : .amber)
                .frame(width: 160, height: 90)
                .padding(.bottom, 28)

            VStack(spacing: 10) {
                if let eyebrow {
                    Eyebrow(text: eyebrow, color: .gold)
                }
                Text(title)
                    .font(TFont.serif(isBig ? 38 : 34, relativeTo: .largeTitle))
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                if let subtitle {
                    Text(subtitle)
                        .font(TFont.ui(16))
                        .foregroundStyle(Color.creamSecondary)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .opacity(risen ? 1 : 0)
            .padding(.horizontal, 8)

            WeekStrip(streak: model.streak, days: risen ? model.readingDays : daysBeforeToday,
                      excused: ReadingLog.shared.excusedDays(today: DayKey.today()), onNight: true)
                .padding(.top, 28)
                .padding(.horizontal, 8)

            if let intention = model.intentions.first {
                Text("Your intention: \(intention)")
                    .font(TFont.ui(14))
                    .foregroundStyle(Color.creamSecondary)
                    .padding(.top, 20)
                    .opacity(risen ? 1 : 0)
            }

            Spacer(minLength: 24)

            VStack(spacing: 4) {
                Text("رَّبِّ زِدْنِى عِلْمًا").font(TFont.quran(24))
                Text("My Lord, increase me in knowledge. · Ta-Ha 20:114")
                    .font(TFont.ui(13)).foregroundStyle(Color.creamSecondary)
                    .multilineTextAlignment(.center)
            }
            .opacity(risen ? 1 : 0)
            .padding(.bottom, 24)

            PrimaryButton(title: primaryTitle, surface: .night, action: onPrimary)
            SecondaryButton(title: secondaryTitle, surface: .night, action: onSecondary)
                .padding(.top, 4)
        }
        .padding(.horizontal, 24)
        .padding(.bottom, 16)
        .foregroundStyle(Color.cream)
        .background(
            RadialGradient(colors: [(isBig ? Color.gold : Color.amber).opacity(risen ? 0.22 : 0), .clear],
                           center: .init(x: 0.5, y: 0.2), startRadius: 0, endRadius: 420)
                .ignoresSafeArea()
        )
        .onAppear {
            UINotificationFeedbackGenerator().notificationOccurred(.success)
            if reduceMotion {
                withAnimation(.easeInOut(duration: 0.4)) { risen = true }
            } else {
                withAnimation(.spring(response: 1.1, dampingFraction: 0.85).delay(0.15)) { risen = true }
            }
        }
        .accessibilityElement(children: .contain)
    }

    /// Before the animation runs, today's dot is still empty so it can fill in.
    private var daysBeforeToday: [String: ReadingDay] {
        guard moment.isNewDay else { return model.readingDays }
        var days = model.readingDays
        days[DayKey.today()] = nil
        return days
    }

    private var eyebrow: String? {
        if moment.completedKhatm { return "Khatm complete" }
        if let m = moment.milestone { return m == 365 ? "A year with the Quran" : "\(m) days" }
        return nil
    }

    private var title: String {
        if moment.completedKhatm { return "You've read the whole Quran. MashaAllah." }
        if !moment.isNewDay { return "Another reading today" }
        return moment.day == 1 ? "Day 1 with the Quran" : "Day \(moment.day) with the Quran"
    }

    private var subtitle: String? {
        if moment.milestone != nil || moment.completedKhatm {
            return "“The most beloved deeds to Allah are those done consistently, even if small.” · Bukhari"
        }
        if !moment.isNewDay { return "Today already counts. This one is extra." }
        if moment.day == 1 { return "One small reading. Come back tomorrow for day 2." }
        return nil
    }
}

/// The brand's dawn: a sun rising over the horizon line.
private struct RisingSun: View {
    var risen: Bool
    var color: Color

    var body: some View {
        GeometryReader { proxy in
            let w = proxy.size.width, h = proxy.size.height
            let radius = w * 0.28
            ZStack {
                Circle()
                    .fill(color)
                    .frame(width: radius * 2, height: radius * 2)
                    .position(x: w / 2, y: h * 0.72 + (risen ? 0 : radius * 1.1))
                    .mask(Rectangle().frame(width: w, height: h * 0.72).position(x: w / 2, y: h * 0.36))
                Capsule().fill(Color.cream).frame(width: w * 0.8, height: 3).position(x: w / 2, y: h * 0.72)
                Capsule().fill(Color.cream.opacity(0.45)).frame(width: w * 0.5, height: 2.5).position(x: w / 2, y: h * 0.86)
                Capsule().fill(Color.cream.opacity(0.25)).frame(width: w * 0.3, height: 2.5).position(x: w / 2, y: h * 0.97)
            }
        }
        .accessibilityHidden(true)
    }
}
