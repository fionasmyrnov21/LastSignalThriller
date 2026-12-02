import Foundation
import SwiftData

@MainActor
protocol ProgressStore {
    func read() throws -> Data?
    func write(_ data: Data) throws
}

struct FileProgressStore: ProgressStore {
    let url: URL

    func read() throws -> Data? {
        guard FileManager.default.fileExists(atPath: url.path) else { return nil }
        return try Data(contentsOf: url)
    }

    func write(_ data: Data) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try data.write(to: url, options: .atomic)
    }
}

@available(iOS 17, *)
@Model
final class ReceiverSave {
    @Attribute(.unique) var slot: String
    var payload: Data

    init(slot: String, payload: Data) {
        self.slot = slot
        self.payload = payload
    }
}

@available(iOS 17, *)
@MainActor
final class DatabaseProgressStore: ProgressStore {
    let container: ModelContainer
    let slot: String

    init(slot: String, inMemory: Bool = false) throws {
        self.slot = slot
        container = try ModelContainer(for: ReceiverSave.self, configurations: ModelConfiguration(isStoredInMemoryOnly: inMemory))
    }

    private func record() throws -> ReceiverSave? {
        let target = slot
        var query = FetchDescriptor<ReceiverSave>(predicate: #Predicate { $0.slot == target })
        query.fetchLimit = 1
        return try container.mainContext.fetch(query).first
    }

    func read() throws -> Data? { try record()?.payload }

    func write(_ data: Data) throws {
        if let row = try record() { row.payload = data }
        else { container.mainContext.insert(ReceiverSave(slot: slot, payload: data)) }
        try container.mainContext.save()
    }
}

@MainActor
enum Storage {
    static func open(storyID: String, namespace: String = "player") throws -> any ProgressStore {
        let folder = try FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true)
        let slot = "\(storyID)-\(namespace)"
        let file = FileProgressStore(url: folder.appendingPathComponent("\(slot).json"))
        if #available(iOS 17, *) {
            let database = try DatabaseProgressStore(slot: slot)
            try migrate(file, to: database)
            return database
        }
        return file
    }

    static func migrate(_ file: FileProgressStore, to database: any ProgressStore) throws {
        guard try database.read() == nil, let legacy = try file.read() else { return }
        _ = try JSONDecoder().decode(SavedGame.self, from: legacy)
        try database.write(legacy)
    }
}
