import Foundation

struct StoryEngine {
    let story: Story
    private(set) var run: RunState

    init(story: Story, restored: RunState? = nil) throws {
        self.story = story
        if let restored {
            guard restored.storyID == story.manifest.id, story.nodes[restored.node] != nil,
                  restored.ending.map({ story.ending($0) != nil }) ?? true else { throw StoryError.invalid("save") }
            run = restored
        } else {
            run = RunState(storyID: story.manifest.id, node: story.manifest.start)
        }
    }

    var node: StoryNode { story.nodes[run.node]! }
    var sender: String { run.flags.contains(story.manifest.contact.identityFlag) ? story.manifest.contact.identified : story.manifest.contact.anonymous }
    var choices: [Choice] {
        guard run.started, run.pending.isEmpty, run.ending == nil else { return [] }
        return node.choices.filter { $0.when?.matches(run) ?? true }
    }

    mutating func start(at now: Date, fast: Bool) {
        guard !run.started else { return }
        run.started = true
        enter(node.id, preface: nil, at: now, fast: fast)
    }

    @discardableResult
    mutating func choose(_ id: String, at now: Date, fast: Bool) -> Bool {
        guard let choice = choices.first(where: { $0.id == id }) else { return false }
        let chapter = node.chapter
        apply(choice.effect)
        guard let route = choice.routes.first(where: { $0.when?.matches(run) ?? true }) else { return false }
        append(choice.text, voice: .player, clue: nil, chapter: chapter, at: now)
        run.decisions += 1
        enter(route.target, preface: choice.reply.map { Line(text: $0) }, at: now, fast: fast)
        return true
    }

    private mutating func apply(_ effect: Effect?) {
        guard let effect else { return }
        func clamp(_ value: Int) -> Int { min(9, max(0, value)) }
        run.trust = clamp(run.trust + (effect.trust ?? 0))
        run.danger = clamp(run.danger + (effect.danger ?? 0))
        run.calm = clamp(run.calm + (effect.calm ?? 0))
        if let flag = effect.flag { run.flags.insert(flag) }
    }

    private mutating func enter(_ id: String, preface: Line?, at now: Date, fast: Bool) {
        run.node = id
        run.pending = [preface].compactMap { $0 } + node.lines.filter { $0.when?.matches(run) ?? true }
        schedule(at: now, fast: fast)
    }

    mutating func schedule(at now: Date, fast: Bool) {
        guard let next = run.pending.first else {
            run.due = nil
            run.ending = node.ending
            return
        }
        let delay = run.disconnected ? 4.8 : 0.55 + Double(min(next.text.count, 90)) * 0.023
        run.due = now.addingTimeInterval(fast ? 0.08 : delay)
    }

    @discardableResult
    mutating func deliver(at now: Date, fast: Bool) -> Bool {
        guard let deadline = run.due, deadline <= now, !run.pending.isEmpty else { return false }
        let line = run.pending.removeFirst()
        append(line.text, voice: line.voice ?? .field, clue: line.clue, chapter: node.chapter, at: deadline)
        if let clue = line.clue, !run.clues.contains(clue) { run.clues.append(clue) }
        run.disconnected = line.outage ?? false
        schedule(at: deadline, fast: fast)
        return true
    }

    private mutating func append(_ text: String, voice: Voice, clue: String?, chapter: Int, at date: Date) {
        let name: String
        switch voice {
        case .field: name = sender
        case .exchange: name = story.manifest.contact.relay
        case .system: name = "Receiver"
        case .player: name = "You"
        }
        run.messages.append(Transmission(id: run.messages.count, voice: voice, text: text, clue: clue, chapter: chapter, date: date, sender: name))
    }
}
