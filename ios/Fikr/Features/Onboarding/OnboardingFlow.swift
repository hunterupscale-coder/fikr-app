import SwiftUI
import FamilyControls

/// Onboarding, mirroring the approved prototype. Every answer becomes a setting.
struct OnboardingFlow: View {
    enum Step: Int, CaseIterable {
        case welcome, intention, language, hardestApp, estimate, mirror, mode, plan, dailyGoal, prayer, privacy, permission, chooseApps, reminder, firstReflection, paywall
    }

    @EnvironmentObject private var model: AppModel
    @State private var step: Step = .welcome
    @State private var isPickerPresented = false
    @State private var isLocating = false
    @State private var locationFailed = false

    private let intentionOptions = ["Be more present in salah", "Understand the Quran", "Scroll less", "Prepare for Ramadan", "Build a daily habit"]
    private let appOptions = ["Instagram", "TikTok", "YouTube", "Snapchat", "X", "Reddit", "Netflix", "Games"]

    var body: some View {
        ZStack(alignment: .top) {
            Color.parchment.ignoresSafeArea()

            Group {
                switch step {
                case .welcome: welcome
                case .intention: intention
                case .language: languageStep
                case .hardestApp: hardestApp
                case .estimate: estimate
                case .mirror: mirror
                case .mode: modeStep
                case .plan: planStep
                case .dailyGoal: dailyGoalStep
                case .prayer: prayerStep
                case .privacy: privacy
                case .permission: permission
                case .chooseApps: chooseApps
                case .reminder: reminderStep
                case .firstReflection: firstReflection
                case .paywall: paywall
                }
            }
            .transition(.opacity)

            if showsProgress { progressBar }
        }
        .foregroundStyle(Color.ink)
        .animation(.easeInOut(duration: 0.25), value: step)
    }

    // MARK: Navigation

    private func next() {
        if let nextStep = Step(rawValue: step.rawValue + 1) { step = nextStep }
    }

    private func back() {
        if let previous = Step(rawValue: step.rawValue - 1) { step = previous }
    }

    private var showsProgress: Bool {
        step != .welcome && step != .firstReflection && step != .paywall
    }

    private var progressBar: some View {
        HStack(spacing: 12) {
            Button(action: back) {
                Image(systemName: "chevron.left").font(.body.weight(.semibold))
                    .frame(width: 44, height: 44)
            }
            .accessibilityLabel("Back")
            GeometryReader { proxy in
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.line)
                    Capsule().fill(Color.amber)
                        .frame(width: proxy.size.width * CGFloat(step.rawValue) / CGFloat(Step.reminder.rawValue))
                }
            }
            .frame(height: 4)
        }
        .padding(.horizontal, 16)
        .padding(.top, 4)
        .foregroundStyle(Color.ink)
    }

    // MARK: Layout helper

    private func page<Content: View>(eyebrow: String? = nil,
                                     title: String,
                                     subtitle: String? = nil,
                                     cta: String = "Continue",
                                     ctaEnabled: Bool = true,
                                     action: (() -> Void)? = nil,
                                     @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    if let eyebrow { Eyebrow(text: eyebrow) }
                    Text(title).font(TFont.serif(32, relativeTo: .largeTitle))
                    if let subtitle {
                        Text(subtitle).font(TFont.ui(15)).foregroundStyle(Color.inkSecondary)
                    }
                    content().padding(.top, 12)
                }
                .padding(.horizontal, 24)
                .padding(.top, 72)
                .padding(.bottom, 24)
            }
            PrimaryButton(title: cta, isEnabled: ctaEnabled, action: action ?? next)
                .padding(.horizontal, 24)
                .padding(.bottom, 16)
        }
    }

    // MARK: Steps

    private var welcome: some View {
        VStack(alignment: .leading, spacing: 28) {
            Spacer()
            DawnMark(size: 88)
            Text("Pause with the Quran before you scroll.")
                .font(TFont.serif(44, relativeTo: .largeTitle))
            Text("When you open Instagram or TikTok, Fikr gives you a quiet minute with today's ayah first — Arabic, meaning, and one question to carry.")
                .font(TFont.ui(17))
                .foregroundStyle(Color.inkSecondary)
            Spacer()
            VStack(spacing: 14) {
                PrimaryButton(title: "Begin", action: next)
                Text("No account needed. The Quran is always free here.")
                    .font(TFont.ui(14))
                    .foregroundStyle(Color.inkSecondary)
            }
        }
        .padding(.horizontal, 28)
        .padding(.bottom, 16)
    }

    private var intention: some View {
        page(eyebrow: "Your niyyah",
             title: "What brings you here?",
             subtitle: "Choose all that apply. We'll remind you of it when it matters.",
             ctaEnabled: !model.intentions.isEmpty) {
            VStack(spacing: 10) {
                ForEach(intentionOptions, id: \.self) { option in
                    ChoiceRow(title: option, isSelected: model.intentions.contains(option)) {
                        if let i = model.intentions.firstIndex(of: option) {
                            model.intentions.remove(at: i)
                        } else {
                            model.intentions.append(option)
                        }
                    }
                }
            }
        }
    }

    private var hardestApp: some View {
        page(eyebrow: "Your pull",
             title: "Which app pulls you in most?",
             subtitle: "You'll choose the exact apps with Apple's picker in a moment.") {
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                ForEach(appOptions, id: \.self) { app in
                    ChoiceRow(title: app, isSelected: model.hardestApp == app) {
                        model.hardestApp = app
                    }
                }
            }
        }
    }

    private var estimate: some View {
        page(eyebrow: "Be honest",
             title: "Roughly how many hours a day are you on your phone?") {
            HStack(spacing: 32) {
                Spacer()
                stepperButton("minus", label: "Fewer hours") { model.dailyHours = max(1, model.dailyHours - 1) }
                VStack(spacing: 4) {
                    Text("\(model.dailyHours)").font(TFont.serif(96, relativeTo: .largeTitle)).monospacedDigit()
                    Text("hours a day").font(TFont.ui(15)).foregroundStyle(Color.inkSecondary)
                }
                stepperButton("plus", label: "More hours") { model.dailyHours = min(14, model.dailyHours + 1) }
                Spacer()
            }
            .padding(.top, 60)
        }
    }

    private func stepperButton(_ symbol: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol).font(.title2)
                .frame(width: 64, height: 64)
                .background(Color.card, in: Circle())
                .overlay(Circle().stroke(Color.line))
        }
        .accessibilityLabel(label)
    }

    private var yearsOnPhone: String {
        String(format: "%.1f", Double(model.dailyHours) * 50 / 24)
    }

    private var mirror: some View {
        page(eyebrow: "A gentle mirror", title: "At \(model.dailyHours) hours a day, that's about",
             cta: "Let's change that") {
            VStack(alignment: .leading, spacing: 20) {
                Text("\(yearsOnPhone) years").font(TFont.serif(80, relativeTo: .largeTitle)).foregroundStyle(Color.amberText)
                Text("of the next fifty.").font(TFont.serif(30, relativeTo: .title))
                VStack(alignment: .leading, spacing: 10) {
                    Eyebrow(text: "Now the hopeful part", color: .gold)
                    Text("Just 5 minutes a day with the Quran is 30 hours a year of reflection — taken from the scroll, not from your life.")
                        .font(TFont.ui(18))
                }
                .foregroundStyle(Color.heroText)
                .padding(24)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.heroCard, in: RoundedRectangle(cornerRadius: 24))
            }
        }
    }

    private var modeStep: some View {
        page(eyebrow: "Your pace", title: "How firm should we be?") {
            VStack(alignment: .leading, spacing: 10) {
                ForEach(GateMode.allCases) { mode in
                    ChoiceRow(title: mode.title, subtitle: mode.summary, isSelected: model.mode == mode) {
                        model.mode = mode
                    }
                }
                Text("Hard day? You can always change this. No guilt.")
                    .font(TFont.ui(14)).foregroundStyle(Color.inkSecondary).padding(.top, 6)
            }
        }
    }

    private var planStep: some View {
        page(eyebrow: "Your reading", title: "What should each pause bring?") {
            VStack(alignment: .leading, spacing: 10) {
                ForEach(ReadingPlan.allCases) { plan in
                    ChoiceRow(title: plan.title, subtitle: plan.summary, isSelected: model.readingPlan == plan) {
                        model.readingPlan = plan
                    }
                }
                Text("The whole Quran is always free to read in the app, whichever you choose.")
                    .font(TFont.ui(14)).foregroundStyle(Color.inkSecondary).padding(.top, 6)
            }
        }
    }

    /// The daily minimum: small on purpose. One portion always keeps the streak.
    private var dailyGoalStep: some View {
        page(eyebrow: "Your daily minimum", title: "How much each day?",
             subtitle: "Pick something you can do on your busiest day. One portion always keeps your streak; the goal just fills a ring.") {
            VStack(alignment: .leading, spacing: 10) {
                ForEach(DailyGoal.allCases) { goal in
                    ChoiceRow(title: goal.title, subtitle: goal.detail, isSelected: model.dailyGoal == goal) {
                        model.dailyGoal = goal
                    }
                }
                Text("“The most beloved deeds to Allah are those done consistently, even if small.” · Bukhari")
                    .font(TFont.ui(14)).foregroundStyle(Color.inkSecondary).padding(.top, 6)
            }
        }
    }

    private var languageStep: some View {
        page(eyebrow: "Your language",
             title: "Read the meaning in your language",
             subtitle: "The Arabic is always shown. Choose the translation underneath — you can change it any time.") {
            VStack(spacing: 10) {
                ForEach(QuranContent.shared.translations) { t in
                    ChoiceRow(title: t.nativeName,
                              subtitle: "\(t.language) · \(t.translator)",
                              isSelected: model.translationCode == t.code) {
                        model.translationCode = t.code
                    }
                }
            }
        }
    }

    private var prayerStep: some View {
        page(eyebrow: "Prayer times",
             title: "Pause your apps when it's time to pray",
             subtitle: "At each salah, your chosen apps pause with \"It's time for Dhuhr\". Tap \"I've prayed\" to continue.",
             cta: prayerCTA,
             ctaEnabled: !isLocating,
             action: {
                 Task {
                     if model.prayerSettings.isEnabled && !model.prayerSettings.hasLocation && !locationFailed {
                         isLocating = true
                         locationFailed = !(await model.updatePrayerLocation())
                         isLocating = false
                         if locationFailed { return }   // show the message; tapping again continues
                     }
                     next()
                 }
             }) {
            VStack(alignment: .leading, spacing: 10) {
                ChoiceRow(title: "Yes, pause at prayer times",
                          subtitle: "Recommended. Times are calculated on your phone.",
                          isSelected: model.prayerSettings.isEnabled) {
                    model.prayerSettings.isEnabled = true
                    locationFailed = false
                }
                ChoiceRow(title: "Not now",
                          subtitle: "You can turn it on later in Settings › Prayer times.",
                          isSelected: !model.prayerSettings.isEnabled) {
                    model.prayerSettings.isEnabled = false
                    locationFailed = false
                }
                Text("Your approximate location is used once to calculate prayer times. It's rounded to about 1 km and never leaves your phone.")
                    .font(TFont.ui(13)).foregroundStyle(Color.inkSecondary).padding(.top, 6)
                if locationFailed {
                    Text("Location wasn't allowed, so we can't calculate prayer times yet. Tap Continue to carry on — you can set it later in Settings › Prayer times.")
                        .font(TFont.ui(14)).foregroundStyle(Color.amberText)
                }
                if isLocating { ProgressView() }
            }
        }
    }

    private var prayerCTA: String {
        if !model.prayerSettings.isEnabled || model.prayerSettings.hasLocation || locationFailed { return "Continue" }
        return "Allow location & continue"
    }

    private var privacy: some View {
        page(title: "Private by design. That's a promise.") {
            VStack(alignment: .leading, spacing: 16) {
                promise("Your screen-time data stays on your phone. Apple doesn't share it with us — we couldn't see it if we tried.")
                promise("Your reflections never leave your device.")
                promise("No ads. No trackers. We never sell data. Ever.")
            }
        }
    }

    private func promise(_ text: String) -> some View {
        HStack(alignment: .top, spacing: 14) {
            Circle().fill(Color.amber).frame(width: 8, height: 8).padding(.top, 8)
            Text(text).font(TFont.ui(16))
        }
    }

    private var permission: some View {
        page(eyebrow: "One permission",
             title: "To pause \(model.hardestApp), we need Screen Time access",
             subtitle: "Apple will ask you next. This lets Fikr show a pause when you open the apps you choose — nothing more.",
             cta: "Allow Screen Time access",
             action: {
                 Task {
                     if await model.requestScreenTimeAuthorization() { next() }
                 }
             }) {
            VStack(alignment: .leading, spacing: 12) {
                Text("**What we can do:** show a pause before the apps you pick.").font(TFont.ui(15))
                Text("**What we can't do:** see what you watch, read your messages, or know which apps you use.").font(TFont.ui(15))
                if let error = model.authorizationError {
                    Text(error).font(TFont.ui(14)).foregroundStyle(Color.amberText)
                }
            }
            .padding(20)
            .background(Color.card, in: RoundedRectangle(cornerRadius: 20))
            .overlay(RoundedRectangle(cornerRadius: 20).stroke(Color.line))
        }
    }

    private var chooseApps: some View {
        page(eyebrow: "Choose apps",
             title: "Pick what to pause",
             subtitle: "Select \(model.hardestApp) and anything else that pulls you away. You can change this anytime.",
             cta: model.pausedItemCount == 0 ? "Choose apps" : "Continue",
             action: {
                 if model.pausedItemCount == 0 {
                     isPickerPresented = true
                 } else {
                     next()
                 }
             }) {
            VStack(alignment: .leading, spacing: 12) {
                if model.pausedItemCount > 0 {
                    Text("\(model.pausedItemCount) selected").font(TFont.ui(16, weight: .semibold))
                    Button("Edit selection") { isPickerPresented = true }
                        .font(TFont.ui(15)).foregroundStyle(Color.sage)
                }
                Text("We'll also ask to send one kind of notification: the link from the pause screen to today's ayah.")
                    .font(TFont.ui(14)).foregroundStyle(Color.inkSecondary)
            }
        }
        .familyActivityPicker(isPresented: $isPickerPresented, selection: $model.selection)
    }

    private var reminderStep: some View {
        page(eyebrow: "A daily nudge",
             title: "When should we remind you?",
             subtitle: "One gentle reminder a day, plus an evening one only if you haven't read yet. You can change this anytime.",
             cta: model.reminderSettings.isEnabled ? "Turn on reminders" : "Continue without reminders",
             action: {
                 // The notification permission also lets the pause screen link to today's ayah.
                 Task {
                     await model.requestNotificationPermission()
                     model.rescheduleReminders()
                 }
                 next()
             }) {
            VStack(spacing: 10) {
                ForEach([ReminderSettings.Anchor.afterFajr, .afterIsha], id: \.self) { anchor in
                    ChoiceRow(title: anchor.title,
                              subtitle: anchor == .afterFajr ? "Start the day with the Quran" : "End the day with the Quran",
                              isSelected: model.reminderSettings.isEnabled && model.reminderSettings.anchor == anchor) {
                        model.reminderSettings.anchor = anchor
                        model.reminderSettings.isEnabled = true
                    }
                }
                ChoiceRow(title: "No reminders", isSelected: !model.reminderSettings.isEnabled) {
                    model.reminderSettings.isEnabled = false
                }
            }
        }
    }

    private var firstReflection: some View {
        ReaderView(portion: QuranContent.shared.welcome, context: .onboarding) { _ in
            next()
        } onClose: {
            next()
        }
    }

    private var paywall: some View {
        PaywallView(context: .onboarding) {
            model.completeOnboarding()
        }
    }
}
