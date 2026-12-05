import XCTest
@testable import LastSignal

final class ProgressTests: XCTestCase {
    @MainActor
    func testFileStoreReopensAndReplacesAtomically() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: dir) }
        let url = dir.appendingPathComponent("receiver.json")
        let store = FileProgressStore(url: url)
        XCTAssertNil(try store.read())
        try store.write(Data("first".utf8))
        try store.write(Data("second".utf8))
        XCTAssertEqual(try FileProgressStore(url: url).read(), Data("second".utf8))
    }

    @MainActor
    func testSwiftDataUpdatesOneRow() throws {
        guard #available(iOS 17, *) else { throw XCTSkip("SwiftData requires iOS 17") }
        let db = try DatabaseProgressStore(slot: "sample", inMemory: true)
        XCTAssertNil(try db.read())
        try db.write(Data([1,2]))
        try db.write(Data([3,4]))
        XCTAssertEqual(try db.read(), Data([3,4]))
    }

    @MainActor
    func testLegacyProgressMigratesOnce() throws {
        guard #available(iOS 17, *) else { throw XCTSkip("SwiftData requires iOS 17") }
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        let file = FileProgressStore(url: folder.appendingPathComponent("receiver.json"))
        let db = try DatabaseProgressStore(slot: "upgrade", inMemory: true)
        let engine = try StoryEngineTests().walk(to: "inside", picks: [:]).engine
        let legacy = try JSONEncoder().encode(SavedGame(run: engine.run))
        try file.write(legacy)
        try Storage.migrate(file, to: db)
        let migrated = try ReceiverModel(story: engine.story, store: db)
        XCTAssertEqual(migrated.run.node, "inside")
        XCTAssertEqual(migrated.run.messages.count, engine.run.messages.count)
        migrated.set(\.fast, true)
        try Storage.migrate(file, to: db)
        XCTAssertTrue(try ReceiverModel(story: engine.story, store: db).save.settings.fast)
    }

    @MainActor
    func testBundledVoicePlayback() throws {
        if AudioOutputProbe.deviceUnavailable {
            throw XCTSkip("Core Audio has no output device for this simulator (AudioQueuePrime -66680).")
        }
        let audio = ReceiverAudio()
        let story = try Story.load()
        for clue in story.manifest.clues where clue.kind == .audio {
            audio.toggle(clue)
            XCTAssertNil(audio.playbackError)
            XCTAssertEqual(audio.playing, clue.id)
            audio.toggle(clue)
            XCTAssertNil(audio.playing)
        }
    }

    @MainActor
    func testRestartKeepsArchiveAndSettings() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: dir) }
        let store = FileProgressStore(url: dir.appendingPathComponent("save"))
        let story = try Story.load()
        let ending = try StoryEngineTests().walk(to: nil, picks: ["final":2]).engine
        try store.write(JSONEncoder().encode(SavedGame(run: ending.run, archive: ["keeper"], settings: ReceiverSettings(fast: true))))
        let model = try ReceiverModel(story: story, store: store)
        model.restart()
        let fresh = try ReceiverModel(story: story, store: store)
        XCTAssertEqual(fresh.save.archive, ["keeper"])
        XCTAssertTrue(fresh.save.settings.fast)
        XCTAssertTrue(fresh.run.clues.isEmpty)
        XCTAssertTrue(fresh.run.messages.isEmpty)
        XCTAssertFalse(fresh.run.started)
        XCTAssertNil(fresh.run.ending)
    }
}
