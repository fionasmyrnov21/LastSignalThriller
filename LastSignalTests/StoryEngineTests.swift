import XCTest
import AVFoundation
@testable import LastSignal

final class StoryEngineTests: XCTestCase {
    let epoch = Date(timeIntervalSince1970: 1_800_000_000)

    func testGraphAndMediaIntegrity() throws {
        let story = try Story.load()
        try story.validate()
        XCTAssertEqual(story.manifest.chapters.count, 5)
        XCTAssertEqual(story.nodes.values.filter { !$0.choices.isEmpty }.count, 32)
        XCTAssertEqual(story.manifest.endings.count, 5)
        for clue in story.manifest.clues where clue.kind == .image { XCTAssertNotNil(UIImage(named: clue.payload)) }
        for clue in story.manifest.clues where clue.kind == .audio {
            let resource = try XCTUnwrap(clue.recording)
            let url = try XCTUnwrap(Bundle.main.url(forResource: resource, withExtension: "wav"))
            XCTAssertGreaterThan(try AVAudioPlayer(contentsOf: url).duration, 3)
            let file = try AVAudioFile(forReading: url)
            let samples = try XCTUnwrap(AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: AVAudioFrameCount(file.length)))
            try file.read(into: samples)
            let channel = try XCTUnwrap(samples.floatChannelData?[0])
            let peak = UnsafeBufferPointer(start: channel, count: Int(samples.frameLength)).map { abs($0) }.max() ?? 0
            XCTAssertGreaterThan(peak, 0.1)
        }
        for sound in ["carrier-drop","relay-tick"] { XCTAssertNotNil(Bundle.main.url(forResource: sound, withExtension: "wav")) }
    }

    func testBrokenTargetIsRejected() throws {
        let story = try Story.load()
        var nodes = story.nodes
        nodes.removeValue(forKey: "tram")
        XCTAssertThrowsError(try Story(manifest: story.manifest, nodes: nodes).validate())
    }

    func testUnreachableNodeIsRejected() throws {
        let story = try Story.load()
        var nodes = story.nodes
        nodes["orphan"] = nodes["tram"]
        XCTAssertThrowsError(try Story(manifest: story.manifest, nodes: nodes).validate())
    }

    func testTrappedBranchIsRejected() throws {
        let story = try Story.load()
        var nodes = story.nodes
        let old = try XCTUnwrap(nodes["booth"])
        let looping = old.choices.map {
            Choice(id: $0.id, text: $0.text, effect: nil, when: nil, reply: nil, routes: [Route(target: old.id)])
        }
        nodes[old.id] = StoryNode(id: old.id, chapter: old.chapter, lines: old.lines, choices: looping)
        XCTAssertThrowsError(try Story(manifest: story.manifest, nodes: nodes).validate())
    }

    func testDeliveryRestoresWithoutDuplicateAndHonorsDeadlines() throws {
        let story = try Story.load()
        var engine = try StoryEngine(story: story)
        XCTAssertTrue(engine.choices.isEmpty)
        engine.start(at: epoch, fast: false)
        XCTAssertFalse(engine.deliver(at: epoch, fast: false))
        XCTAssertFalse(engine.choose("wake.1", at: epoch, fast: true))
        let first = try XCTUnwrap(engine.run.due)
        XCTAssertTrue(engine.deliver(at: first, fast: false))
        XCTAssertEqual(engine.run.messages.map(\.text), ["Is anyone there? Please... I don't know where I am."])
        let data = try JSONEncoder().encode(engine.run)
        var restored = try StoryEngine(story: story, restored: JSONDecoder().decode(RunState.self, from: data))
        XCTAssertFalse(restored.deliver(at: first, fast: false))
        XCTAssertTrue(restored.deliver(at: try XCTUnwrap(restored.run.due), fast: false))
        XCTAssertEqual(restored.run.messages.map(\.id), [0,1])
        XCTAssertEqual(restored.choices.count, 3)
        XCTAssertTrue(restored.choose("wake.1", at: first, fast: true))
        XCTAssertFalse(restored.choose("wake.1", at: first, fast: true))
        XCTAssertEqual(restored.run.trust, 6)
    }

    func testDisabledChoicesAndDelayedConsequences() throws {
        var openDrawer = try walk(to: "stairs", picks: ["tram":1]).engine
        XCTAssertTrue(openDrawer.choices.contains { $0.id == "stairs.3" })
        XCTAssertTrue(openDrawer.choose("stairs.3", at: epoch, fast: true))
        var lockedDrawer = try walk(to: "stairs", picks: ["tram":2, "bell":2]).engine
        XCTAssertFalse(lockedDrawer.choices.contains { $0.id == "stairs.3" })
        XCTAssertFalse(lockedDrawer.choose("stairs.3", at: epoch, fast: true))
        XCTAssertTrue(lockedDrawer.run.messages.contains { $0.text.contains("written JUNE") })
        XCTAssertFalse(openDrawer.run.messages.contains { $0.text.contains("written JUNE") })
    }

    func testInterruptedCarrierSurvivesRelaunch() throws {
        var inFlight = try walk(to: "hold", picks: [:]).engine
        XCTAssertTrue(inFlight.choose("hold.1", at: epoch, fast: false))
        while !inFlight.run.disconnected {
            XCTAssertTrue(inFlight.deliver(at: try XCTUnwrap(inFlight.run.due), fast: false))
        }
        let due = try XCTUnwrap(inFlight.run.due)
        var resumed = try StoryEngine(story: inFlight.story, restored: inFlight.run)
        XCTAssertTrue(resumed.run.disconnected)
        XCTAssertFalse(resumed.deliver(at: due.addingTimeInterval(-1), fast: false))
        XCTAssertTrue(resumed.deliver(at: due, fast: false))
        XCTAssertFalse(resumed.run.disconnected)
    }

    func testFiveEndingsThroughLegalThirtyDecisionRuns() throws {
        let safe = ["frame":2, "grid":1, "sill":2, "inside":2, "lift":1, "align":2]
        let danger = ["frame":1, "bell":2, "grid":2, "ledger":2, "ferry":1, "orders":2, "sill":1, "sillwalk":2, "consent":3, "cabinet":1, "inside":1, "lift":2, "roof":2, "align":1, "lastcall":2]
        let witnesses: [(String,[String:Int])] = [
            ("shore", safe), ("loss", danger), ("paper", ["final":3]), ("keeper", ["final":2]),
            ("minute", ["eleven":1, "inside":1, "final":4])
        ]
        for (ending, picks) in witnesses {
            let engine = try walk(to: nil, picks: picks).engine
            XCTAssertEqual(engine.run.ending, ending, ending)
            XCTAssertEqual(engine.run.decisions, 30)
            XCTAssertEqual(engine.run.clues.count, 6)
            XCTAssertEqual(Set(engine.run.messages.map(\.chapter)), Set(1...5))
            XCTAssertTrue(engine.choices.isEmpty)
            XCTAssertNil(engine.run.due)
        }
    }

    func testSplicedReturnCannotUnlockSecret() throws {
        let run = try walk(to: nil, picks: ["eleven":2, "inside":1, "final":4]).engine.run
        XCTAssertEqual(run.ending, "paper")
    }

    func testAllBranchesHaveAnEnding() throws {
        let story = try Story.load()
        var reached: Set<String> = []
        for (frame, sill) in [(1,1),(2,2)] {
            let result = try walk(to: nil, picks: ["frame":frame,"sill":sill])
            reached.formUnion(result.visited)
        }
        XCTAssertEqual(reached.intersection(story.nodes.values.filter { $0.ending == nil }.map(\.id)).count, 32)
    }

    func walk(to stop: String?, picks: [String:Int]) throws -> (engine: StoryEngine, visited: Set<String>) {
        var engine = try StoryEngine(story: Story.load())
        engine.start(at: epoch, fast: true)
        var visited: Set<String> = []
        for _ in 0..<45 {
            while let due = engine.run.due { XCTAssertTrue(engine.deliver(at: due, fast: true)) }
            visited.insert(engine.node.id)
            guard engine.run.ending == nil, engine.node.id != stop else { return (engine, visited) }
            XCTAssertTrue((2...4).contains(engine.choices.count))
            let id = engine.node.id + "." + String(picks[engine.node.id] ?? 1)
            guard engine.choose(id, at: epoch, fast: true) else { throw StoryError.invalid(id) }
            for value in [engine.run.danger,engine.run.trust,engine.run.calm] { XCTAssertTrue((0...9).contains(value)) }
        }
        throw StoryError.invalid("unterminated route")
    }
}
