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
            ? "Continue to my apps · \(model.unlockMinutes) min"
            : "Open my apps for today"
    }
}
