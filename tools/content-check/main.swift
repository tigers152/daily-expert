import Foundation

// Headless content check. Decodes the bundled JSON with the app's own Content.swift model
// and checks references between files. Usage: content-check <Content folder>. Exit 1 on any problem.
let dir = URL(fileURLWithPath: CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "KnowItAll/Content")
var problems: [String] = []
func load(_ name: String) -> Data? {
    guard let d = try? Data(contentsOf: dir.appendingPathComponent(name + ".json")) else { problems.append("missing \(name).json"); return nil }
    return d
}

struct Meta: Decodable { let id: String; let territory: String; let afterUnit: String; let requires: [String] }
struct BridgeRow: Decodable { let from: String; let to: String; let line: String }

var lessonIDs = Set<String>(), questionIDs = [String: Int](), unitIDs = Set<String>()
var totals: [String] = []
for name in ["grid", "energy", "history", "discovery"] {
    guard let data = load(name) else { continue }
    do {
        let t = try JSONDecoder().decode(Territory.self, from: data)
        let lessons = t.allLessons
        totals.append("\(t.name): \(t.units.count) units, \(lessons.count) lessons, \(lessons.reduce(0) { $0 + $1.cards.count }) cards")
        for u in t.units { unitIDs.insert(u.id) }
        for l in lessons {
            if !lessonIDs.insert(l.id).inserted { problems.append("duplicate lesson id \(l.id)") }
            if l.questionCards.isEmpty { problems.append("\(l.id): no questions") }
            else if l.questionCards.count < 3 { totals.append("note: \(l.id) has \(l.questionCards.count) guided questions") }
            for c in l.cards + (l.review ?? []) + (l.supplementalReview ?? []) {
                if let q = c.questionId { questionIDs[q, default: 0] += 1 }
                switch c.kind {
                case .mcq:
                    guard let o = c.options, let a = c.answer?.intValue, o.indices.contains(a) else { problems.append("\(l.id): bad mcq answer: \(c.prompt ?? "")"); continue }
                case .tf: if c.answer?.boolValue == nil { problems.append("\(l.id): tf without bool answer") }
                case .match:
                    let p = c.pairs ?? []
                    if p.count < 2 || p.contains(where: { $0.count != 2 }) || Set(p.map { $0[1] }).count != p.count { problems.append("\(l.id): bad match pairs") }
                case .order: if (c.items ?? []).count < 2 { problems.append("\(l.id): order needs 2+ items") }
                case .concept: if c.body == nil { problems.append("\(l.id): concept without body") }
                }
                for text in [c.body, c.prompt, c.statement, c.explain, c.title].compactMap({ $0 }) where text.contains("\u{2014}") || text.contains("\u{2013}") {
                    problems.append("\(l.id): dash in \"\(text.prefix(40))\"")
                }
            }
        }
        for camp in t.campaigns ?? [] { for id in camp.lessons where !lessons.contains(where: { $0.id == id }) {
            totals.append("note: campaign \(camp.id) stop \(id) not installed yet") } }
    } catch { problems.append("\(name).json does not decode: \(error)") }
}
for (q, n) in questionIDs where n > 1 { problems.append("duplicate questionId \(q) x\(n)") }
if let d = load("checkpoints") {
    do {
        let metas = try JSONDecoder().decode([Meta].self, from: d)
        _ = try JSONDecoder().decode([Lesson].self, from: d)
        for m in metas {
            if !unitIDs.contains(m.afterUnit) { problems.append("checkpoint \(m.id): unknown unit \(m.afterUnit)") }
            for r in m.requires where !lessonIDs.contains(r) { problems.append("checkpoint \(m.id): unknown lesson \(r)") }
        }
        totals.append("Checkpoints: \(metas.count)")
    } catch { problems.append("checkpoints.json does not decode: \(error)") }
}
if let d = load("bridges") {
    do {
        let rows = try JSONDecoder().decode([BridgeRow].self, from: d)
        for b in rows where !lessonIDs.contains(b.from) || !lessonIDs.contains(b.to) { problems.append("bridge \(b.from)->\(b.to): unknown lesson") }
        totals.append("Bridges: \(rows.count)")
    } catch { problems.append("bridges.json does not decode: \(error)") }
}
if let d = load("atlas_voice"), (try? JSONSerialization.jsonObject(with: d)) == nil { problems.append("atlas_voice.json is not valid JSON") }
totals.append("Lessons total: \(lessonIDs.count), question IDs: \(questionIDs.count)")
totals.forEach { print($0) }
problems.forEach { print("PROBLEM: \($0)") }
print(problems.isEmpty ? "content-check OK" : "content-check FAILED (\(problems.count))")
exit(problems.isEmpty ? 0 : 1)
