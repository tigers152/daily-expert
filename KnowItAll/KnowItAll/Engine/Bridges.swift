import Foundation

/// Cross-territory bridges: after finishing a lesson, Atlas points at a related lesson in another territory.
/// Shown once per bridge as a card on the path, only while the target is still unplayed.
struct Bridge: Codable, Identifiable {
    let from: String
    let to: String
    let line: String
    var id: String { from + ">" + to }
}

enum BridgeLibrary {
    static func load() -> [Bridge] {
        guard let url = Bundle.main.url(forResource: "bridges", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let list = try? JSONDecoder().decode([Bridge].self, from: data) else { return [] }
        return list
    }
}

extension AppModel {
    /// Called after a path lesson completes. Queues the first unseen bridge whose target isn't done yet.
    func queueBridge(after lesson: Lesson) {
        guard let b = bridges.first(where: { $0.from == lesson.id && !state.seenBridges.contains($0.id) }),
              state.lessons[b.to] == nil, self.lesson(id: b.to) != nil else { return }
        state.pendingBridge = b.id
    }

    /// The bridge to show on the path, with its target lesson, if still relevant.
    var activeBridge: (bridge: Bridge, target: Lesson)? {
        guard let id = state.pendingBridge, let b = bridges.first(where: { $0.id == id }),
              state.lessons[b.to] == nil, let t = self.lesson(id: b.to) else { return nil }
        return (b, t)
    }

    func closeBridge() {
        if let id = state.pendingBridge { state.seenBridges.insert(id) }
        state.pendingBridge = nil
        persist()
    }
}
