import XCTest
@testable import Darts

final class CricketTests: XCTestCase {
    private func spel(legs: Int = 1, spelers: [String] = ["Jan", "Piet"]) -> CricketSpel {
        CricketSpel(CricketInstellingen(spelers: spelers, legs: legs))
    }

    /// De speler die aan de beurt is gooit de gegeven pijlen; de rest van de beurt is mis.
    private func beurt(_ s: inout CricketSpel, _ pijlen: [(Int, Int)] = []) throws {
        for (d, k) in pijlen { try s.gooi(doel: d, keer: k) }
        for _ in pijlen.count..<3 { try s.gooi(doel: nil, keer: 1) }
    }

    private func rondePietMis(_ s: inout CricketSpel) throws {
        for _ in 0..<3 { try s.gooi(doel: nil, keer: 1) }
    }

    func testDrieMarksSluiten() throws {
        var s = spel()
        try s.gooi(doel: 20, keer: 2)
        XCTAssertEqual(s.stand.marks[0][20], 2)
        try s.gooi(doel: 20, keer: 1)
        XCTAssertEqual(s.stand.marks[0][20], 3)
        XCTAssertEqual(s.stand.punten, [0, 0])
    }

    func testScorenAlleenAlsAnderOpen() throws {
        var s = spel()
        try s.gooi(doel: 20, keer: 3)
        try s.gooi(doel: 20, keer: 2)
        XCTAssertEqual(s.stand.punten, [40, 0])
        XCTAssertEqual(s.stand.marks[0][20], 3)
    }

    func testGeenPuntenAlsIedereenDicht() throws {
        var s = spel()
        try s.gooi(doel: 20, keer: 3)
        try s.gooi(doel: nil, keer: 1)
        try s.gooi(doel: nil, keer: 1)
        try s.gooi(doel: 20, keer: 3)
        try s.gooi(doel: nil, keer: 1)
        try s.gooi(doel: nil, keer: 1)
        try s.gooi(doel: 20, keer: 3)
        XCTAssertEqual(s.stand.punten, [0, 0])
    }

    func testBullGeenTreble() throws {
        var s = spel()
        XCTAssertThrowsError(try s.gooi(doel: 25, keer: 3)) { XCTAssertEqual($0 as? Invoerfout, .onmogelijk) }
        XCTAssertThrowsError(try s.gooi(doel: 14, keer: 1)) { XCTAssertEqual($0 as? Invoerfout, .onmogelijk) }
        XCTAssertThrowsError(try s.gooi(doel: 20, keer: 4)) { XCTAssertEqual($0 as? Invoerfout, .onmogelijk) }
        XCTAssertTrue(s.pijlen.isEmpty)
        XCTAssertThrowsError(try s.gooi(doel: 20, keer: 0)) { XCTAssertEqual($0 as? Invoerfout, .onmogelijk) }
        try s.gooi(doel: 25, keer: 2)
        XCTAssertEqual(s.stand.marks[0][25], 2)
        try s.gooi(doel: nil, keer: 3)
        XCTAssertEqual(s.pijlen.last?.keer, 0)
        XCTAssertNil(s.pijlen.last?.doel)
    }

    /// Jan sluit alles; Piet gooit tussendoor niets. Geeft het spel vlak voor Jans laatste pijl terug.
    private func janBijnaKlaar() throws -> CricketSpel {
        var s = spel()
        for d in [20, 19, 18] { try s.gooi(doel: d, keer: 3) }
        try rondePietMis(&s)
        for d in [17, 16, 15] { try s.gooi(doel: d, keer: 3) }
        try rondePietMis(&s)
        try s.gooi(doel: 25, keer: 2)
        return s
    }

    func testWinstMetGelijkePunten() throws {
        var s = try janBijnaKlaar()
        let e = try s.gooi(doel: 25, keer: 1)
        XCTAssertEqual(e, .potjeGewonnen(0))
        XCTAssertEqual(s.stand.winnaar, 0)
        XCTAssertEqual(s.stand.legs, [1, 0])
        XCTAssertThrowsError(try s.gooi(doel: 20, keer: 1)) { XCTAssertEqual($0 as? Invoerfout, .potjeIsKlaar) }
    }

    func testGeenWinstMetMinderPunten() throws {
        var t = spel()
        try t.gooi(doel: 20, keer: 3)
        try t.gooi(doel: nil, keer: 1); try t.gooi(doel: nil, keer: 1)
        try t.gooi(doel: 19, keer: 3); try t.gooi(doel: 19, keer: 1) // Piet sluit 19 en scoort 19 punten
        try t.gooi(doel: nil, keer: 1)
        XCTAssertEqual(t.stand.punten, [0, 19])
        for d in [19, 18, 17] { try t.gooi(doel: d, keer: 3) }
        try rondePietMis(&t)
        try t.gooi(doel: 16, keer: 3); try t.gooi(doel: 15, keer: 3); try t.gooi(doel: 25, keer: 2)
        try rondePietMis(&t)
        let e = try t.gooi(doel: 25, keer: 1)
        XCTAssertEqual(e, .beurt)
        XCTAssertNil(t.stand.winnaar)
        XCTAssertEqual(t.stand.marks[0][25], 3)
    }

    func testBeurtWisseltNaDriePijlen() throws {
        var s = spel()
        try s.gooi(doel: 20, keer: 1)
        XCTAssertEqual(s.stand.aanBeurt, 0)
        XCTAssertEqual(s.stand.pijlInBeurt, 1)
        try s.gooi(doel: 19, keer: 1)
        XCTAssertEqual(s.stand.laatsteBeurt.count, 2)
        let e = try s.gooi(doel: nil, keer: 1)
        XCTAssertEqual(e, .beurt)
        XCTAssertEqual(s.stand.aanBeurt, 1)
        XCTAssertEqual(s.stand.pijlInBeurt, 0)
        XCTAssertTrue(s.stand.laatsteBeurt.isEmpty)
    }

    func testOngedaanPerPijlOverBeurtgrens() throws {
        var s = spel()
        try s.gooi(doel: 20, keer: 1); try s.gooi(doel: 19, keer: 1); try s.gooi(doel: 18, keer: 1)
        try s.gooi(doel: 17, keer: 2)
        XCTAssertEqual(s.stand.aanBeurt, 1)
        s.ongedaan()
        XCTAssertEqual(s.stand.aanBeurt, 1)
        XCTAssertEqual(s.stand.pijlInBeurt, 0)
        s.ongedaan()
        XCTAssertEqual(s.stand.aanBeurt, 0)
        XCTAssertEqual(s.stand.pijlInBeurt, 2)
        XCTAssertEqual(s.stand.marks[0][18], 0)
        XCTAssertEqual(s.stand.marks[0][19], 1)
        for _ in 0..<5 { s.ongedaan() }
        XCTAssertTrue(s.pijlen.isEmpty)
    }

    func testVolgendeLegAndereBeginner() throws {
        // Piet (1) begint; Klaas (2) wint leg 1. Volgende beginner: (1 + 1) % 3 = 2, niet winnaar + 1 (= 0).
        let i = CricketInstellingen(spelers: ["Jan", "Piet", "Klaas"], legs: 2, beginner: 1)
        var s = CricketSpel(i)
        XCTAssertEqual(s.stand.aanBeurt, 1)
        for k in [[(20, 3), (19, 3), (18, 3)], [(17, 3), (16, 3), (15, 3)]] {
            try beurt(&s)                       // Piet
            try beurt(&s, k)                    // Klaas
            try beurt(&s)                       // Jan
        }
        try beurt(&s)                           // Piet
        try s.gooi(doel: 25, keer: 2)
        let laatste = try s.gooi(doel: 25, keer: 1)
        XCTAssertEqual(laatste, .legGewonnen(2))
        let st = s.stand
        XCTAssertEqual(st.legs, [0, 0, 1])
        XCTAssertEqual(st.legNummer, 1)
        XCTAssertEqual(st.aanBeurt, 2)
        XCTAssertEqual(st.pijlInBeurt, 0)
        XCTAssertTrue(st.laatsteBeurt.isEmpty)
        XCTAssertEqual(st.punten, [0, 0, 0])
        XCTAssertEqual(st.marks[2][20], 0)
        s.ongedaan()
        XCTAssertEqual(s.stand.legs, [0, 0, 0])
        XCTAssertEqual(s.stand.aanBeurt, 2)
        XCTAssertEqual(s.stand.legNummer, 0)
    }

    func testScoortZolangEenAnderOpenIs() throws {
        var s = spel(spelers: ["Jan", "Piet", "Klaas"])
        try beurt(&s, [(20, 3)])      // Jan sluit
        try beurt(&s, [(20, 3)])      // Piet sluit, Klaas nog open
        try beurt(&s)                 // Klaas mist
        try beurt(&s, [(20, 1)])      // Jan scoort
        XCTAssertEqual(s.stand.punten, [20, 0, 0])
        try beurt(&s)                 // Piet mist
        try beurt(&s, [(20, 3)])      // Klaas sluit
        try beurt(&s, [(20, 1)])      // Jan: iedereen dicht
        XCTAssertEqual(s.stand.punten, [20, 0, 0])
    }

    func testSluitenEnScorenInEenPijl() throws {
        var s = spel()
        try s.gooi(doel: 20, keer: 2)
        try s.gooi(doel: 20, keer: 3)
        XCTAssertEqual(s.stand.marks[0][20], 3)
        XCTAssertEqual(s.stand.punten, [40, 0])
    }

    func testWinOpDerdePijlBewaartBeurt() throws {
        var s = spel()
        try beurt(&s, [(20, 3), (19, 3), (18, 3)])
        try beurt(&s)
        try beurt(&s, [(17, 3), (16, 3), (15, 3)])
        try beurt(&s)
        try s.gooi(doel: nil, keer: 1)
        try s.gooi(doel: 25, keer: 2)
        let e = try s.gooi(doel: 25, keer: 1)
        XCTAssertEqual(e, .potjeGewonnen(0))
        XCTAssertEqual(s.stand.pijlInBeurt, 3)
        XCTAssertEqual(s.stand.laatsteBeurt.count, 3)
        XCTAssertEqual(s.stand.aanBeurt, 0)
    }

    func testKapotteJSONGooitFout() {
        let slecht = [
            #"{"instellingen":{"spelers":["Jan"],"legs":1,"beginner":0},"pijlen":[]}"#,
            #"{"instellingen":{"spelers":["Jan","Piet"],"legs":9,"beginner":0},"pijlen":[]}"#,
            #"{"instellingen":{"spelers":["Jan","Piet"],"legs":1,"beginner":5},"pijlen":[]}"#,
            #"{"instellingen":{"spelers":[],"legs":1,"beginner":0},"pijlen":[]}"#,
            #"{"instellingen":{"spelers":["Jan","Piet"],"legs":1,"beginner":0},"pijlen":[{"speler":7,"doel":20,"keer":1}]}"#,
            #"{"instellingen":{"spelers":["Jan","Piet"],"legs":1,"beginner":0},"pijlen":[{"speler":0,"doel":14,"keer":1}]}"#,
            #"{"instellingen":{"spelers":["Jan","Piet"],"legs":1,"beginner":0},"pijlen":[{"speler":0,"doel":25,"keer":3}]}"#,
            #"{"instellingen":{"spelers":["Jan","Piet"],"legs":1,"beginner":0},"pijlen":[{"speler":0,"doel":20,"keer":4}]}"#,
        ]
        for json in slecht {
            XCTAssertThrowsError(try JSONDecoder().decode(CricketSpel.self, from: Data(json.utf8)), json)
        }
    }

    func testMarksPerRonde() throws {
        var s = spel()
        XCTAssertEqual(s.marksPerRonde(0), 0)
        try s.gooi(doel: 20, keer: 3)
        try s.gooi(doel: 20, keer: 2)
        try s.gooi(doel: nil, keer: 1)
        XCTAssertEqual(s.marksPerRonde(0), 5, accuracy: 0.0001)
        XCTAssertEqual(s.marksPerRonde(1), 0)
        for _ in 0..<3 { try s.gooi(doel: nil, keer: 1) } // Piet
        try s.gooi(doel: 19, keer: 1)
        try s.gooi(doel: nil, keer: 1)
        try s.gooi(doel: 19, keer: 1)
        XCTAssertEqual(s.marksPerRonde(0), 3.5, accuracy: 0.0001) // 7 marks in 2 rondes
        // Marks op een getal dat iedereen dicht heeft tellen ook mee.
        var t = spel()
        try beurt(&t, [(20, 3)])
        try beurt(&t, [(20, 3)])
        try beurt(&t, [(20, 3)])
        XCTAssertEqual(t.marksPerRonde(0), 3, accuracy: 0.0001) // 6 marks in 2 rondes
    }

    func testCodable() throws {
        var s = spel(legs: 3, spelers: ["Jan", "Piet", "Klaas"])
        try s.gooi(doel: 20, keer: 3)
        try s.gooi(doel: nil, keer: 1)
        let data = try JSONEncoder().encode(s)
        let terug = try JSONDecoder().decode(CricketSpel.self, from: data)
        XCTAssertEqual(terug, s)
        XCTAssertEqual(terug.stand, s.stand)
    }
}
