import XCTest
@testable import Darts

final class SpelTests: XCTestCase {
    private func twee(legs: Int = 3, sets: Int = 1, beginner: Int = 0) -> Spel {
        Spel(Instellingen(spelers: ["A", "B"], legsPerSet: legs, sets: sets, beginner: beginner))
    }

    /// Gooit een leg uit voor de speler die nu aan de beurt is: 180, 180, 141 (de ander gooit 0).
    private func legVoorAanBeurt(_ spel: inout Spel) throws -> Gebeurtenis {
        let wie = spel.stand.aanBeurt
        var laatste = Gebeurtenis.beurt
        for score in [180, 180, 141] {
            while spel.stand.aanBeurt != wie { try spel.gooi(0) }
            laatste = try spel.gooi(score)
        }
        return laatste
    }

    func testBeurtTrektAf() throws {
        var spel = twee()
        XCTAssertEqual(try spel.gooi(60), .beurt)
        XCTAssertEqual(spel.stand.rest, [441, 501])
        XCTAssertEqual(spel.stand.aanBeurt, 1)
        try spel.gooi(100)
        XCTAssertEqual(spel.stand.rest, [441, 401])
        XCTAssertEqual(spel.stand.aanBeurt, 0)
        XCTAssertEqual(spel.laatste(1)?.score, 100)
    }

    func testBust() throws {
        var spel = Spel(Instellingen(spelers: ["A"], legsPerSet: 1, sets: 1))
        try spel.gooi(180); try spel.gooi(180) // 141 over
        try spel.gooi(100) // 41 over
        XCTAssertEqual(try spel.gooi(60), .bust) // onder 0
        XCTAssertEqual(spel.stand.rest, [41])
        XCTAssertEqual(try spel.gooi(40), .bust) // 1 over
        XCTAssertEqual(spel.stand.rest, [41])
        XCTAssertEqual(spel.beurten.last?.score, 0)
        XCTAssertEqual(spel.beurten.last?.pijlen, 3)
    }

    func testOnmogelijkeTotalenGeweigerd() {
        var spel = twee()
        for score in [163, 166, 169, 172, 173, 175, 176, 178, 179] {
            XCTAssertThrowsError(try spel.gooi(score)) { XCTAssertEqual($0 as? Invoerfout, .onmogelijk) }
        }
        XCTAssertThrowsError(try spel.gooi(181)) { XCTAssertEqual($0 as? Invoerfout, .teHoog) }
        XCTAssertTrue(spel.beurten.isEmpty)
    }

    func testUitgooiOpNietUitTeGooienRestGeweigerd() throws {
        var spel = Spel(Instellingen(spelers: ["A"], legsPerSet: 1, sets: 1))
        try spel.gooi(180); try spel.gooi(162) // 159 over
        XCTAssertThrowsError(try spel.gooi(159)) { XCTAssertEqual($0 as? Invoerfout, .uitgooiOnmogelijk) }
        XCTAssertEqual(spel.stand.rest, [159])
    }

    func testUitgooiWintLeg() throws {
        var spel = twee()
        XCTAssertEqual(try legVoorAanBeurt(&spel), .legGewonnen(0))
        XCTAssertEqual(spel.stand.legs, [1, 0])
        XCTAssertEqual(spel.stand.rest, [501, 501])
        XCTAssertNil(spel.laatste(0))
        XCTAssertEqual(spel.hoogsteUitgooi(0), 141)
        XCTAssertEqual(spel.honderdTachtigs(0), 2)
    }

    func testSetEnPotje() throws {
        var spel = twee(legs: 2, sets: 2)
        // A wint elke leg die hij begint, B ook: we laten A altijd winnen.
        func legA() throws -> Gebeurtenis {
            var laatste = Gebeurtenis.beurt
            for score in [180, 180, 141] {
                while spel.stand.aanBeurt != 0 { try spel.gooi(0) }
                laatste = try spel.gooi(score)
            }
            return laatste
        }
        XCTAssertEqual(try legA(), .legGewonnen(0))
        XCTAssertEqual(try legA(), .setGewonnen(0))
        XCTAssertEqual(spel.stand.sets, [1, 0])
        XCTAssertEqual(spel.stand.legs, [0, 0])
        XCTAssertEqual(try legA(), .legGewonnen(0))
        XCTAssertEqual(try legA(), .potjeGewonnen(0))
        XCTAssertEqual(spel.stand.winnaar, 0)
        XCTAssertEqual(spel.stand.legsTotaal, [4, 0])
        XCTAssertThrowsError(try spel.gooi(60)) { XCTAssertEqual($0 as? Invoerfout, .potjeIsKlaar) }
    }

    func testBeginnerWisseltPerLeg() throws {
        var spel = twee(legs: 2, sets: 3, beginner: 1)
        XCTAssertEqual(spel.stand.aanBeurt, 1)
        _ = try legVoorAanBeurt(&spel) // leg 1: B begint en wint
        XCTAssertEqual(spel.stand.aanBeurt, 0)
        _ = try legVoorAanBeurt(&spel) // leg 2: A begint en wint (1-1)
        XCTAssertEqual(spel.stand.aanBeurt, 1)
        _ = try legVoorAanBeurt(&spel) // leg 3: B wint de set
        XCTAssertEqual(spel.stand.sets, [0, 1])
        XCTAssertEqual(spel.stand.aanBeurt, 0, "ook over een set heen gaat het om en om")
    }

    func testOngedaanOverLegGrens() throws {
        var spel = twee()
        _ = try legVoorAanBeurt(&spel)
        XCTAssertEqual(spel.stand.legs, [1, 0])
        spel.ongedaan()
        XCTAssertEqual(spel.stand.legs, [0, 0])
        XCTAssertEqual(spel.stand.rest, [141, 501])
        XCTAssertEqual(spel.stand.aanBeurt, 0)
        XCTAssertEqual(spel.laatste(0)?.score, 180)
    }

    func testGemiddelde() throws {
        var spel = Spel(Instellingen(spelers: ["A"], legsPerSet: 1, sets: 1, startScore: 161))
        try spel.gooi(60)
        try spel.gooi(60)
        XCTAssertEqual(spel.gemiddelde(0), 60, accuracy: 0.001)
        try spel.gooi(41, pijlen: 3) // 41 kan niet met 1 pijl; 2 is het minst: blijft 3
        XCTAssertEqual(spel.gemiddelde(0), 161.0 / 9 * 3, accuracy: 0.001)
        spel.ongedaan()
        try spel.gooi(41, pijlen: 1) // minder dan het minimum (2) wordt 2
        XCTAssertEqual(spel.beurten.last?.pijlen, 2)
        XCTAssertEqual(spel.gemiddelde(0), 161.0 / 8 * 3, accuracy: 0.001)
    }

    func testEenSpeler() throws {
        var spel = Spel(Instellingen(spelers: ["A"], legsPerSet: 2, sets: 1))
        XCTAssertEqual(try legVoorAanBeurt(&spel), .legGewonnen(0))
        XCTAssertEqual(try legVoorAanBeurt(&spel), .potjeGewonnen(0))
    }

    func testRevancheWisseltBeginner() {
        let spel = twee(beginner: 0)
        XCTAssertEqual(spel.revanche().instellingen.beginner, 1)
        XCTAssertEqual(spel.revanche().beurten, [])
    }

    func testCodable() throws {
        var spel = twee()
        try spel.gooi(85)
        let terug = try JSONDecoder().decode(Spel.self, from: JSONEncoder().encode(spel))
        XCTAssertEqual(terug, spel)
    }
}
