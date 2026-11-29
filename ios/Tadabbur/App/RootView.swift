import SwiftUI

struct RootView: View {
    @EnvironmentObject private var model: AppModel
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
        .onReceive(NotificationCenter.default.publisher(for: .tadabburOpenReader)) { _ in
            if model.isOnboarded { model.openReaderIfRequested() }
        }
        .onChange(of: scenePhase) { phase in
            if phase == .active {
                model.refreshTodayReference()
                if model.isOnboarded { model.openReaderIfRequested() }
            }
        }
    }
}
