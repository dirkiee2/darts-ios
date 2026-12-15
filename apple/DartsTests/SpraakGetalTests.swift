import XCTest
@testable import Darts

final class SpraakGetalTests: XCTestCase {
    private static let eenheid = ["", "een", "twee", "drie", "vier", "vijf", "zes", "zeven", "acht", "negen"]
    private static let teens = ["tien", "elf", "twaalf", "dertien", "veertien", "vijftien", "zestien",
                                "zeventien", "achttien", "negentien"]
    private static let tien = ["", "", "twintig", "dertig", "veertig", "vijftig", "zestig", "zeventig", "tachtig", "negentig"]

    /// Het getal (0…99) als woord, met "en" of "ën" achter de eenheid.
    private func onder100(_ n: Int, trema: Bool) -> String {
        if n < 10 { return n == 0 ? "nul" : Self.eenheid[n] }
        if n < 20 { return Self.teens[n - 10] }
        let e = n % 10, t = n / 10
        if e == 0 { return Self.tien[t] }
        let u = Self.eenheid[e]
        let klinker = u.hasSuffix("e")
        return u + (klinker && trema ? "ën" : "en") + Self.tien[t]
    }

    private func uitspraak(_ n: Int, trema: Bool = true, spaties: Bool = false) -> String {
        if n < 100 { return onder100(n, trema: trema) }
        let rest = n - 100
        if rest == 0 { return "honderd" }
        return "honderd" + (spaties ? " " : "") + onder100(rest, trema: trema)
    }

    func testAlleGetallenAlsWoord() {
        for n in 0...180 {
            XCTAssertEqual(SpraakGetal.lees(uitspraak(n)), .score(n), uitspraak(n))
            XCTAssertEqual(SpraakGetal.lees(uitspraak(n, trema: false)), .score(n), uitspraak(n, trema: false))
            XCTAssertEqual(SpraakGetal.lees(uitspraak(n, spaties: true)), .score(n), uitspraak(n, spaties: true))
        }
    }

    func testAlleGetallenAlsCijfers() {
        for n in 0...180 { XCTAssertEqual(SpraakGetal.lees("\(n)"), .score(n)) }
    }

    func testGesplitsteWoorden() {
        XCTAssertEqual(SpraakGetal.lees("twee en twintig"), .score(22))
        XCTAssertEqual(SpraakGetal.lees("tweeen twintig"), .score(22))
        XCTAssertEqual(SpraakGetal.lees("twee ën twintig"), .score(22))
        XCTAssertEqual(SpraakGetal.lees("een en twintig"), .score(21))
        XCTAssertEqual(SpraakGetal.lees("één en twintig"), .score(21))
        XCTAssertEqual(SpraakGetal.lees("drie en tachtig"), .score(83))
        XCTAssertEqual(SpraakGetal.lees("honderd en vijf"), .score(105))
        XCTAssertEqual(SpraakGetal.lees("honderd vijf en veertig"), .score(145))
        XCTAssertEqual(SpraakGetal.lees("honderd vijfenveertig"), .score(145))
        XCTAssertEqual(SpraakGetal.lees("honderd veertig"), .score(140))
    }

    func testEenEnEnArtikel() {
        XCTAssertEqual(SpraakGetal.lees("een"), .score(1))
        XCTAssertEqual(SpraakGetal.lees("één"), .score(1))
        XCTAssertEqual(SpraakGetal.lees("een honderd"), .score(100))
        XCTAssertEqual(SpraakGetal.lees("een honderd tachtig"), .score(180))
    }

    func testVoorbeeldenUitHetPlan() {
        XCTAssertEqual(SpraakGetal.lees("eenëntwintig"), .score(21))
        XCTAssertEqual(SpraakGetal.lees("tweeëntwintig"), .score(22))
        XCTAssertEqual(SpraakGetal.lees("drieëntachtig"), .score(83))
        XCTAssertEqual(SpraakGetal.lees("honderdeen"), .score(101))
        XCTAssertEqual(SpraakGetal.lees("honderdtachtig"), .score(180))
    }

    func testNulWoorden() {
        for w in ["niks", "niets", "geen", "mis", "nul", "Niets!"] {
            XCTAssertEqual(SpraakGetal.lees(w), .score(0), w)
        }
    }

    func testTerugWoorden() {
        for w in ["terug", "ongedaan", "Terug!", "terug maar", "even ongedaan"] {
            XCTAssertEqual(SpraakGetal.lees(w), .terug, w)
        }
    }

    func testHoofdlettersLeestekensEnPunten() {
        XCTAssertEqual(SpraakGetal.lees("Zestig punten."), .score(60))
        XCTAssertEqual(SpraakGetal.lees("  ZESTIG  "), .score(60))
        XCTAssertEqual(SpraakGetal.lees("Honderd, veertig!"), .score(140))
        XCTAssertEqual(SpraakGetal.lees("60 punt"), .score(60))
        XCTAssertEqual(SpraakGetal.lees("vijf en zestig punten"), .score(65))
    }

    func testBoven180EnOnzin() {
        XCTAssertNil(SpraakGetal.lees("181"))
        XCTAssertNil(SpraakGetal.lees("honderd negentig"))
        XCTAssertNil(SpraakGetal.lees("999"))
        XCTAssertNil(SpraakGetal.lees("99999999999999999999"))
        XCTAssertNil(SpraakGetal.lees(""))
        XCTAssertNil(SpraakGetal.lees("hallo wereld"))
        XCTAssertNil(SpraakGetal.lees("1 80"))
    }

    func testLaatsteGetalTelt() {
        XCTAssertEqual(SpraakGetal.lees("zestig eh honderd"), .score(100))
        XCTAssertEqual(SpraakGetal.lees("zestig uh 45"), .score(45))
        XCTAssertEqual(SpraakGetal.lees("honderd veertig eh zestig"), .score(60))
        XCTAssertEqual(SpraakGetal.lees("dat was zestig"), .score(60))
        XCTAssertEqual(SpraakGetal.lees("score is honderd"), .score(100))
    }

    func testPraatjeIsGeenScore() {
        for zin in ["dat was een goeie", "tien uur", "geen idee", "het ging fout", "fout", "zestig terug",
                    "terug zestig", "negentig mis", "ik gooide 26", "ongedaan maken", "drie pijlen",
                    "dubbel twintig", "triple twintig", "geen punten meer", "nee zestig"] {
            XCTAssertNil(SpraakGetal.lees(zin), zin)
        }
    }

    func testCommandoAlleenAlsLosWoord() {
        XCTAssertEqual(SpraakGetal.lees("geen punten"), .score(0))
        XCTAssertEqual(SpraakGetal.lees("Mis!"), .score(0))
        XCTAssertEqual(SpraakGetal.lees("Terug."), .terug)
    }

    func testRandgevallen() {
        XCTAssertEqual(SpraakGetal.lees("honderdeneen"), .score(101))
        XCTAssertEqual(SpraakGetal.lees("honderdenvijf"), .score(105))
        XCTAssertNil(SpraakGetal.lees("100 40"))
    }
}
