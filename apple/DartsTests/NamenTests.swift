import XCTest
@testable import Darts

final class NamenTests: XCTestCase {
    func testZelfdeNaamZonderHoofdlettersEnSpaties() {
        XCTAssertTrue(Namen.dubbel(["Jan", " jan "]))
        XCTAssertFalse(Namen.dubbel(["Jan", "Piet"]))
    }

    func testLeegVeldTeltAlsSpelerMetNummer() {
        XCTAssertEqual(Namen.gebruikt("  ", plek: 1), "Speler 2")
        XCTAssertTrue(Namen.dubbel([Namen.gebruikt("speler 2", plek: 0), Namen.gebruikt("", plek: 1)]))
    }

    func testVoorgevuldIsNooitDubbel() {
        XCTAssertEqual(Namen.voorgevuld(["Speler 2"], aantal: 4), ["Speler 2", "Speler 1", "Speler 3", "Speler 4"])
        XCTAssertEqual(Namen.voorgevuld(["Jan", "jan", "Piet"], aantal: 3), ["Jan", "Piet", "Speler 3"])
        XCTAssertFalse(Namen.dubbel(Namen.voorgevuld(["Speler 3", "Speler 4", "speler 1"], aantal: 4)))
    }
}
