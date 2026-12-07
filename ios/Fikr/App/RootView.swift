import SwiftUI

struct RootView: View {
    @EnvironmentObject private var model: AppModel
    @EnvironmentObject private var store: StoreManager
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        Group {
            if model.isOnboarded {
                HomeView()
            } else {
                OnboardingFlow()
            }
        }
        .fullScreenCover(isPresented: $model.isShowingReader) {
            ReaderView(portion: model.todayPortion, context: .gate) { choice in
                model.finishReading(choice)
            } onClose: {
                model.isShowingReader = false
            }
            .environmentObject(model)
        }
        .onAppear {
            model.setPlus(store.hasPlus)
            model.challengesReady = true
            model.refreshStreak()
        }
        .onChange(of: store.hasPlus) { model.setPlus($0) }
        .onReceive(NotificationCenter.default.publisher(for: .fikrOpenReader)) { _ in
            if model.isOnboarded { model.openReaderIfRequested() }
        }
        .onChange(of: scenePhase) { phase in
            if phase == .active {
                model.refreshTodayReference()
                model.refreshPrayerSchedule()
                model.rolloverDailyAyah()
                model.refreshStreak()
                model.rescheduleReminders()
                model.refreshLiveActivity()
                if model.isOnboarded { model.openReaderIfRequested() }
            }
        }
    }
}
