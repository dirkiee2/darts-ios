import XCTest
@testable import Darts

final class CricketTests: XCTestCase {
    private func spel(legs: Int = 1, spelers: [String] = ["Jan", "Piet"]) -> CricketSpel {
        CricketSpel(CricketInstellingen(spelers: spelers, legs: legs))
    }

    /// Jan gooit drie pijlen op `doel`, Piet drie missers.
    private func rondeJan(_ s: inout CricketSpel, _ doel: Int, keer: Int = 1) throws {
        for _ in 0..<3 { try s.gooi(doel: doel, keer: keer) }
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
        try s.gooi(doel: 25, keer: 2)
        XCTAssertEqual(s.stand.marks[0][25], 2)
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
        var s = spel(legs: 2)
        for d in [20, 19, 18] { try s.gooi(doel: d, keer: 3) }
        try rondePietMis(&s)
        for d in [17, 16, 15] { try s.gooi(doel: d, keer: 3) }
        try rondePietMis(&s)
        try s.gooi(doel: 25, keer: 2)
        let e = try s.gooi(doel: 25, keer: 1)
        XCTAssertEqual(e, .legGewonnen(0))
        let st = s.stand
        XCTAssertEqual(st.legs, [1, 0])
        XCTAssertEqual(st.legNummer, 1)
        XCTAssertEqual(st.aanBeurt, 1)
        XCTAssertEqual(st.pijlInBeurt, 0)
        XCTAssertNil(st.winnaar)
        XCTAssertTrue(st.laatsteBeurt.isEmpty)
        XCTAssertEqual(st.punten, [0, 0])
        XCTAssertEqual(st.marks[0][20], 0)
        // Ongedaan herstelt de gewonnen leg.
        s.ongedaan()
        XCTAssertEqual(s.stand.legs, [0, 0])
        XCTAssertEqual(s.stand.aanBeurt, 0)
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
