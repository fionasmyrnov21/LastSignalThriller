import AVFoundation
import UIKit

@MainActor
final class ReceiverAudio: NSObject, ObservableObject, AVAudioPlayerDelegate {
    private var effect: AVAudioPlayer?
    private var record: AVAudioPlayer?
    @Published private(set) var playing: String?
    @Published private(set) var playbackError: String?

    func pulse(outage: Bool = false, settings: ReceiverSettings) {
        if settings.haptics { UIImpactFeedbackGenerator(style: outage ? .rigid : .soft).impactOccurred() }
        guard settings.sound, playing == nil,
              let url = Bundle.main.url(forResource: outage ? "carrier-drop" : "relay-tick", withExtension: "wav") else { return }
        try? AVAudioSession.sharedInstance().setCategory(.ambient, options: [.mixWithOthers])
        effect = try? AVAudioPlayer(contentsOf: url)
        effect?.play()
    }

    func toggle(_ clue: Clue) {
        let start = playing != clue.id
        stop()
        guard start else { return }
        do {
            guard let name = clue.recording, let url = Bundle.main.url(forResource: name, withExtension: "wav") else {
                throw StoryError.invalid(clue.title)
            }
            let player = try AVAudioPlayer(contentsOf: url)
            try AVAudioSession.sharedInstance().setCategory(.playback, options: [.mixWithOthers])
            try AVAudioSession.sharedInstance().setActive(true)
            record = player
            player.delegate = self
            guard player.play() else { throw StoryError.invalid("audio output") }
            playing = clue.id
        } catch {
            stop()
            playbackError = "Playback unavailable. The transcript is below."
        }
    }

    func stop() {
        effect?.stop()
        if let record {
            record.stop()
            try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        }
        record = nil
        playing = nil
        playbackError = nil
    }

    nonisolated func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        Task { @MainActor in
            guard self.record === player else { return }
            self.stop()
            if !flag { self.playbackError = "Playback interrupted. You can play the record again." }
        }
    }

    nonisolated func audioPlayerDecodeErrorDidOccur(_ player: AVAudioPlayer, error: Error?) {
        Task { @MainActor in
            guard self.record === player else { return }
            self.stop()
            self.playbackError = "The audio could not be decoded. The transcript is below."
        }
    }
}
