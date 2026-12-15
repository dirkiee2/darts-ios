import XCTest
@testable import Darts

final class SpraakBesluitTests: XCTestCase {
    private func besluit(_ o: SpraakOpdracht, totaal: Bool = true, perPijl: Bool = false, bot: Bool = false,
                         vraag: Bool = false, terug: Bool = true) -> SpraakOpdracht? {
        SpraakBesluit.uitvoer(o, totaal: totaal, perPijl: perPijl, botDenkt: bot, vraagOpen: vraag, kanOngedaan: terug)
    }

    func testScoreBijTotaal() {
        XCTAssertEqual(besluit(.score(60)), .score(60))
    }

    func testScoreNietBijPerPijlOfFinish() {
        XCTAssertNil(besluit(.score(60), perPijl: true))
        XCTAssertNil(besluit(.score(60), totaal: false))
    }

    func testNietAlsBotDenktOfVraagOpenStaat() {
        XCTAssertNil(besluit(.score(60), bot: true))
        XCTAssertNil(besluit(.score(60), vraag: true))
        XCTAssertNil(besluit(.terug, bot: true))
        XCTAssertNil(besluit(.terug, vraag: true))
    }

    func testTerugAlleenAlsHetKan() {
        XCTAssertEqual(besluit(.terug), .terug)
        XCTAssertNil(besluit(.terug, terug: false))
        XCTAssertEqual(besluit(.terug, perPijl: true), .terug)
    }
}
