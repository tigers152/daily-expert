import Foundation

// MARK: - Content model (decoded from bundled JSON, later synced from the Mac mini)

struct Territory: Codable, Identifiable, Hashable {
    let id: String
    let name: String
    let icon: String
    let units: [Unit]
    /// Story campaigns: ordered routes through canonical lesson IDs. Stops not yet installed show as forthcoming.
    let campaigns: [Campaign]?

    var allLessons: [Lesson] { units.flatMap(\.lessons) }
}

struct Campaign: Codable, Identifiable, Hashable {
    let id: String
    let title: String
    let lessons: [String]
}

struct Unit: Codable, Identifiable, Hashable {
    let id: String
    let title: String
    let blurb: String
    let lessons: [Lesson]
}

struct Lesson: Codable, Identifiable, Hashable {
    let id: String
    let title: String
    let icon: String
    let hook: String
    let outro: String
    let cards: [Card]
    /// Review-only questions kept out of the guided lesson so it stays short.
    let review: [Card]?
    /// KIA-022: extra variants used only in objective reviews.
    let supplementalReview: [Card]?

    var questionCards: [Card] { cards.filter { $0.kind.isQuestion } }
    var reviewPool: [Card] { questionCards + (review ?? []) }
}

struct Source: Codable, Hashable {
    let label: String
    let url: String
}

enum CardKind: String, Codable, Hashable {
    case concept, mcq, tf, match, order

    var isQuestion: Bool { self != .concept }
}

struct Card: Codable, Hashable, Identifiable {
    var id: String { (title ?? prompt ?? statement ?? "") + kind.rawValue }

    let kind: CardKind
    // concept
    var title: String?
    var body: String?
    var deep: String?
    var tag: String?
    var source: Source?
    // questions
    var prompt: String?
    var statement: String?
    var options: [String]?
    var answer: AnswerValue?
    var pairs: [[String]]?
    var items: [String]?
    var explain: String?
    /// Stable IDs from KIA-016 onward. Mastery scheduling per objective builds on these.
    var objectiveId: String?
    var questionId: String?

    var isFieldNote: Bool { tag == "field" }
}

/// `answer` is an Int for multiple choice and a Bool for true/false.
enum AnswerValue: Codable, Hashable {
    case index(Int)
    case bool(Bool)

    init(from decoder: Decoder) throws {
        let c = try decoder.singleValueContainer()
        if let b = try? c.decode(Bool.self) { self = .bool(b); return }
        self = .index(try c.decode(Int.self))
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.singleValueContainer()
        switch self {
        case .index(let i): try c.encode(i)
        case .bool(let b): try c.encode(b)
        }
    }

    var intValue: Int? { if case .index(let i) = self { return i }; return nil }
    var boolValue: Bool? { if case .bool(let b) = self { return b }; return nil }
}

enum ContentLibrary {
    static func loadTerritories() -> [Territory] {
        ["grid", "energy", "history", "discovery"].compactMap { name in
            guard let url = Bundle.main.url(forResource: name, withExtension: "json"),
                  let data = try? Data(contentsOf: url) else { return nil }
            do {
                return try JSONDecoder().decode(Territory.self, from: data)
            } catch {
                print("Content decode failed for \(name): \(error)")
                return nil
            }
        }
    }
}
