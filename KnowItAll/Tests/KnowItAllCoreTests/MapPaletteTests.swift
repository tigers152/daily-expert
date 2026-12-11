import XCTest
@testable import KnowItAllCore

final class MapPaletteTests: XCTestCase {
    func testCostIsEightInkAndOwnedPalettesCannotBeBoughtTwice() {
        XCTAssertEqual(MapPaletteRules.cost, 8)
        XCTAssertFalse(MapPaletteRules.canBuy(.dusk, ink: 7, owned: []))
        XCTAssertTrue(MapPaletteRules.canBuy(.dusk, ink: 8, owned: []))
        XCTAssertFalse(MapPaletteRules.canBuy(.dusk, ink: 20, owned: ["dusk"]))
        XCTAssertTrue(MapPaletteRules.canBuy(.ember, ink: 8, owned: ["dusk"]))
    }

    func testActivePaletteNeedsOwnershipAndAKnownName() {
        XCTAssertNil(MapPaletteRules.active(selected: nil, owned: ["dusk"]))
        XCTAssertNil(MapPaletteRules.active(selected: "dusk", owned: []), "an unowned selection falls back to the default")
        XCTAssertNil(MapPaletteRules.active(selected: "neon", owned: ["neon"]), "an unknown name falls back to the default")
        XCTAssertEqual(MapPaletteRules.active(selected: "ember", owned: ["ember"]), .ember)
    }

    func testPaletteMergeKeepsEveryPurchaseAndIsOrderIndependent() {
        var a = ProgressState(), b = ProgressState()
        a.unlockedPalettes = ["dusk"]; a.selectedPalette = "dusk"
        b.unlockedPalettes = ["ember"]; b.selectedPalette = "ember"
        let ab = ProgressMerge.merge(a, b), ba = ProgressMerge.merge(b, a)
        XCTAssertEqual(ab.unlockedPalettes, ["dusk", "ember"])
        XCTAssertEqual(ab.selectedPalette, ba.selectedPalette)
        XCTAssertEqual(ProgressMerge.merge(ab, ab).unlockedPalettes, ab.unlockedPalettes)
        var c = ProgressState(); c.unlockedPalettes = ["dusk"]
        XCTAssertEqual(ProgressMerge.merge(a, c).selectedPalette, "dusk", "a choice on one device survives a device with none")
    }

    func testOlderSavesDecodeWithNoPalettes() throws {
        let s = try JSONDecoder().decode(ProgressState.self, from: Data(#"{"xp": 10}"#.utf8))
        XCTAssertTrue(s.unlockedPalettes.isEmpty)
        XCTAssertNil(s.selectedPalette)
    }
}
