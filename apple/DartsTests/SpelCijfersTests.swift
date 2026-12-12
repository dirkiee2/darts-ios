import XCTest
@testable import Darts

final class SpelCijfersTests: XCTestCase {
    private func een(legs: Int = 1, doubleIn: Bool = false) -> Spel {
        Spel(Instellingen(spelers: ["A"], legsPerSet: legs, sets: 1, doubleIn: doubleIn))
    }

    func testEersteNegen() throws {
        var s = een(legs: 5)
        for x in [100, 60, 140, 180] { try s.gooi(x) }
        XCTAssertEqual(s.eersteNegen(0), 100.0, accuracy: 0.0001)
        XCTAssertEqual(een().eersteNegen(0), 0)
    }

    func testEersteNegenMetUitgooiPijlen() throws {
        var s = Spel(Instellingen(spelers: ["A"], legsPerSet: 1, sets: 1, startScore: 301))
        try s.gooi(100); try s.gooi(100); try s.gooi(101, pijlen: 2)
        XCTAssertEqual(s.eersteNegen(0), 112.875, accuracy: 0.0001)
        XCTAssertEqual(s.eersteNegen(0), s.gemiddelde(0), accuracy: 0.0001)
    }

    func testEersteNegenPerLeg() throws {
        var s = een(legs: 5)
        for x in [180, 180, 141] { try s.gooi(x) } // leg 1 uit: 180,180,141
        for x in [60, 60, 60, 180] { try s.gooi(x) } // leg 2: 60,60,60 tellen
        // (180+180+141+60+60+60)/6 = 113.5
        XCTAssertEqual(s.eersteNegen(0), 113.5, accuracy: 0.0001)
    }

    func testHonderdPlusEnHonderdVeertigPlus() throws {
        // 1001 zodat geen enkele beurt een bust wordt (179 kan niet gegooid worden, daarom 177).
        var s = Spel(Instellingen(spelers: ["A"], legsPerSet: 5, sets: 1, startScore: 1001))
        for x in [100, 139, 140, 177, 180, 99] { try s.gooi(x) }
        XCTAssertEqual(s.aantalTussen(0, 100...139), 2)
        XCTAssertEqual(s.aantalTussen(0, 140...179), 2)
    }

    func testBesteLeg() throws {
        var s = Spel(Instellingen(spelers: ["A", "B"], legsPerSet: 3, sets: 1))
        for x in [180, 0, 180, 0, 141] { try s.gooi(x) } // A wint leg 1 in 9 pijlen
        XCTAssertEqual(s.besteLeg(0), 9)
        XCTAssertNil(s.besteLeg(1))
        // leg 2: B begint
        for x in [0, 100, 0, 100, 0, 100, 0, 100, 0, 101] { try s.gooi(x) }
        XCTAssertEqual(s.besteLeg(0), 9)
    }

    func testBesteLegTeltUitgooiPijlen() throws {
        var s = een()
        for x in [140, 140, 140] { try s.gooi(x) }
        try s.gooi(81, pijlen: 2)
        XCTAssertEqual(s.besteLeg(0), 11)
    }

    func testUitgooiKansen() throws {
        var s = een()
        for x in [180, 180, 100, 0] { try s.gooi(x) }
        try s.gooi(41)
        let k = s.uitgooiKansen(0)
        XCTAssertEqual(k.kansen, 3)
        XCTAssertEqual(k.benut, 1)
    }

    func testUitgooiKansenDoubleIn() throws {
        var s = een(doubleIn: true)
        try s.gooi(0)
        try s.gooi(40) // in met D20: rest 461
        let k = s.uitgooiKansen(0)
        XCTAssertEqual(k.kansen, 0)
        XCTAssertEqual(k.benut, 0)
    }

    func testVerloopKomtOvereenMetBereken() throws {
        var s = Spel(Instellingen(spelers: ["A", "B"], legsPerSet: 2, sets: 1))
        for x in [180, 100, 180, 100, 141] { try s.gooi(x) }
        let v = Spel.verloop(s.instellingen, s.beurten)
        XCTAssertEqual(v.count, s.beurten.count)
        XCTAssertEqual(v[0].rest, 501)
        XCTAssertEqual(v[2].rest, 321)
        XCTAssertEqual(v.last?.leg, 0)
        let t = Spel.verloop(s.instellingen, s.beurten + [Beurt(speler: 1, score: 5, bust: false, pijlen: 3, uit: false)])
        XCTAssertEqual(t.last?.leg, 1)
        XCTAssertEqual(t.last?.rest, 501)
    }
}
