import Foundation

extension Story {
    func validate() throws {
        func require(_ value: Bool, _ subject: String) throws {
            if !value { throw StoryError.invalid(subject) }
        }
        let clues = Set(manifest.clues.map(\.id))
        let endings = Set(manifest.endings.map(\.id))
        let chapters = Set(manifest.chapters.map(\.id))
        try require(clues.count == manifest.clues.count && endings.count == manifest.endings.count && chapters.count == manifest.chapters.count, "duplicate records")
        try require(nodes[manifest.start] != nil, "start")
        var reached: Set<String> = []
        var queue = [manifest.start]
        var reachedEndings: Set<String> = []
        var predecessors: [String: Set<String>] = [:]
        var terminals: [String] = []
        while let id = queue.popLast() {
            if !reached.insert(id).inserted { continue }
            guard let node = nodes[id] else { throw StoryError.invalid(id) }
            try require(chapters.contains(node.chapter) && !node.lines.isEmpty, id)
            let conditions = node.lines.compactMap(\.when) + node.choices.compactMap(\.when) + node.choices.flatMap(\.routes).compactMap(\.when)
            for condition in conditions {
                if let clue = condition.clue { try require(clues.contains(clue), clue) }
            }
            for line in node.lines {
                if let clue = line.clue { try require(clues.contains(clue), clue) }
            }
            if let end = node.ending {
                try require(endings.contains(end) && node.choices.isEmpty, id)
                reachedEndings.insert(end)
                terminals.append(id)
            } else {
                try require((2...4).contains(node.choices.count) && node.choices.filter { $0.when == nil }.count >= 2, id)
            }
            try require(Set(node.choices.map(\.id)).count == node.choices.count, id)
            for choice in node.choices {
                try require(!choice.routes.isEmpty && choice.routes.last?.when == nil, choice.id)
                for route in choice.routes {
                    predecessors[route.target, default: []].insert(id)
                    queue.append(route.target)
                }
            }
        }
        var canFinish: Set<String> = []
        while let id = terminals.popLast() {
            if canFinish.insert(id).inserted { terminals.append(contentsOf: predecessors[id] ?? []) }
        }
        try require(canFinish == reached, "route without an ending")
        try require(reached == Set(nodes.keys) && reachedEndings == endings, "unreachable records")
    }
}
