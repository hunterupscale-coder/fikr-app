import SwiftUI

/// Reading + reflection. Reading time only counts while this screen is in front of the user,
/// which closes the "leave it running in the background" loophole reviewers complained about.
struct ReaderView: View {
    enum Context {
        /// Inside onboarding: day palette, no unlock choice.
        case onboarding
        /// Opened from the pause screen or Home: night palette, then unlock choice.
        case gate
    }

    let portion: Portion
    let context: Context
    let onFinish: (AppModel.AfterReading) -> Void
    let onClose: () -> Void

    @EnvironmentObject private var model: AppModel
    @ObservedObject private var player = AudioPlayer.shared
    @State private var isShowingPaywall = false
    @Environment(\.scenePhase) private var scenePhase
    @State private var secondsRead = 0
    @State private var reachedEnd = false
    @State private var isReflecting = false
    @State private var chosenReflection: String?

    private let timer = Timer.publish(every: 1, on: .main, in: .common).autoconnect()
    private var surface: Surface { context == .onboarding ? .day : .night }
    private var canFinish: Bool { reachedEnd && secondsRead >= portion.minimumReadSeconds }

    var body: some View {
        ZStack {
            surface.background.ignoresSafeArea()
            if isReflecting && context == .gate {
                reflect
            } else {
                reading
            }
        }
        .foregroundStyle(surface.text)
        .sheet(isPresented: $isShowingPaywall) {
            PaywallView(context: .settings) { isShowingPaywall = false }
        }
        .onDisappear { player.stop() }
        .onReceive(timer) { _ in
            if scenePhase == .active && !isReflecting { secondsRead += 1 }
        }
    }

    // MARK: Reading

    private var reading: some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                GeometryReader { proxy in
                    ZStack(alignment: .leading) {
                        Capsule().fill(surface.line)
                        Capsule().fill(surface.accent)
                            .frame(width: proxy.size.width * progress)
                    }
                }
                .frame(height: 2)
                Text(portion.reference).font(TFont.ui(13)).foregroundStyle(surface.secondary)
                if context == .gate {
                    Button(action: onClose) {
                        Image(systemName: "xmark").frame(width: 44, height: 44)
                    }
                    .accessibilityLabel("Close")
                }
            }
            .padding(.horizontal, 24)
            .padding(.top, 8)

            ScrollView {
                LazyVStack(alignment: .leading, spacing: 20) {
                    if context == .onboarding {
                        Eyebrow(text: "Your first reflection · \(portion.reference)")
                    }
                    AyahBlock(portion: portion, surface: surface, arabicSize: 30)

                    if model.isAudioAvailable && context == .gate {
                        listenButton
                    }

                    if let insight = portion.insight {
                        InsightSections(insight: insight, surface: surface)
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        Text(context == .onboarding ? "Carry this today" : "Reflect")
                            .font(TFont.ui(13, weight: .semibold))
                            .foregroundStyle(context == .onboarding ? Color.amberText : Color.gold)
                        Text(portion.reflection).font(TFont.ui(16))
                    }
                    .padding(18)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(surface.card, in: RoundedRectangle(cornerRadius: 18))

                    // Marks that the user scrolled to the end of the passage.
                    Color.clear.frame(height: 1).onAppear { reachedEnd = true }
                }
                .padding(24)
            }

            PrimaryButton(title: buttonTitle, surface: surface, isEnabled: canFinish) {
                if context == .onboarding {
                    onFinish(.stayPaused)
                } else {
                    isReflecting = true
                }
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 16)
        }
    }

    /// Recite this passage (Plus).
    private var listenButton: some View {
        Button {
            if player.isPlaying {
                player.pause()
            } else if !model.isPlus {
                isShowingPaywall = true
            } else if let first = portion.ayat.first?.number {
                Task {
                    await player.play(surah: portion.surah.number, from: first,
                                      to: portion.ayat.last?.number, recitation: model.reciterID)
                }
            }
        } label: {
            HStack(spacing: 8) {
                if player.isLoading { ProgressView() } else {
                    Image(systemName: player.isPlaying ? "pause.fill" : "play.fill")
                }
                Text(player.isPlaying ? "Pause recitation" : "Listen" + (model.isPlus ? "" : " · Plus"))
                    .font(TFont.ui(15, weight: .semibold))
            }
            .foregroundStyle(surface.accent)
            .frame(minHeight: 44)
        }
        .accessibilityLabel(player.isPlaying ? "Pause recitation" : "Listen to this passage")
    }

    private var progress: CGFloat {
        let needed = max(1, portion.minimumReadSeconds)
        return min(1, CGFloat(secondsRead) / CGFloat(needed)) * (reachedEnd ? 1 : 0.9)
    }

    private var buttonTitle: String {
        if !canFinish { return "Take your time…" }
        return context == .onboarding ? "Alhamdulillah, continue" : "I've read it"
    }

    // MARK: Reflection

    private let reflectionOptions = [
        "I need more dhikr in my day",
        "I've been looking for rest in the wrong places",
        "Remember Allah before I reach for my phone",
        "Something else"
    ]

    private var reflect: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("What stayed with you?").font(TFont.serif(32, relativeTo: .largeTitle)).padding(.bottom, 8)
            ForEach(reflectionOptions, id: \.self) { option in
                ChoiceRow(title: option, isSelected: chosenReflection == option, surface: .night) {
                    chosenReflection = option
                }
            }
            Text("Saved only on this phone.").font(TFont.ui(13)).foregroundStyle(surface.secondary)
            Spacer()
            PrimaryButton(title: "I'm done for now", surface: .night) { onFinish(.stayPaused) }
            SecondaryButton(title: continueTitle, surface: .night) { onFinish(.openApps) }
        }
        .padding(.horizontal, 24)
        .padding(.top, 72)
        .padding(.bottom, 16)
    }

    private var continueTitle: String {
        model.mode == .gentle
            ? "Continue to my apps · \(SharedStore.unlockLabel(model.effectiveUnlockMinutes))"
            : "Open my apps for today"
    }
}

/// "Why it was revealed / Context", "What it means", "The take for us", and sources.
struct InsightSections: View {
    let insight: AyahInsight
    var surface: Surface = .day

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            if let reason = insight.reason {
                section("Why it was revealed", reason)
            } else if let context = insight.context {
                section("Context", context)
            }
            section("What it means", insight.meaning)
            section("The take for us", insight.takeaway, emphasised: true)
            Text("Sources: " + insight.sources.joined(separator: " · "))
                .font(TFont.ui(12, relativeTo: .caption))
                .foregroundStyle(surface.secondary)
        }
    }

    private func section(_ title: String, _ body: String, emphasised: Bool = false) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Eyebrow(text: title, color: surface == .day ? .sage : .gold)
            Text(body)
                .font(emphasised ? TFont.serif(19) : TFont.ui(16))
                .lineSpacing(4)
                .foregroundStyle(surface.text)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
