import XCTest
@testable import KnowItAllCore

/// KIA-005 item 7: one campaign is featured for 7 days, then archived, and the next takes its place.
final class CampaignFeatureTests: XCTestCase {
    private let cs = [Campaign(id: "rulers", title: "R", lessons: ["h2"]), Campaign(id: "cargo", title: "C", lessons: ["h5"]),
                      Campaign(id: "voice", title: "V", lessons: ["h10"])]

    private func d(_ day: Int) -> String { String(format: "2026-12-%02d", day) }

    func testTheFirstCampaignIsFeaturedOnTheFirstDay() {
        let s = CampaignFeature.advance(CampaignSpotlight(), campaigns: cs, today: d(1))
        XCTAssertEqual(s.featured, "rulers")
        XCTAssertEqual(s.since, d(1))
        XCTAssertTrue(s.archived.isEmpty)
    }

    func testItStaysForSevenDaysThenIsArchived() {
        var s = CampaignFeature.advance(CampaignSpotlight(), campaigns: cs, today: d(1))
        s = CampaignFeature.advance(s, campaigns: cs, today: d(7))
        XCTAssertEqual(s.featured, "rulers", "six days in")
        XCTAssertEqual(s.daysLeft(today: d(7)), 1)
        s = CampaignFeature.advance(s, campaigns: cs, today: d(8))
        XCTAssertEqual(s.featured, "cargo", "seven days in")
        XCTAssertEqual(s.since, d(8))
        XCTAssertEqual(s.archived, ["rulers"])
    }

    func testAdvancingTwiceOnTheSameDayChangesNothing() {
        let a = CampaignFeature.advance(CampaignSpotlight(), campaigns: cs, today: d(3))
        XCTAssertEqual(CampaignFeature.advance(a, campaigns: cs, today: d(3)), a)
    }

    func testAfterWeeksAwayOnlyTheExpiredOneIsArchived() {
        var s = CampaignFeature.advance(CampaignSpotlight(), campaigns: cs, today: d(1))
        s = CampaignFeature.advance(s, campaigns: cs, today: d(28))
        XCTAssertEqual(s.archived, ["rulers"])
        XCTAssertEqual(s.featured, "cargo")
        XCTAssertEqual(s.since, d(28), "the next one starts fresh today and is not skipped")
    }

    func testWhenEverythingIsArchivedNothingIsFeatured() {
        var s = CampaignSpotlight()
        for day in [1, 8, 15, 22] { s = CampaignFeature.advance(s, campaigns: cs, today: d(day)) }
        XCTAssertNil(s.featured)
        XCTAssertEqual(s.archived, ["rulers", "cargo", "voice"])
        XCTAssertNil(s.daysLeft(today: d(22)))
    }

    func testAFeaturedCampaignThatNoLongerExistsIsDropped() {
        let s = CampaignSpotlight(featured: "gone", since: d(2), archived: [])
        let r = CampaignFeature.advance(s, campaigns: cs, today: d(3))
        XCTAssertEqual(r.featured, "rulers")
    }

    func testSyncKeepsArchivedFromBothDevicesAndTheNewerFeature() {
        var a = ProgressState(), b = ProgressState()
        a.archivedCampaigns = ["rulers"]; a.featuredCampaignID = "cargo"; a.featuredCampaignSince = d(8)
        b.archivedCampaigns = ["rulers", "cargo"]; b.featuredCampaignID = "voice"; b.featuredCampaignSince = d(15)
        let m = ProgressMerge.merge(a, b)
        XCTAssertEqual(m.archivedCampaigns, ["rulers", "cargo"])
        XCTAssertEqual(m.featuredCampaignID, "voice")
        XCTAssertEqual(m.featuredCampaignSince, d(15))
    }
}
