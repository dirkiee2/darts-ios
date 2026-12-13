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

    func testVoorbeeldWijzigtHetPotjeNiet() throws {
        var spel = Spel(Instellingen(spelers: ["A"]))
        try spel.gooi(180)
        try spel.gooi(180)
        let origineel = spel
        XCTAssertEqual(spel.voorbeeld(0), .rest(141))
        XCTAssertEqual(spel.voorbeeld(60), .rest(81))
        XCTAssertEqual(spel.voorbeeld(140), .bust)
        XCTAssertEqual(spel.voorbeeld(180), .bust)
        XCTAssertEqual(spel.voorbeeld(141), .uit)
        XCTAssertEqual(spel.voorbeeld(179), .ongeldig)
        XCTAssertEqual(spel.voorbeeld(200), .ongeldig)
        XCTAssertEqual(spel, origineel)
        let dubbel = Spel(Instellingen(spelers: ["A"], doubleIn: true))
        XCTAssertEqual(dubbel.voorbeeld(1), .ongeldig)
        XCTAssertEqual(dubbel.voorbeeld(40), .rest(461))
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

    func testOudeJsonZonderNieuweVelden() throws {
        let json = """
        {"instellingen":{"spelers":["A","B"],"legsPerSet":3,"sets":1,"beginner":0,"startScore":501},"beurten":[{"speler":0,"score":60,"bust":false,"pijlen":3,"uit":false}]}
        """
        let spel = try JSONDecoder().decode(Spel.self, from: Data(json.utf8))
        XCTAssertEqual(spel.stand.rest, [441, 501])
        XCTAssertFalse(spel.instellingen.doubleIn)
        XCTAssertNil(spel.instellingen.dartbot)
    }

    func testStartScore301en701() {
        XCTAssertEqual(Spel(Instellingen(spelers: ["A"], startScore: 301)).stand.rest, [301])
        XCTAssertEqual(Spel(Instellingen(spelers: ["A"], startScore: 701)).stand.rest, [701])
    }

    func testDoubleInNulTotIn() throws {
        var spel = Spel(Instellingen(spelers: ["A"], doubleIn: true))
        XCTAssertEqual(try spel.gooi(0), .beurt)
        XCTAssertEqual(spel.stand.isIn, [false])
        XCTAssertEqual(spel.stand.rest, [501])
        try spel.gooi(40)
        XCTAssertEqual(spel.stand.isIn, [true])
        XCTAssertEqual(spel.stand.rest, [461])
    }

    func testDoubleInWeigertOnmogelijkeEersteBeurt() throws {
        var spel = Spel(Instellingen(spelers: ["A"], doubleIn: true))
        for score in [1, 159, 162, 165, 168, 171, 174, 177, 180] {
            XCTAssertThrowsError(try spel.gooi(score)) { XCTAssertEqual($0 as? Invoerfout, .onmogelijk) }
        }
        XCTAssertTrue(spel.beurten.isEmpty)
        XCTAssertEqual(spel.stand.isIn, [false])
        for score in [0, 2, 50, 160, 170] {
            var vers = Spel(Instellingen(spelers: ["A"], doubleIn: true))
            XCTAssertNoThrow(try vers.gooi(score))
        }
    }

    func testDoubleInOnmogelijkeTotalenGeldenNietAlsJeErInZit() throws {
        var spel = Spel(Instellingen(spelers: ["A"], doubleIn: true))
        try spel.gooi(40)
        XCTAssertNoThrow(try spel.gooi(180))
    }

    func testDoubleInResetPerLeg() throws {
        var spel = Spel(Instellingen(spelers: ["A", "B"], legsPerSet: 2, doubleIn: true))
        for score in [40, 0, 180, 0, 180, 0, 101] { try spel.gooi(score) }
        XCTAssertEqual(spel.stand.legs, [1, 0])
        XCTAssertEqual(spel.stand.isIn, [false, false])
    }

    func testZonderDoubleInIedereenIn() {
        XCTAssertEqual(twee().stand.isIn, [true, true])
    }

    func testVierSpelersBeurtvolgorde() throws {
        var spel = Spel(Instellingen(spelers: ["A", "B", "C", "D"], legsPerSet: 2, beginner: 2))
        var volgorde: [Int] = []
        for _ in 0..<5 {
            volgorde.append(spel.stand.aanBeurt)
            try spel.gooi(0)
        }
        XCTAssertEqual(volgorde, [2, 3, 0, 1, 2])
        var vers = Spel(Instellingen(spelers: ["A", "B", "C", "D"], legsPerSet: 2, beginner: 2))
        _ = try legVoorAanBeurt(&vers)
        XCTAssertEqual(vers.stand.aanBeurt, 3)
    }

    func testPerPijlStandEnCorrectieOokNaOpslaan() throws {
        var spel = twee()
        XCTAssertNil(try spel.gooiPijl(20, keer: 3))
        XCTAssertEqual(spel.stand.rest, [441, 501])
        XCTAssertNil(try spel.gooiPijl(5))
        XCTAssertEqual(spel.beurtTotaal, 65)
        XCTAssertEqual(spel.stand.aanBeurt, 0)
        XCTAssertTrue(spel.beurten.isEmpty)
        XCTAssertThrowsError(try spel.gooi(60))
        spel = try JSONDecoder().decode(Spel.self, from: JSONEncoder().encode(spel))
        XCTAssertEqual(try spel.gooiPijl(20, keer: 2), .beurt)
        XCTAssertEqual(spel.stand.rest, [396, 501])
        XCTAssertEqual(spel.gemiddelde(0), 105)
        XCTAssertEqual(spel.stand.aanBeurt, 1)
        spel.ongedaan(perPijl: true)
        XCTAssertEqual(spel.worpen.map(\.tekst), ["T20", "5"])
        XCTAssertEqual(spel.stand.rest, [436, 501])
        spel.ongedaan(perPijl: true)
        XCTAssertEqual(spel.beurtTotaal, 60)
        try spel.gooiPijl(0)
        try spel.gooiPijl(25)
        XCTAssertEqual(spel.beurten.last?.score, 85)
    }

    func testPerPijlUitEnBust() throws {
        for vak in [20, 19, 25] {
            var spel = Spel(Instellingen(spelers: ["A", "B"], legsPerSet: 1, startScore: 40))
            try spel.gooiPijl(20)
            XCTAssertEqual(try spel.gooiPijl(vak), .bust)
            XCTAssertEqual(spel.stand.rest, [40, 40])
            XCTAssertEqual(spel.stand.aanBeurt, 1)
            XCTAssertEqual(spel.beurten.last?.pijlen, 3)
            spel.ongedaan(perPijl: true)
            XCTAssertEqual(spel.stand.rest, [20, 40])
            XCTAssertEqual(try spel.gooiPijl(10, keer: 2), .potjeGewonnen(0))
            XCTAssertEqual(spel.besteLeg(0), 2)
        }
        var bull = Spel(Instellingen(spelers: ["A"], legsPerSet: 1, startScore: 50))
        XCTAssertEqual(try bull.gooiPijl(25, keer: 2), .potjeGewonnen(0))
        XCTAssertEqual(bull.besteLeg(0), 1)
    }

    func testPerPijlDoubleInEnMis() throws {
        var spel = Spel(Instellingen(spelers: ["A"], doubleIn: true))
        for _ in 0..<3 { try spel.gooiPijl(0) }
        XCTAssertFalse(spel.stand.isIn[0])
        try spel.gooiPijl(20, keer: 3)
        XCTAssertEqual(spel.beurtTotaal, 0)
        try spel.gooiPijl(25, keer: 2)
        XCTAssertTrue(spel.stand.isIn[0])
        XCTAssertEqual(spel.stand.rest, [451])
        spel.ongedaan(perPijl: true)
        XCTAssertFalse(spel.stand.isIn[0])
        try spel.gooiPijl(16, keer: 2)
        try spel.gooiPijl(20)
        XCTAssertEqual(spel.beurten.last?.score, 52)
        XCTAssertEqual(spel.stand.rest, [449])
    }

    func testPijlOngeldigEnOudeOpslag() throws {
        let oud = #"{"instellingen":{"spelers":["A"]},"beurten":[{"speler":0,"score":60,"bust":false,"pijlen":3,"uit":false}]}"#
        var spel = try JSONDecoder().decode(Spel.self, from: Data(oud.utf8))
        XCTAssertEqual(spel.stand.rest, [441])
        for (vak, keer) in [(25, 3), (0, 2), (21, 1), (-1, 1), (20, 4)] {
            XCTAssertThrowsError(try spel.gooiPijl(vak, keer: keer))
        }
        XCTAssertTrue(spel.worpen.isEmpty)
        spel.ongedaan(perPijl: true)
        XCTAssertEqual(spel.stand.rest, [501])
    }

    func testGooiBust() throws {
        var spel = Spel(Instellingen(spelers: ["A"], legsPerSet: 1, startScore: 32))
        XCTAssertEqual(try spel.gooiBust(), .bust)
        XCTAssertEqual(spel.stand.rest, [32])
        XCTAssertEqual(spel.beurten.last?.bust, true)
        XCTAssertEqual(spel.beurten.last?.pijlen, 3)
    }
}
