import SwiftUI
import StoreKit

/// "The Quran is always free. Plus supports the tools around it."
/// Honest by design: visible "Continue free", trial timeline, and free Plus on request.
struct PaywallView: View {
    enum Context { case onboarding, settings }

    let context: Context
    let onDone: () -> Void

    @EnvironmentObject private var store: StoreManager
    @State private var selectedID = StoreManager.ProductID.yearly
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
                VStack(alignment: .leading, spacing: 16) {
                    Text("The Quran is always free. Plus supports the tools around it.")
                        .font(TFont.serif(30, relativeTo: .largeTitle))
                    VStack(alignment: .leading, spacing: 8) {
                        // Keep this list to features that exist. (Gating decision pending — see docs.)
                        Text("**Free forever:** the full Quran in 11 languages, an ayah for you each day, pausing your chosen apps, prayer-time pauses")
                        Text("**Plus:** Ramadan mode (30-day khatm, juz goals, iftar & suhoor times) · open apps for 1 h, 2 h or the rest of the day after reading · Take a break · ayah widgets for Home & Lock Screen · recitation audio. Your streak, reminders and Journal are always free.")
                    }
                    .font(TFont.ui(15))

                    VStack(spacing: 8) {
                        planRow(id: StoreManager.ProductID.yearly, name: "Yearly", note: "7 days free, then billed yearly", fallbackPrice: "$24.99")
                        planRow(id: StoreManager.ProductID.monthly, name: "Monthly", note: "Cancel anytime", fallbackPrice: "$3.99")
                        planRow(id: StoreManager.ProductID.lifetime, name: "Lifetime", note: "Pay once, keep Plus forever", fallbackPrice: "$49.99")
                    }

                    if selectedID == StoreManager.ProductID.yearly {
                        HStack(alignment: .top) {
                            timelineItem("Today", "Full access")
                            timelineItem("Day 5", "We remind you")
                            timelineItem("Day 7", "Billed, cancel anytime")
                        }
                    }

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
                Link("Can't afford it? Get Plus free — just ask", destination: AppConfig.freePlusRequestURL)
                    .font(TFont.ui(14))
                    .underline()
                    .foregroundStyle(Color.sage)
                    .frame(minHeight: 44)
                Button("Restore purchases") { Task { await store.restore() } }
                    .font(TFont.ui(13))
                    .foregroundStyle(Color.inkSecondary)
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
        default: return "Get Lifetime Plus"
        }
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
    // TODO: replace with your real support address before release.
    static let supportEmail = "support@example.com"
    static var freePlusRequestURL: URL {
        URL(string: "mailto:\(supportEmail)?subject=Free%20Fikr%20Plus%20request")!
    }
}
