import Foundation

struct Contact: Codable {
    let anonymous: String
    let identified: String
    let identityFlag: String
    let relay: String
}

struct StoryManifest: Codable {
    let contact: Contact
    let id: String
    let start: String
    let chapters: [Chapter]
    let clues: [Clue]
    let endings: [Ending]
}

struct Chapter: Codable, Identifiable {
    let id: Int
    let title: String
    let location: String
    let file: String
}

enum EvidenceKind: String, Codable {
    case image, location, audio, document

    var label: String {
        switch self {
        case .image: return "Photograph"
        case .location: return "Coordinates"
        case .audio: return "Voice record"
        case .document: return "Document"
        }
    }
}

struct Clue: Codable, Identifiable {
    let id: String
    let code: String
    let title: String
    let kind: EvidenceKind
    let detail: String
    let payload: String
    let recording: String?
    let chapter: Int
}

struct Ending: Codable, Identifiable {
    let id: String
    let title: String
    let type: String
    let summary: String
    let symbol: String
}

struct Condition: Codable {
    var flag: String?
    var absent: String?
    var clue: String?
    var trust: Int?
    var maxDanger: Int?
    var danger: Int?
    var calm: Int?

    func matches(_ state: RunState) -> Bool {
        (flag.map(state.flags.contains) ?? true) &&
        (absent.map { !state.flags.contains($0) } ?? true) &&
        (clue.map(state.clues.contains) ?? true) &&
        state.trust >= (trust ?? 0) && state.danger <= (maxDanger ?? 9) &&
        state.danger >= (danger ?? 0) && state.calm >= (calm ?? 0)
    }
}

struct Effect: Codable {
    var trust: Int?
    var danger: Int?
    var calm: Int?
    var flag: String?
}

enum Voice: String, Codable {
    case field, exchange, system, player
}

struct Line: Codable {
    let text: String
    var voice: Voice?
    var clue: String?
    var when: Condition?
    var outage: Bool?
}

struct Route: Codable {
    let target: String
    var when: Condition?
}

struct Choice: Codable, Identifiable {
    let id: String
    let text: String
    var effect: Effect?
    var when: Condition?
    let reply: String?
    let routes: [Route]
}

struct StoryNode: Codable, Identifiable {
    let id: String
    let chapter: Int
    let lines: [Line]
    let choices: [Choice]
    var ending: String?
}

struct Story {
    let manifest: StoryManifest
    let nodes: [String: StoryNode]

    func clue(_ id: String) -> Clue? { manifest.clues.first { $0.id == id } }
    func ending(_ id: String) -> Ending? { manifest.endings.first { $0.id == id } }

    static func load(from bundle: Bundle = .main, manifest file: String = "orison") throws -> Story {
        func read<T: Decodable>(_ name: String) throws -> T {
            guard let url = bundle.url(forResource: name, withExtension: "json") else { throw StoryError.invalid(name) }
            return try JSONDecoder().decode(T.self, from: Data(contentsOf: url))
        }
        let manifest: StoryManifest = try read(file)
        var nodes: [String: StoryNode] = [:]
        for chapter in manifest.chapters {
            let entries: [StoryNode] = try read(chapter.file)
            for entry in entries {
                guard nodes[entry.id] == nil, entry.chapter == chapter.id else { throw StoryError.invalid(entry.id) }
                nodes[entry.id] = entry
            }
        }
        let story = Story(manifest: manifest, nodes: nodes)
        try story.validate()
        return story
    }
}

enum StoryError: Error, LocalizedError {
    case invalid(String)
    var errorDescription: String? {
        switch self { case .invalid(let item): return "Unable to read receiver data (\(item))." }
    }
}
