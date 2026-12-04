import Foundation
import AVFoundation
import Combine

/// Plays recitation ayah by ayah, continuing automatically, and publishes which ayah is playing
/// so the reader can highlight it.
@MainActor
final class AudioPlayer: ObservableObject {
    static let shared = AudioPlayer()

    /// "surah:ayah" currently playing (or paused on).
    @Published private(set) var currentKey: String?
    @Published private(set) var isPlaying = false
    @Published private(set) var isLoading = false
    @Published var errorMessage: String?

    private var player: AVQueuePlayer?
    private var keysByItem: [ObjectIdentifier: String] = [:]
    private var cancellables = Set<AnyCancellable>()

    /// Plays `surah` from ayah `from` (through `to`, or to the end of the surah).
    func play(surah: Int, from: Int, to: Int? = nil, recitation: Int) async {
        stop()
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }

        do {
            let files = try await RecitationService.shared.audio(recitation: recitation, surah: surah)
                .filter { $0.verse >= from && $0.verse <= (to ?? Int.max) }
            guard !files.isEmpty else { throw RecitationService.AudioError.empty }

            try AVAudioSession.sharedInstance().setCategory(.playback, mode: .spokenAudio)
            try AVAudioSession.sharedInstance().setActive(true)

            var items: [AVPlayerItem] = []
            for file in files {
                let item = AVPlayerItem(url: file.url)
                keysByItem[ObjectIdentifier(item)] = "\(surah):\(file.verse)"
                items.append(item)
            }
            let player = AVQueuePlayer(items: items)
            player.actionAtItemEnd = .advance
            self.player = player

            player.publisher(for: \.currentItem)
                .receive(on: RunLoop.main)
                .sink { [weak self] item in
                    guard let self else { return }
                    if let item {
                        self.currentKey = self.keysByItem[ObjectIdentifier(item)]
                    } else {
                        self.finish()   // queue ran out: the passage is complete
                    }
                }
                .store(in: &cancellables)

            player.play()
            isPlaying = true
        } catch {
            errorMessage = error.localizedDescription
            stop()
        }
    }

    func pause() {
        player?.pause()
        isPlaying = false
    }

    func resume() {
        guard let player else { return }
        player.play()
        isPlaying = true
    }

    func stop() {
        player?.pause()
        player?.removeAllItems()
        player = nil
        cancellables.removeAll()
        keysByItem.removeAll()
        currentKey = nil
        isPlaying = false
    }

    private func finish() {
        isPlaying = false
        currentKey = nil
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    func isCurrent(surah: Int, ayah: Int) -> Bool { currentKey == "\(surah):\(ayah)" }
    var hasSession: Bool { player != nil }
}
