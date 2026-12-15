import XCTest
@testable import Darts

final class KillerTests: XCTestCase {
    private func spel(namen: [String] = ["Jan", "Piet", "Klaas"], nummers: [Int] = [20, 19, 18],
                      levens: Int = 3, beginner: Int = 0) -> KillerSpel {
        KillerSpel(KillerInstellingen(spelers: namen, nummers: nummers, levens: levens, beginner: beginner))
    }

    /// Gooit een hele beurt: de gegeven doelen, daarna mis tot er drie pijlen zijn.
    private func beurt(_ s: inout KillerSpel, _ doelen: [Int?] = []) {
        for d in doelen { s.gooi(d) }
        for _ in doelen.count..<3 { s.gooi(nil) }
    }

    func testStandaardLevensEnBegin() {
        let s = spel()
        XCTAssertEqual(s.instellingen.levens, 3)
        XCTAssertEqual(s.stand.levens, [3, 3, 3])
        XCTAssertEqual(s.stand.killer, [false, false, false])
        XCTAssertEqual(s.stand.aanBeurt, 0)
        XCTAssertEqual(s.stand.pijlInBeurt, 0)
        XCTAssertNil(s.stand.winnaar)
        XCTAssertNil(s.stand.laatste)
    }

    func testBeginnerBepaaltWieAanBeurtIs() {
        XCTAssertEqual(spel(beginner: 2).stand.aanBeurt, 2)
    }

    func testEigenDubbelMaaktKiller() {
        var s = spel()
        s.gooi(0)
        XCTAssertEqual(s.stand.killer, [true, false, false])
        XCTAssertEqual(s.stand.laatste, .killer(0))
        XCTAssertEqual(s.stand.levens, [3, 3, 3])
    }

    func testDubbelVanAnderDoetNietsAlsJeGeenKillerBent() {
        var s = spel()
        s.gooi(1)
        XCTAssertEqual(s.stand.levens, [3, 3, 3])
        XCTAssertEqual(s.stand.laatste, .niets)
        XCTAssertEqual(s.stand.killer, [false, false, false])
    }

    func testKillerRaaktAnderEnDieVerliestLeven() {
        var s = spel()
        s.gooi(0)
        s.gooi(1)
        XCTAssertEqual(s.stand.levens, [3, 2, 3])
        XCTAssertEqual(s.stand.laatste, .levenKwijt(1))
    }

    func testKillerRaaktEigenDubbelEnVerliestZelfLeven() {
        var s = spel()
        s.gooi(0)
        s.gooi(0)
        XCTAssertEqual(s.stand.levens, [2, 3, 3])
        XCTAssertEqual(s.stand.laatste, .levenKwijt(0))
        XCTAssertTrue(s.stand.killer[0])
    }

    func testMisDoetNiets() {
        var s = spel()
        s.gooi(nil)
        XCTAssertEqual(s.stand.laatste, .niets)
        XCTAssertEqual(s.stand.pijlInBeurt, 1)
    }

    func testNaDriePijlenVolgendeSpeler() {
        var s = spel()
        s.gooi(nil)
        s.gooi(nil)
        XCTAssertEqual(s.stand.aanBeurt, 0)
        XCTAssertEqual(s.stand.pijlInBeurt, 2)
        s.gooi(nil)
        XCTAssertEqual(s.stand.aanBeurt, 1)
        XCTAssertEqual(s.stand.pijlInBeurt, 0)
        XCTAssertEqual(s.stand.beurt, [])
    }

    func testBeurtBevatPijlenVanLopendeBeurt() {
        var s = spel()
        s.gooi(0)
        s.gooi(nil)
        XCTAssertEqual(s.stand.beurt, [0, nil])
    }

    func testLaatsteSpelerDaarnaWeerEerste() {
        var s = spel()
        beurt(&s)
        beurt(&s)
        beurt(&s)
        XCTAssertEqual(s.stand.aanBeurt, 0)
    }

    func testLevensNulIsUitEnVolgordeWordtBijgehouden() {
        var s = spel(levens: 1)
        s.gooi(0)          // Jan killer
        s.gooi(1)          // Piet uit
        XCTAssertEqual(s.stand.levens, [1, 0, 1])
        XCTAssertEqual(s.stand.laatste, .uit(1))
        XCTAssertEqual(s.stand.uitVolgorde, [1])
        XCTAssertNil(s.stand.winnaar)
    }

    func testUitSpelerWordtOvergeslagen() {
        var s = spel(levens: 1)
        s.gooi(0)
        s.gooi(1)          // Piet uit
        s.gooi(nil)        // einde beurt Jan
        XCTAssertEqual(s.stand.aanBeurt, 2)
        s.gooi(nil); s.gooi(nil); s.gooi(nil)
        XCTAssertEqual(s.stand.aanBeurt, 0)
    }

    func testDubbelVanUitSpelerDoetNiets() {
        var s = spel(levens: 1)
        s.gooi(0)
        s.gooi(1)          // Piet uit
        s.gooi(1)          // nog eens Piet: niets
        XCTAssertEqual(s.stand.levens, [1, 0, 1])
        XCTAssertEqual(s.stand.laatste, .niets)
        XCTAssertNil(s.stand.winnaar)
    }

    func testJezelfUitGooienEindigtBeurtMeteen() {
        var s = spel(levens: 1, beginner: 0)
        s.gooi(0)          // killer
        s.gooi(0)          // zelf uit
        XCTAssertEqual(s.stand.laatste, .uit(0))
        XCTAssertEqual(s.stand.uitVolgorde, [0])
        XCTAssertEqual(s.stand.aanBeurt, 1)
        XCTAssertEqual(s.stand.pijlInBeurt, 0)
        XCTAssertEqual(s.stand.beurt, [])
        XCTAssertNil(s.stand.winnaar)
    }

    func testWinnenMiddenInEenBeurt() {
        var s = spel(namen: ["Jan", "Piet"], nummers: [20, 19], levens: 1)
        s.gooi(0)
        s.gooi(1)
        XCTAssertEqual(s.stand.winnaar, 0)
        XCTAssertEqual(s.stand.laatste, .gewonnen(0))
        XCTAssertEqual(s.stand.pijlInBeurt, 2)
        XCTAssertEqual(s.stand.uitVolgorde, [1])
    }

    func testNaWinstGebeurtErNietsMeer() {
        var s = spel(namen: ["Jan", "Piet"], nummers: [20, 19], levens: 1)
        s.gooi(0)
        s.gooi(1)
        let voor = s
        s.gooi(0)
        s.gooi(nil)
        XCTAssertEqual(s, voor)
    }

    func testWinnaarKanOokDoorEigenFoutGeenWinnaarWordenMaarAnderWint() {
        var s = spel(namen: ["Jan", "Piet"], nummers: [20, 19], levens: 1)
        s.gooi(0)          // Jan killer
        s.gooi(0)          // Jan uit, Piet wint
        XCTAssertEqual(s.stand.winnaar, 1)
        XCTAssertEqual(s.stand.laatste, .gewonnen(1))
    }

    func testDoelBuitenSpelersDoetNiets() {
        var s = spel()
        s.gooi(3)
        s.gooi(-1)
        XCTAssertTrue(s.pijlen.isEmpty)
        XCTAssertEqual(s.stand.pijlInBeurt, 0)
    }

    func testOngedaanHaaltLaatstePijlWeg() {
        var s = spel()
        s.gooi(0)
        s.gooi(1)
        s.ongedaan()
        XCTAssertEqual(s.stand.levens, [3, 3, 3])
        XCTAssertEqual(s.stand.laatste, .killer(0))
        XCTAssertEqual(s.pijlen.count, 1)
    }

    func testOngedaanOverBeurtwisselHeen() {
        var s = spel()
        beurt(&s)
        XCTAssertEqual(s.stand.aanBeurt, 1)
        s.ongedaan()
        XCTAssertEqual(s.stand.aanBeurt, 0)
        XCTAssertEqual(s.stand.pijlInBeurt, 2)
        XCTAssertEqual(s.stand.beurt, [nil, nil])
    }

    func testOngedaanNaWinstHervatSpel() {
        var s = spel(namen: ["Jan", "Piet"], nummers: [20, 19], levens: 1)
        s.gooi(0)
        s.gooi(1)
        s.ongedaan()
        XCTAssertNil(s.stand.winnaar)
        XCTAssertEqual(s.stand.levens, [1, 1])
    }

    func testOngedaanOpLeegSpelDoetNiets() {
        var s = spel()
        s.ongedaan()
        XCTAssertTrue(s.pijlen.isEmpty)
    }

    func testEindvolgorde() {
        var s = spel(levens: 1)
        s.gooi(0)          // Jan killer
        s.gooi(1)          // Piet uit
        s.gooi(nil)
        s.gooi(1); s.gooi(nil); s.gooi(nil)   // Klaas: dubbel van uit-speler doet niets
        XCTAssertEqual(s.stand.aanBeurt, 0)
        s.gooi(2)          // Jan raakt Klaas: uit, Jan wint
        XCTAssertEqual(s.stand.winnaar, 0)
        XCTAssertEqual(s.stand.uitVolgorde, [1, 2])
        XCTAssertEqual(s.stand.eindvolgorde, [0, 2, 1])
    }

    func testEindvolgordeZonderWinnaarIsLeeg() {
        XCTAssertEqual(spel().stand.eindvolgorde, [])
    }

    func testLotingGeeftVerschillendeGetallenTussenEenEnTwintig() {
        for zaad in UInt64(0)..<50 {
            var rng = VasteToeval(zaad: zaad)
            let n = KillerInstellingen.loting(aantal: 8, rng: &rng)
            XCTAssertEqual(n.count, 8)
            XCTAssertEqual(Set(n).count, 8)
            XCTAssertTrue(n.allSatisfy { (1...20).contains($0) })
        }
        var rng = VasteToeval(zaad: 1)
        XCTAssertEqual(Set(KillerInstellingen.loting(aantal: 20, rng: &rng)), Set(1...20))
    }

    func testLotingIsVastBijZelfdeZaad() {
        var a = VasteToeval(zaad: 5), b = VasteToeval(zaad: 5)
        XCTAssertEqual(KillerInstellingen.loting(aantal: 6, rng: &a), KillerInstellingen.loting(aantal: 6, rng: &b))
    }

    func testCodableRondreis() throws {
        var s = spel()
        s.gooi(0); s.gooi(1); s.gooi(nil)
        let data = try JSONEncoder().encode(s)
        let terug = try JSONDecoder().decode(KillerSpel.self, from: data)
        XCTAssertEqual(terug, s)
        XCTAssertEqual(terug.stand, s.stand)
    }

    func testKapotteJSONGooitFout() {
        let basis = #""spelers":["Jan","Piet"],"nummers":[20,19]"#
        let gevallen = [
            #"{"instellingen":{\#(basis),"levens":3,"beginner":0},"pijlen":[5]}"#,
            #"{"instellingen":{\#(basis),"levens":3,"beginner":0},"pijlen":[-1]}"#,
            #"{"instellingen":{"spelers":["Jan"],"nummers":[20],"levens":3,"beginner":0},"pijlen":[]}"#,
            #"{"instellingen":{"spelers":["Jan","Piet"],"nummers":[20,20],"levens":3,"beginner":0},"pijlen":[]}"#,
            #"{"instellingen":{"spelers":["Jan","Piet"],"nummers":[20,21],"levens":3,"beginner":0},"pijlen":[]}"#,
            #"{"instellingen":{"spelers":["Jan","Piet"],"nummers":[20],"levens":3,"beginner":0},"pijlen":[]}"#,
            #"{"instellingen":{\#(basis),"levens":6,"beginner":0},"pijlen":[]}"#,
            #"{"instellingen":{\#(basis),"levens":3,"beginner":2},"pijlen":[]}"#,
            // pijl na de winst
            #"{"instellingen":{\#(basis),"levens":1,"beginner":0},"pijlen":[0,1,0]}"#,
            "{}", "kapot",
        ]
        for json in gevallen {
            XCTAssertThrowsError(try JSONDecoder().decode(KillerSpel.self, from: Data(json.utf8)), json)
        }
    }

    func testOmroep() {
        let namen = ["Jan", "Piet", "Klaas"]
        XCTAssertEqual(Omroep.killer(.killer(1), namen: namen), "Piet is killer")
        XCTAssertEqual(Omroep.killer(.uit(0), namen: namen), "Jan is uit")
        XCTAssertEqual(Omroep.killer(.gewonnen(2), namen: namen), "Klaas wint")
        XCTAssertNil(Omroep.killer(.levenKwijt(0), namen: namen))
        XCTAssertNil(Omroep.killer(.niets, namen: namen))
        XCTAssertNil(Omroep.killer(.killer(9), namen: namen))
    }
}
