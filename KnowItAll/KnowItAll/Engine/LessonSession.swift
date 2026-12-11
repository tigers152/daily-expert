import Foundation
import Observation

/// One card as presented, with shuffles applied so repeats never look the same.
struct PresentedCard: Identifiable {
    let id = UUID()
    let card: Card
    var options: [String] = []          // mcq, shuffled
    var correctOption: Int = 0
    var leftItems: [String] = []        // match
    var rightItems: [String] = []       // match, shuffled
    var shuffledItems: [String] = []    // order
    var isRetry = false

    init(card: Card, isRetry: Bool = false) {
        self.card = card
        self.isRetry = isRetry
        switch card.kind {
        case .mcq:
            let opts = card.options ?? []
            let answer = card.answer?.intValue ?? 0
            let order = Array(opts.indices).shuffled()
            options = order.map { opts[$0] }
            correctOption = order.firstIndex(of: answer) ?? 0
        case .match:
            let pairs = card.pairs ?? []
            leftItems = pairs.map { $0.first ?? "" }.shuffled()
            rightItems = pairs.map { $0.last ?? "" }.shuffled()
        case .order:
            let items = card.items ?? []
            var s = items.shuffled()
            var guardCount = 0
            while s == items && items.count > 1 && guardCount < 10 { s.shuffle(); guardCount += 1 }
            shuffledItems = s
        default:
            break
        }
    }

    func matchIsCorrect(left: String, right: String) -> Bool {
        (card.pairs ?? []).contains { $0.first == left && $0.last == right }
    }
}

enum Feedback: Equatable {
    case none
    case correct(AtlasLine?)
    case wrong(explain: String, atlas: AtlasLine?)
}

@Observable
final class LessonSession {
    let lesson: Lesson
    let isReview: Bool
    /// Unique completion receipt so a replayed callback never pays twice.
    let receipt = "\(SyncConfig.deviceId):\(UUID().uuidString)"
    private(set) var queue: [PresentedCard]
    private(set) var index = 0
    private let totalQuestions: Int
    private(set) var questionsAnswered = 0
    private(set) var firstTryCorrect = 0
    private(set) var combo: Int
    private(set) var bestCombo = 0
    private(set) var xp = 0
    var feedback: Feedback = .none
    private var missedIDs: Set<String> = []
    private var retryMisses: Set<String> = []
    /// First-attempt correct answers in a row. Drives Atlas's 3/5/8 milestones; retries never count.
    private var firstTryChain = 0
    private let voice: AtlasVoice
    private let onAnswer: (Bool, Int) -> Void

    /// Due/practice role per questionId for objective reviews.
    private var roles: [String: ReviewRole] = [:]
    private var answeredOnce: Set<String> = []
    var onFirstReviewAnswer: ((Card, Bool, ReviewRole) -> Void)?
    var onShown: ((Card) -> Void)?
    private(set) var dueAnswered = 0
    private(set) var isCheckpoint = false
    /// The easy opener after a few days away (KIA-005), so the view can label it.
    let warmUpQuestionID: String?

    init(lesson: Lesson, review: Bool, startingCombo: Int, voice: AtlasVoice, reviewSlots: [ReviewSlot] = [], checkpointCards: [Card]? = nil, warmUp: Card? = nil, onAnswer: @escaping (Bool, Int) -> Void) {
        self.lesson = lesson
        self.warmUpQuestionID = (review || checkpointCards != nil) ? nil : warmUp?.questionId
        self.isReview = review
        self.voice = voice
        self.onAnswer = onAnswer
        self.combo = startingCombo
        var cards: [Card]
        // Collected in locals and assigned after `queue`, since @Observable makes any touch of self illegal until every stored property is set.
        var roleMap: [String: ReviewRole] = [:]
        var checkpoint = false
        if let cp = checkpointCards {
            // KIA-023 checkpoint: authored order, three scored decisions, fix-until-correct.
            cards = cp
            checkpoint = true
        } else if review && !reviewSlots.isEmpty {
            // KIA-022 objective review: three slots, due skills first. One key concept as a warm-up.
            cards = reviewSlots.map(\.card)
            for s in reviewSlots { roleMap[s.id] = s.role }
            if let concept = lesson.cards.filter({ $0.kind == .concept && !$0.isFieldNote }).randomElement() {
                cards.insert(concept, at: 0)
            }
        } else if review {
            let questions = lesson.reviewPool.shuffled()
            let concept = lesson.cards.filter { $0.kind == .concept && !$0.isFieldNote }.randomElement()
            cards = Array(questions.prefix(5))
            if let c = concept { cards.insert(c, at: 0) }
        } else {
            cards = lesson.cards
            // KIA-005: after a few days away the lesson opens with one easy question already answered right.
            if let w = warmUp { cards.insert(w, at: 0) }
        }
        self.totalQuestions = cards.filter { $0.kind.isQuestion }.count
        self.queue = cards.map { PresentedCard(card: $0) }
        self.roles = roleMap
        self.isCheckpoint = checkpoint
    }

    var current: PresentedCard? { index < queue.count ? queue[index] : nil }

    func role(of card: Card) -> ReviewRole? { roles[card.questionId ?? card.id] }
    var isFinished: Bool { index >= queue.count }

    /// Progress counts original cards only, so retries don't make the bar jump backwards.
    var progress: Double {
        let base = queue.filter { !$0.isRetry }.count
        let done = queue.prefix(index).filter { !$0.isRetry }.count
        return base == 0 ? 0 : Double(done) / Double(base)
    }

    var multiplier: Double {
        switch combo {
        case 10...: 3
        case 6...: 2
        case 3...: 1.5
        default: 1
        }
    }

    var accuracy: Double {
        totalQuestions == 0 ? 1 : Double(firstTryCorrect) / Double(totalQuestions)
    }

    func submit(correct: Bool) {
        guard let card = current else { return }
        let qid = card.card.questionId ?? card.card.id
        if isReview, !card.isRetry, !answeredOnce.contains(qid), let role = roles[qid] {
            answeredOnce.insert(qid)
            if role == .due { dueAnswered += 1 }
            onFirstReviewAnswer?(card.card, correct, role)
        }
        let isFirstTry = !card.isRetry
        if isFirstTry { questionsAnswered += 1 }
        if correct {
            combo += 1
            bestCombo = max(bestCombo, combo)
            if isFirstTry && !missedIDs.contains(card.card.id) { firstTryCorrect += 1 }
            if isFirstTry { firstTryChain += 1 }
            let base = card.isRetry ? 5 : 10
            xp += Int((Double(base) * multiplier).rounded())
            feedback = .correct(voice.correct(card: card.card, firstTryChain: firstTryChain, wasRetry: card.isRetry))
        } else {
            combo = 0
            firstTryChain = 0
            let second = card.isRetry
            if second { retryMisses.insert(card.card.id) }
            missedIDs.insert(card.card.id)
            // Checkpoints: retry the same decision right away until it's fixed.
            if isCheckpoint {
                queue.insert(PresentedCard(card: card.card, isRetry: true), at: index + 1)
            } else if !(second && retryMisses.contains(card.card.id) && queue.filter({ $0.card.id == card.card.id }).count >= 3) {
                queue.append(PresentedCard(card: card.card, isRetry: true))
            }
            feedback = .wrong(explain: card.card.explain ?? "", atlas: voice.wrong(card: card.card, secondMiss: second))
        }
        onAnswer(correct, combo)
    }

    func advance() {
        feedback = .none
        if current?.card.kind == .concept { xp += 2 }
        index += 1
        if isFinished { xp += isReview ? 10 : 15 }  // completion bonus
    }
}
