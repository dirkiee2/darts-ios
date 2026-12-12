import XCTest
@testable import Darts

final class OefenenTests: XCTestCase {
    func testToevalZelfdeZaadZelfdeReeks() {
        var a = VasteToeval(zaad: 7), b = VasteToeval(zaad: 7), c = VasteToeval(zaad: 8)
        let ra = (0..<5).map { _ in a.next() }
        XCTAssertEqual(ra, (0..<5).map { _ in b.next() })
        XCTAssertNotEqual(ra, (0..<5).map { _ in c.next() })
    }

    func testSoortenEnUitleg() {
        XCTAssertEqual(OefenSoort.allCases.map(\.naam),
                       ["Bob's 27", "Rond de klok", "Uitgooi-training", "Shanghai", "Halve It"])
        XCTAssertFalse(OefenSoort.rondDeKlok.hogerIsBeter)
        XCTAssertTrue(OefenSoort.halveIt.hogerIsBeter)
        for s in OefenSoort.allCases { XCTAssertFalse(s.uitleg.isEmpty) }
    }

    // Bob's 27
    func testBobsAlleRondesEenKeerRaak() {
        var b = Bobs27()
        for _ in 1...21 { b.ronde(raak: 1) }
        XCTAssertTrue(b.klaar)
        XCTAssertEqual(b.score, 497)
    }

    func testBobsMisVanafStartStopt() {
        var b = Bobs27()
        for _ in 1...4 { b.ronde(raak: 0); XCTAssertFalse(b.klaar) }
        b.ronde(raak: 0)
        XCTAssertTrue(b.klaar)
        XCTAssertEqual(b.score, -3)
    }

    func testBobsDoelenEnOngedaan() {
        var b = Bobs27()
        XCTAssertEqual(b.doelTekst, "D1")
        XCTAssertEqual(b.voortgang, "Ronde 1 van 21")
        for _ in 1...20 { b.ronde(raak: 1) }
        XCTAssertEqual(b.doelTekst, "Bull")
        b.ronde(raak: 2)
        XCTAssertTrue(b.klaar)
        XCTAssertEqual(b.score, 27 + 420 + 100)
        b.ongedaan()
        XCTAssertFalse(b.klaar)
        XCTAssertEqual(b.score, 447)
        var leeg = Bobs27(); leeg.ongedaan()
        XCTAssertEqual(leeg, Bobs27())
    }

    // Rond de klok
    func testKlokPerfect() {
        var k = RondDeKlok()
        XCTAssertEqual(k.doelTekst, "1")
        for _ in 1...21 { k.pijl(raak: true) }
        XCTAssertTrue(k.klaar)
        XCTAssertEqual(k.score, 21)
    }

    func testKlokMissersEnTekst() {
        var k = RondDeKlok()
        for _ in 1...4 { k.pijl(raak: true) }
        k.pijl(raak: false)
        XCTAssertEqual(k.doelTekst, "5")
        XCTAssertEqual(k.voortgang, "Doel 5 van 21")
        XCTAssertEqual(k.score, 5)
        for _ in 1...16 { k.pijl(raak: true) }
        XCTAssertEqual(k.doelTekst, "Bull")
        k.pijl(raak: false)
        k.pijl(raak: true)
        XCTAssertTrue(k.klaar)
        XCTAssertEqual(k.score, 23)
        k.ongedaan()
        XCTAssertFalse(k.klaar)
        XCTAssertEqual(k.doelTekst, "Bull")
    }

    // Uitgooi-training
    func testUitgooiOpgaven() {
        for bereik in UitgooiBereik.allCases {
            let t = UitgooiTraining(bereik: bereik, zaad: 42)
            XCTAssertEqual(t.opgaven.count, 10)
            XCTAssertEqual(Set(t.opgaven).count, 10)
            for o in t.opgaven {
                XCTAssertTrue(bereik.bereik.contains(o))
                XCTAssertTrue(Uitgooi.kanUitgooien(o))
            }
        }
        XCTAssertEqual(UitgooiTraining(bereik: .hoog, zaad: 1).opgaven, UitgooiTraining(bereik: .hoog, zaad: 1).opgaven)
        XCTAssertNotEqual(UitgooiTraining(bereik: .hoog, zaad: 1).opgaven, UitgooiTraining(bereik: .hoog, zaad: 2).opgaven)
    }

    func testUitgooiVerloop() {
        var t = UitgooiTraining(bereik: .midden, zaad: 3)
        let eerste = t.opgaven[0]
        XCTAssertEqual(t.doelTekst, String(eerste))
        XCTAssertEqual(t.tip, Uitgooi.route(eerste)?.joined(separator: " · "))
        XCTAssertEqual(t.voortgang, "Opgave 1 van 10")
        for i in 0..<10 { t.opgave(gelukt: i % 2 == 0) }
        XCTAssertTrue(t.klaar)
        XCTAssertEqual(t.score, 5)
        XCTAssertNil(t.tip)
        t.ongedaan()
        XCTAssertFalse(t.klaar)
        XCTAssertEqual(t.score, 5)
        t.ongedaan()
        XCTAssertEqual(t.score, 4)
    }

    // Shanghai
    func testShanghaiBonus() {
        var s = Shanghai()
        s.pijl(1); s.pijl(2); s.pijl(3)
        XCTAssertEqual(s.score, 106)
        XCTAssertEqual(s.shanghais, 1)
        XCTAssertEqual(s.voortgang, "Ronde 2 van 7")
        XCTAssertEqual(s.doelTekst, "2")
    }

    func testShanghaiGeenBonusEnKlaar() {
        var s = Shanghai()
        s.pijl(1); s.pijl(1); s.pijl(3)
        XCTAssertEqual(s.shanghais, 0)
        XCTAssertEqual(s.score, 5)
        for _ in 0..<18 { s.pijl(0) }
        XCTAssertTrue(s.klaar)
        s.pijl(3)
        XCTAssertEqual(s.score, 5)
        s.ongedaan()
        XCTAssertFalse(s.klaar)
    }

    func testShanghaiOngedaanHaaltBonusWeg() {
        var s = Shanghai()
        s.pijl(1); s.pijl(2); s.pijl(3)
        s.ongedaan()
        XCTAssertEqual(s.shanghais, 0)
        XCTAssertEqual(s.score, 3)
    }

    // Halve It
    func testHalveItHalveert() throws {
        var h = HalveIt()
        XCTAssertEqual(h.doelTekst, "20")
        try h.ronde(punten: 0)
        XCTAssertEqual(h.score, 20)
        XCTAssertEqual(h.voortgang, "Ronde 2 van 7")
        try h.ronde(punten: 0)
        XCTAssertEqual(h.score, 10)
        try h.ronde(punten: 0)
        try h.ronde(punten: 0)
        XCTAssertEqual(h.score, 2)
        h.ongedaan()
        XCTAssertEqual(h.score, 5)
    }

    func testHalveItGeldigeEnOngeldigeInvoer() throws {
        var h = HalveIt()
        try h.ronde(punten: 60)
        XCTAssertEqual(h.score, 100)
        XCTAssertThrowsError(try h.ronde(punten: 145)) { XCTAssertEqual($0 as? Invoerfout, .onmogelijk) }
        XCTAssertThrowsError(try h.ronde(punten: 17))
        XCTAssertThrowsError(try h.ronde(punten: -16))
        XCTAssertThrowsError(try h.ronde(punten: 160))
        try h.ronde(punten: 144)
        XCTAssertEqual(h.doelTekst, "Een dubbel")
        XCTAssertThrowsError(try h.ronde(punten: 121))
        for ok in [130, 140, 150] { var d = h; try d.ronde(punten: ok) }
        for fout in [142, 148, 152] {
            var d = h
            XCTAssertThrowsError(try d.ronde(punten: fout)) { XCTAssertEqual($0 as? Invoerfout, .onmogelijk) }
        }
        XCTAssertThrowsError(try h.ronde(punten: 7))
        try h.ronde(punten: 120)
        XCTAssertThrowsError(try h.ronde(punten: 154))
        try h.ronde(punten: 153)
        XCTAssertEqual(h.doelTekst, "Een treble")
        XCTAssertThrowsError(try h.ronde(punten: 181))
        XCTAssertThrowsError(try h.ronde(punten: 4))
        try h.ronde(punten: 180)
        XCTAssertThrowsError(try h.ronde(punten: 163))
        try h.ronde(punten: 162)
        XCTAssertEqual(h.doelTekst, "Bull")
        XCTAssertThrowsError(try h.ronde(punten: 30))
        XCTAssertThrowsError(try h.ronde(punten: 175))
        try h.ronde(punten: 150)
        XCTAssertTrue(h.klaar)
        XCTAssertEqual(h.score, 100 + 144 + 120 + 153 + 180 + 162 + 150)
        let voor = h
        try h.ronde(punten: 0)
        XCTAssertEqual(h, voor)
        h.ongedaan()
        XCTAssertFalse(h.klaar)
    }

    func testOefeningCodableRoundtrip() throws {
        var t = UitgooiTraining(bereik: .laag, zaad: 9)
        t.opgave(gelukt: true)
        let data = try JSONEncoder().encode(t)
        XCTAssertEqual(try JSONDecoder().decode(UitgooiTraining.self, from: data), t)
        var h = HalveIt(); try h.ronde(punten: 20)
        XCTAssertEqual(try JSONDecoder().decode(HalveIt.self, from: JSONEncoder().encode(h)), h)
        var b = Bobs27(); b.ronde(raak: 2)
        XCTAssertEqual(try JSONDecoder().decode(Bobs27.self, from: JSONEncoder().encode(b)), b)
        var k = RondDeKlok(); k.pijl(raak: true); k.pijl(raak: false)
        XCTAssertEqual(try JSONDecoder().decode(RondDeKlok.self, from: JSONEncoder().encode(k)), k)
        var sh = Shanghai(); sh.pijl(1); sh.pijl(2); sh.pijl(3); sh.pijl(2)
        XCTAssertEqual(try JSONDecoder().decode(Shanghai.self, from: JSONEncoder().encode(sh)), sh)
    }

    func testHalveItEenenZestigOpTwintigKan() throws {
        var h = HalveIt()
        XCTAssertThrowsError(try h.ronde(punten: 61)) { XCTAssertEqual($0 as? Invoerfout, .onmogelijk) }
        try h.ronde(punten: 60)
    }

    func testBobsNaVroegEindeBlijftDoelStaan() {
        var b = Bobs27()
        for _ in 1...5 { b.ronde(raak: 0) }
        XCTAssertTrue(b.klaar)
        XCTAssertEqual(b.doelTekst, "D5")
        XCTAssertEqual(b.voortgang, "Ronde 5 van 21")
        let voor = b
        b.ronde(raak: 3)
        XCTAssertEqual(b, voor)
    }
}
