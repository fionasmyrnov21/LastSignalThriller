import Foundation

struct Transmission: Codable, Identifiable {
    let id: Int
    let voice: Voice
    let text: String
    let clue: String?
    let chapter: Int
    let date: Date
    let sender: String
}

struct RunState: Codable {
    let storyID: String
    var node: String
    var trust = 4
    var danger = 2
    var calm = 4
    var flags: Set<String> = []
    var clues: [String] = []
    var messages: [Transmission] = []
    var pending: [Line] = []
    var due: Date?
    var started = false
    var disconnected = false
    var decisions = 0
    var ending: String?
}

struct ReceiverSettings: Codable {
    var fast = false
    var sound = true
    var haptics = true
}

struct SavedGame: Codable {
    var version = 1
    var run: RunState
    var archive: [String] = []
    var settings = ReceiverSettings()
}
