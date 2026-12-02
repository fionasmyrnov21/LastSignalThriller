import SwiftUI

enum StationTab: String, CaseIterable {
    case station = "Station", channels = "Channels", evidence = "Evidence", archive = "Archive"

    var icon: String {
        switch self {
        case .station: return "dot.radiowaves.left.and.right"
        case .channels: return "bubble.left.and.bubble.right"
        case .evidence: return "folder"
        case .archive: return "archivebox"
        }
    }
}

enum Screen: Hashable {
    case chat, exchange, settings, clue(String), ending(String)
}

@MainActor
final class ReceiverModel: ObservableObject {
    let story: Story
    private let store: any ProgressStore
    private var engine: StoryEngine
    private var timer: Task<Void, Never>?
    private var active = true
    let audio = ReceiverAudio()
    @Published private(set) var save: SavedGame
    @Published var tab: StationTab = .station
    @Published var path: [Screen] = []
    @Published var saveError: String?

    init(story: Story, store: any ProgressStore) throws {
        self.story = story
        self.store = store
        let restored = try store.read().map { try JSONDecoder().decode(SavedGame.self, from: $0) }
        guard restored?.version ?? 1 == 1 else { throw StoryError.invalid("save version") }
        engine = try StoryEngine(story: story, restored: restored?.run)
        save = restored ?? SavedGame(run: engine.run)
    }

    var run: RunState { save.run }
    var chapter: Chapter { story.manifest.chapters.first { $0.id == engine.node.chapter }! }
    var choices: [Choice] { engine.choices }
    var sender: String { engine.sender }
    var preview: String {
        run.messages.last(where: { $0.voice == .field })?.text ?? story.nodes[story.manifest.start]?.lines.first?.text ?? ""
    }

    func openChannel() {
        path.append(.chat)
        if !run.started {
            engine.start(at: Date(), fast: save.settings.fast)
            commit()
        }
        receive()
    }

    func choose(_ id: String) {
        guard engine.choose(id, at: Date(), fast: save.settings.fast) else { return }
        audio.pulse(settings: save.settings)
        commit()
        receive()
    }

    func set(_ key: WritableKeyPath<ReceiverSettings, Bool>, _ value: Bool) {
        save.settings[keyPath: key] = value
        if key == \ReceiverSettings.fast, !run.pending.isEmpty {
            engine.schedule(at: Date(), fast: value)
        }
        if key == \ReceiverSettings.sound, !value { audio.stop() }
        commit()
        receive()
    }

    func restart() {
        do {
            let fresh = try StoryEngine(story: story)
            timer?.cancel()
            audio.stop()
            engine = fresh
            path.removeAll()
            tab = .station
            commit()
        } catch { saveError = error.localizedDescription }
    }

    func setActive(_ value: Bool) {
        active = value
        if value { receive() }
        else {
            timer?.cancel()
            audio.stop()
            if saveError != nil { persist() }
        }
    }

    func persist() {
        do { try store.write(JSONEncoder().encode(save)); saveError = nil }
        catch { saveError = error.localizedDescription }
    }

    private func commit() {
        save.run = engine.run
        if let end = run.ending, !save.archive.contains(end) { save.archive.append(end) }
        persist()
    }

    private func receive() {
        timer?.cancel()
        guard active else { return }
        let now = Date()
        var delivered = false
        while engine.deliver(at: now, fast: save.settings.fast) { delivered = true }
        if delivered {
            commit()
            if path.last == .chat { audio.pulse(outage: run.disconnected, settings: save.settings) }
        }
        guard let due = engine.run.due else { return }
        timer = Task { [weak self] in
            do { try await Task.sleep(nanoseconds: UInt64(max(0.01, due.timeIntervalSinceNow) * 1_000_000_000)) }
            catch { return }
            self?.receive()
        }
    }
}
