import XCTest
@testable import Darts

final class OmroepTests: XCTestCase {
    private let piet: (naam: String, rest: Int)? = ("Piet", 32)

    private func zeg(_ g: Gebeurtenis, score: Int = 60, volgende: (naam: String, rest: Int)? = nil,
                     alleen: Bool = false) -> String {
        Omroep.naBeurt(g, score: score, naam: "Jan", volgende: volgende, alleen: alleen)
    }

    func testHonderdTachtig() {
        XCTAssertEqual(zeg(.beurt, score: 180), "Honderdtachtig!")
    }

    func testGeenScore() {
        XCTAssertEqual(zeg(.beurt, score: 0), "Geen score.")
    }

    func testGewoneScoreMetRest() {
        XCTAssertEqual(zeg(.beurt, volgende: piet), "60. Piet, je staat op 32.")
    }

    func testGeenRestBijNietUitTeGooien() {
        XCTAssertEqual(zeg(.beurt, volgende: ("Piet", 169)), "60.")
    }

    func testBust() {
        XCTAssertEqual(zeg(.bust, score: 0), "Bust.")
        XCTAssertEqual(zeg(.bust, score: 0, volgende: piet), "Bust. Piet, je staat op 32.")
    }

    func testLegEnPotje() {
        XCTAssertEqual(zeg(.legGewonnen(0), volgende: piet), "Jan wint de leg.")
        XCTAssertEqual(zeg(.setGewonnen(0)), "Jan wint de set.")
        XCTAssertEqual(zeg(.potjeGewonnen(0)), "Jan wint het potje.")
    }

    func testAlleen() {
        XCTAssertEqual(zeg(.beurt, volgende: piet, alleen: true), "60. Je staat op 32.")
        XCTAssertEqual(zeg(.bust, score: 0, volgende: piet, alleen: true), "Bust. Je staat op 32.")
        XCTAssertEqual(zeg(.legGewonnen(0), alleen: true), "Uitgegooid!")
        XCTAssertEqual(zeg(.setGewonnen(0), alleen: true), "Uitgegooid!")
        XCTAssertEqual(zeg(.potjeGewonnen(0), alleen: true), "Uitgegooid!")
    }

    func testCricketZegtAlleenLegEnPotje() {
        let namen = ["Jan", "Piet"]
        XCTAssertNil(Omroep.cricket(.beurt, namen: namen))
        XCTAssertEqual(Omroep.cricket(.legGewonnen(1), namen: namen), "Piet wint de leg.")
        XCTAssertEqual(Omroep.cricket(.potjeGewonnen(0), namen: namen), "Jan wint het potje.")
        XCTAssertNil(Omroep.cricket(.potjeGewonnen(5), namen: namen), "onbekende speler: liever stil dan crashen")
    }

    func testBotZegtGeenJe() {
        let bot = (naam: "Dartbot", rest: 100)
        XCTAssertEqual(Omroep.naBeurt(.beurt, score: 85, naam: "Jan", volgende: bot, alleen: false, volgendeIsBot: true),
                       "85. Dartbot staat op 100.")
        XCTAssertEqual(Omroep.naBeurt(.bust, score: 0, naam: "Jan", volgende: bot, alleen: false, volgendeIsBot: true),
                       "Bust. Dartbot staat op 100.")
        XCTAssertEqual(Omroep.naBeurt(.legGewonnen(1), score: 40, naam: "Dartbot", volgende: nil, alleen: false),
                       "Dartbot wint de leg.")
    }
}
