import Foundation

/// KIA-005 item 7: one story campaign is featured on the path for 7 days, then archived, and the next one
/// takes its place. Archived campaigns stay playable from an archive row, so nothing is lost.
struct CampaignSpotlight: Equatable {
    var featured: String?
    /// Day key (yyyy-MM-dd) the featured campaign went up.
    var since: String?
    var archived: Set<String> = []

    /// Days left including today, or nil when nothing is featured.
    func daysLeft(today: String) -> Int? {
        guard featured != nil, let since else { return nil }
        return max(0, CampaignFeature.featureDays - DayKey.daysBetween(since, today))
    }
}

enum CampaignFeature {
    static let featureDays = 7

    /// Moves the spotlight forward to `today`. Idempotent: calling it twice on the same day changes nothing.
    /// If the app was closed for weeks, the expired campaign is archived and the next one starts fresh today.
    static func advance(_ s: CampaignSpotlight, campaigns: [Campaign], today: String) -> CampaignSpotlight {
        var r = s
        let known = Set(campaigns.map(\.id))
        if let f = r.featured, !known.contains(f) { r.featured = nil; r.since = nil }
        if let f = r.featured, let since = r.since, DayKey.daysBetween(since, today) >= featureDays {
            r.archived.insert(f)
            r.featured = nil
            r.since = nil
        }
        if r.featured == nil, let next = campaigns.first(where: { !r.archived.contains($0.id) }) {
            r.featured = next.id
            r.since = today
        }
        return r
    }
}
