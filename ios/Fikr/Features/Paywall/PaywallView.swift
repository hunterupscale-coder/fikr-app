import SwiftUI
import StoreKit

/// "The Quran is free in Fikr. Always." Plus pays for the tools around it and keeps the app ad-free.
/// Honest by design: visible "Continue free", lifetime first (no subscription needed), trial timeline,
/// and free Plus on request for anyone who can't pay.
struct PaywallView: View {
    enum Context { case onboarding, settings }

    let context: Context
    let onDone: () -> Void

    @EnvironmentObject private var store: StoreManager
    @State private var selectedID = StoreManager.ProductID.lifetime
    @State private var isPurchasing = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Spacer()
                Button(context == .onboarding ? "Continue free" : "Close", action: onDone)
                    .font(TFont.ui(15))
                    .underline()
                    .foregroundStyle(Color.inkSecondary)
                    .frame(minHeight: 44)
            }
            .padding(.horizontal, 24)

            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("The Quran is free in Fikr. Always.")
                            .font(TFont.serif(32, relativeTo: .largeTitle))
                        Text("Plus pays for the tools that pull you away from the scroll, and keeps Fikr free of ads.")
                            .font(TFont.ui(16)).foregroundStyle(Color.inkSecondary)
                    }

                    featureCard(title: "Free for everyone, forever", tint: .sage, items: [
                        "All 114 surahs, in 11 languages",
                        "An ayah for you every day",
                        "Pausing your chosen apps, and at prayer times",
                        "Your streak, reminders, Journal and challenges",
                        "The streak widget"
                    ])

                    featureCard(title: "Plus adds", tint: .amber, items: [
                        "Ramadan mode: 30-day khatm, iftar & suhoor times, Lock Screen countdown",
                        "Open apps for 1 h, 2 h or the rest of the day after reading",
                        "Take a break when you need one",
                        "Recitation audio",
                        "Ayah widgets for Home & Lock Screen"
                    ])

                    Text("No ads. No selling your data. Your subscription keeps Fikr running, and keeps it free for those who can't pay.")
                        .font(TFont.ui(14)).foregroundStyle(Color.inkSecondary)

                    VStack(spacing: 8) {
                        planRow(id: StoreManager.ProductID.lifetime, name: "Lifetime", note: "Pay once · no subscription", fallbackPrice: "$49.99")
                        planRow(id: StoreManager.ProductID.yearly, name: "Yearly", note: "7 days free, then billed yearly", fallbackPrice: "$24.99")
                        planRow(id: StoreManager.ProductID.monthly, name: "Monthly", note: "Cancel anytime", fallbackPrice: "$3.99")
                    }

                    if selectedID == StoreManager.ProductID.yearly {
                        HStack(alignment: .top) {
                            timelineItem("Today", "Full access")
                            timelineItem("Day 5", "We remind you")
                            timelineItem("Day 7", "Billed, cancel anytime")
                        }
                    }

                    freePlusCard

                    if let error = store.lastError {
                        Text(error).font(TFont.ui(14)).foregroundStyle(Color.amberText)
                    }
                }
                .padding(24)
            }

            VStack(spacing: 6) {
                PrimaryButton(title: ctaTitle, isEnabled: !isPurchasing && store.plan(selectedID) != nil) {
                    Task { await buy() }
                }
                Button("Restore purchases") { Task { await store.restore() } }
                    .font(TFont.ui(13))
                    .foregroundStyle(Color.inkSecondary)
                    .frame(minHeight: 44)
                Text("Subscriptions renew automatically unless cancelled at least 24 hours before the end of the period. Manage or cancel in Settings › Apple ID › Subscriptions.")
                    .font(TFont.ui(11))
                    .foregroundStyle(Color.inkSecondary)
                    .multilineTextAlignment(.center)
                HStack(spacing: 16) {
                    Link("Terms of Use", destination: AppConfig.termsURL)
                    Link("Privacy Policy", destination: AppConfig.privacyURL)
                }
                .font(TFont.ui(12))
                .foregroundStyle(Color.inkSecondary)
                .frame(minHeight: 32)
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 12)
        }
        .background(Color.parchment.ignoresSafeArea())
        .foregroundStyle(Color.ink)
        .onChange(of: store.hasPlus) { hasPlus in
            if hasPlus { onDone() }
        }
    }

    private var ctaTitle: String {
        switch selectedID {
        case StoreManager.ProductID.yearly: return "Start 7-day free trial"
        case StoreManager.ProductID.monthly: return "Subscribe monthly"
        default: return "Get Plus for life"
        }
    }

    /// Nobody is turned away: free Plus on request, no questions.
    private var freePlusCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Can't afford Plus?").font(TFont.ui(16, weight: .semibold))
            Text("Ask, and we'll give it to you free. No questions, no proof.")
                .font(TFont.ui(14)).foregroundStyle(Color.inkSecondary)
            Link(destination: AppConfig.freePlusRequestURL) {
                Text("Ask for free Plus")
                    .font(TFont.ui(15, weight: .semibold))
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .foregroundStyle(Color.sage)
                    .overlay(Capsule().stroke(Color.sage))
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.sage.opacity(0.08), in: RoundedRectangle(cornerRadius: 18))
    }

    private func featureCard(title: String, tint: Color, items: [String]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title).font(TFont.ui(15, weight: .semibold)).foregroundStyle(tint == .amber ? Color.amberText : Color.sage)
            ForEach(items, id: \.self) { item in
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Image(systemName: "checkmark").font(.system(size: 12, weight: .bold)).foregroundStyle(tint)
                    Text(item).font(TFont.ui(15)).fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.card, in: RoundedRectangle(cornerRadius: 18))
        .overlay(RoundedRectangle(cornerRadius: 18).stroke(Color.line))
    }

    private func planRow(id: String, name: String, note: String, fallbackPrice: String) -> some View {
        let isSelected = selectedID == id
        let price = store.plan(id)?.displayPrice ?? fallbackPrice
        return Button { selectedID = id } label: {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(name).font(TFont.ui(16, weight: .semibold))
                    Text(note).font(TFont.ui(13)).foregroundStyle(Color.inkSecondary)
                }
                Spacer()
                Text(price).font(TFont.ui(16, weight: .semibold))
            }
            .padding(.horizontal, 18)
            .frame(minHeight: 60)
            .background(Color.card, in: RoundedRectangle(cornerRadius: 16))
            .overlay(RoundedRectangle(cornerRadius: 16).stroke(isSelected ? Color.ink : Color.line, lineWidth: 2))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private func timelineItem(_ title: String, _ detail: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(TFont.ui(12, weight: .semibold))
            Text(detail).font(TFont.ui(12)).foregroundStyle(Color.inkSecondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func buy() async {
        isPurchasing = true
        _ = await store.purchase(selectedID)
        isPurchasing = false
    }
}

enum AppConfig {
    static let supportEmail = "hello@jiqmedia.com"
    static let privacyURL = URL(string: "https://hunterupscale-coder.github.io/fikr-app/privacy.html")!
    static let termsURL = URL(string: "https://hunterupscale-coder.github.io/fikr-app/terms.html")!
    static var freePlusRequestURL: URL {
        URL(string: "mailto:\(supportEmail)?subject=Free%20Fikr%20Plus%20request")!
    }
}
