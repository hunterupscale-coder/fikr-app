import SwiftUI

/// A gentle invitation to Plus, shown only after the app has helped: once a 7-day streak is reached.
/// "Not now" hides it for 30 days. Never shown during the Ramadan invitation, or to Plus members.
struct SupportCard: View {
    @EnvironmentObject private var model: AppModel
    @AppStorage("supportCardDismissedOn") private var dismissedOn = ""
    @State private var isShowingPaywall = false

    static let snoozeDays = 30

    private var isVisible: Bool {
        guard !model.isPlus, !model.shouldOfferRamadanPlus, model.streak.best >= 7 else { return false }
        guard !dismissedOn.isEmpty else { return true }
        return DayMath.days(from: dismissedOn, to: DayKey.today()) >= Self.snoozeDays
    }

    var body: some View {
        if isVisible {
            VStack(alignment: .leading, spacing: 10) {
                Eyebrow(text: "Your best streak: \(model.streak.best) days", color: .sage)
                Text("If Fikr is helping, help keep it going.")
                    .font(TFont.serif(22, relativeTo: .title2))
                    .fixedSize(horizontal: false, vertical: true)
                Text("The Quran stays free here, always. Plus keeps Fikr free of ads, and lets us give it free to anyone who can't afford it.")
                    .font(TFont.ui(15)).foregroundStyle(Color.inkSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 10) {
                    Button {
                        Analytics.signal("Paywall.opened", ["from": "supportCard"])
                        isShowingPaywall = true
                    } label: {
                        Text("See Plus")
                            .font(TFont.ui(15, weight: .semibold))
                            .frame(maxWidth: .infinity, minHeight: 44)
                            .foregroundStyle(Color.parchment)
                            .background(Color.sage, in: Capsule())
                    }
                    Button { dismissedOn = DayKey.today() } label: {
                        Text("Not now")
                            .font(TFont.ui(15, weight: .semibold))
                            .frame(maxWidth: .infinity, minHeight: 44)
                            .foregroundStyle(Color.inkSecondary)
                            .overlay(Capsule().stroke(Color.line))
                    }
                }
            }
            .padding(20)
            .background(Color.card, in: RoundedRectangle(cornerRadius: 24))
            .overlay(RoundedRectangle(cornerRadius: 24).stroke(Color.line))
            .sheet(isPresented: $isShowingPaywall) {
                PaywallView(context: .settings) { isShowingPaywall = false }
            }
        }
    }
}
