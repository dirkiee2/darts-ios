import XCTest
@testable import Darts

final class SpelvormTests: XCTestCase {
    func testEnkelvoudEnMeervoud() {
        XCTAssertEqual(Spelvorm.legs(1), "1 leg")
        XCTAssertEqual(Spelvorm.legs(3), "3 legs")
        XCTAssertEqual(Spelvorm.sets(1), "1 set")
        XCTAssertEqual(Spelvorm.sets(2), "2 sets")
    }

    func testX01() {
        XCTAssertEqual(Spelvorm.x01(startScore: 301, doubleIn: false, sets: 1, legsPerSet: 1), "301 · eerst tot 1 leg")
        XCTAssertEqual(Spelvorm.x01(startScore: 501, doubleIn: true, sets: 1, legsPerSet: 3),
                       "501 double-in · eerst tot 3 legs")
        XCTAssertEqual(Spelvorm.x01(startScore: 501, doubleIn: false, sets: 2, legsPerSet: 3),
                       "501 · eerst tot 2 sets · per set eerst tot 3 legs")
    }

    func testCricketEnToernooi() {
        XCTAssertEqual(Spelvorm.cricket(legs: 3), "Cricket · eerst tot 3 legs")
        XCTAssertEqual(Spelvorm.cricket(legs: 1), "Cricket · eerst tot 1 leg")
        XCTAssertEqual(Spelvorm.nodigVoorBestOf(1), "eerst tot 1 leg")
        XCTAssertEqual(Spelvorm.nodigVoorBestOf(5), "eerst tot 3 legs")
    }
}
