import XCTest
@testable import Darts

final class UitslagTests: XCTestCase {
    func testUitslagBewaartNieuweCijfers() throws {
        let spel = try XCTUnwrap(Proef.spel("eindevier"))
        let u = try XCTUnwrap(Uitslag.van(spel))
        XCTAssertEqual(u.eersteNegen.count, 4)
        XCTAssertEqual(u.eersteNegen[0], spel.eersteNegen(0), accuracy: 0.001)
        XCTAssertEqual(u.honderdPlus, (0..<4).map { spel.aantalTussen($0, 100...139) })
        XCTAssertEqual(u.honderdVeertigPlus, (0..<4).map { spel.aantalTussen($0, 140...179) })
        XCTAssertEqual(u.honderdPlus[0], 2)
        XCTAssertEqual(u.honderdVeertigPlus[1], 1)
        XCTAssertEqual(u.besteLeg, [9, 0, 0, 0])
        XCTAssertEqual(u.uitgooiKansen[0], spel.uitgooiKansen(0).kansen)
        XCTAssertEqual(u.uitgooiBenut[0], 1)
    }

    func testOudeUitslagToontStreepje() {
        let u = Uitslag(datum: .now, namen: ["Jan", "Piet"], winnaar: 0, sets: [1, 0], legs: [1, 0],
                        gemiddeldes: [50, 40], hoogste: [100, 60], honderdTachtigs: [0, 0],
                        hoogsteUitgooi: [81, 0], setsNodig: 1, legsPerSet: 1)
        let rijen = CijferRij.rijen(uitslag: u)
        XCTAssertEqual(rijen.map(\.label), ["Gemiddelde", "Eerste 9", "Legs gewonnen", "100+", "140+", "180's",
                                            "Hoogste beurt", "Hoogste uitgooi", "Beste leg", "Uitgooi"])
        XCTAssertEqual(rijen.first { $0.label == "Eerste 9" }?.waarden, ["–", "–"])
        XCTAssertEqual(rijen.first { $0.label == "Uitgooi" }?.waarden, ["–", "–"])
        XCTAssertEqual(rijen.first { $0.label == "Gemiddelde" }?.waarden.count, 2)
    }

    func testUitgooiTekst() {
        XCTAssertEqual(Opmaak.uitgooi(kansen: 8, benut: 3), "3 van 8 (38%)")
        XCTAssertEqual(Opmaak.uitgooi(kansen: 8, benut: 1), "1 van 8 (13%)")
        XCTAssertEqual(Opmaak.uitgooi(kansen: 0, benut: 0), "–")
        XCTAssertEqual(Opmaak.besteLeg(9), "9 pijlen")
        XCTAssertEqual(Opmaak.besteLeg(0), "–")
    }

    func testGetallenEnDatumsAltijdNederlands() throws {
        XCTAssertEqual(Opmaak.gemiddelde(100.2), "100,2")
        XCTAssertEqual(Opmaak.gemiddelde(0), "0,0")
        XCTAssertEqual(Opmaak.marks(6.25), Opmaak.decimaal(6.25))
        var delen = DateComponents()
        delen.year = 2026; delen.month = 11; delen.day = 30; delen.hour = 0; delen.minute = 53
        let datum = try XCTUnwrap(Calendar.current.date(from: delen))
        let tekst = Opmaak.datumTijd(datum)
        XCTAssertTrue(tekst.contains("00:53"), tekst)
        XCTAssertTrue(tekst.contains("nov"), tekst)
        XCTAssertFalse(tekst.uppercased().contains("AM"), tekst)
        XCTAssertFalse(tekst.uppercased().contains("PM"), tekst)
    }

    func testLijstVerbergtAlleenPotjesVanBekendeToernooien() throws {
        func potje(_ dag: Double, toernooi: UUID?) -> Uitslag {
            let u = Uitslag(datum: Date(timeIntervalSince1970: dag), namen: ["Jan", "Piet"], winnaar: 0,
                            sets: [1, 0], legs: [1, 0], gemiddeldes: [50, 40], hoogste: [100, 60],
                            honderdTachtigs: [0, 0], hoogsteUitgooi: [81, 0], setsNodig: 1, legsPerSet: 1)
            u.toernooiID = toernooi
            return u
        }
        let bewaard = UUID(), lopend = UUID(), gestopt = UUID()
        let klaar = try XCTUnwrap(Proef.toernooi("toernooiklaar"))
        let uitslag = try XCTUnwrap(ToernooiUitslag.van(klaar, datum: Date(timeIntervalSince1970: 500)))
        uitslag.id = bewaard
        let rijen = [potje(100, toernooi: nil), potje(200, toernooi: bewaard),
                     potje(300, toernooi: lopend), potje(400, toernooi: gestopt)]
        let lijst = UitslagItem.lijst(rijen, [uitslag], lopend: lopend)
        // Gewoon potje, toernooiregel en het potje van het gestopte toernooi; de rest hoort bij een toernooi.
        XCTAssertEqual(lijst.map { $0.datum.timeIntervalSince1970 }, [500, 400, 100])
        // Zonder lopend toernooi staat ook het potje van dat toernooi gewoon in de lijst.
        XCTAssertEqual(UitslagItem.lijst(rijen, [uitslag]).count, 4)
    }
}
