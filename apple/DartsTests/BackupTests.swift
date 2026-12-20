import XCTest
@testable import Darts

final class BackupTests: XCTestCase {
    let toestel = UUID(uuidString: "11111111-1111-1111-1111-111111111111")!
    let toernooiID = UUID(uuidString: "22222222-2222-2222-2222-222222222222")!

    func uitslag(_ ms: Double, namen: [String] = ["Jan", "Piet"], soort: String = "x01",
                 toernooi: UUID? = nil, wedstrijd: Int? = nil) -> UitslagGegevens {
        UitslagGegevens(datum: Date(timeIntervalSince1970: ms / 1000), namen: namen, winnaar: 0,
                        sets: [1, 0], legs: [2, 1], gemiddeldes: [45.5, 40.25], hoogste: [140, 100],
                        honderdTachtigs: [0, 0], hoogsteUitgooi: [60, 0], setsNodig: 1, legsPerSet: 2,
                        startScore: 501, doubleIn: false, eersteNegen: [50, 40], honderdPlus: [2, 1],
                        honderdVeertigPlus: [1, 0], besteLeg: [15, 0], uitgooiKansen: [3, 2],
                        uitgooiBenut: [2, 0], toernooiID: toernooi, toernooiWedstrijd: wedstrijd,
                        soort: soort, marksPerRonde: [], bot: nil)
    }

    func toernooi(_ ms: Double) -> ToernooiGegevens {
        ToernooiGegevens(id: toernooiID, datum: Date(timeIntervalSince1970: ms / 1000),
                         namen: ["Jan", "Piet", "Klaas", "Kees"], volgorde: [1, 0, 2, 3], startScore: 501,
                         pouleBestOf: 3, naPoule: "finale", knockoutBestOf: 5, aantalWedstrijden: 7)
    }

    func oefening(_ ms: Double, bereik: String? = nil) -> OefenGegevens {
        OefenGegevens(datum: Date(timeIntervalSince1970: ms / 1000), naam: "Jan", soort: "bobs27",
                      score: 120, bereik: bereik)
    }

    func backup(uitslagen: [UitslagGegevens] = [], toernooien: [ToernooiGegevens] = [],
                oefeningen: [OefenGegevens] = [], verwijderd: [Verwijdering] = []) -> Backup {
        Backup(versie: Backup.huidigeVersie, gemaakt: Date(timeIntervalSince1970: 1_700_000_000.5),
               toestel: toestel, uitslagen: uitslagen, toernooien: toernooien,
               oefeningen: oefeningen, verwijderd: verwijderd)
    }

    func pas(_ s: Samenvoeging, toe b: Backup) -> Backup {
        var nieuw = b
        nieuw.uitslagen.removeAll { s.weg.contains($0.sleutel) || s.vervangUitslagen.map(\.sleutel).contains($0.sleutel) }
        nieuw.uitslagen += s.nieuweUitslagen + s.vervangUitslagen
        nieuw.toernooien.removeAll { s.weg.contains($0.sleutel) }
        nieuw.toernooien += s.nieuweToernooien
        nieuw.oefeningen.removeAll { s.weg.contains($0.sleutel) }
        nieuw.oefeningen += s.nieuweOefeningen
        return nieuw
    }

    func testCodecHeenEnWeer() {
        let b = backup(uitslagen: [uitslag(1_700_000_000_123, toernooi: toernooiID, wedstrijd: 2)],
                       toernooien: [toernooi(1_700_000_001_456)],
                       oefeningen: [oefening(1_700_000_002_789, bereik: "laag")],
                       verwijderd: [Verwijdering(sleutel: "p|x01|1|Jan", datum: Date(timeIntervalSince1970: 1_700_000_003.001))])
        let data = try! BackupCodec.codeer(b)
        let terug = try! BackupCodec.decodeer(data)
        XCTAssertEqual(terug, b)
        XCTAssertEqual(terug.uitslagen[0].datum.timeIntervalSince1970, 1_700_000_000.123)
    }

    func testCodecWeigert() {
        XCTAssertThrowsError(try BackupCodec.decodeer(Data())) { XCTAssertEqual($0 as? BackupFout, .onleesbaar) }
        XCTAssertThrowsError(try BackupCodec.decodeer(Data("x".utf8))) { XCTAssertEqual($0 as? BackupFout, .onleesbaar) }
        XCTAssertThrowsError(try BackupCodec.decodeer(Data("{\"a\":1}".utf8))) { XCTAssertEqual($0 as? BackupFout, .onleesbaar) }
        var b = backup()
        b.versie = 2
        let data = try! BackupCodec.codeer(b)
        XCTAssertThrowsError(try BackupCodec.decodeer(data)) { XCTAssertEqual($0 as? BackupFout, .andereVersie) }
    }

    func testSleutels() {
        XCTAssertEqual(uitslag(0, toernooi: toernooiID, wedstrijd: 3).sleutel,
                       "t|22222222-2222-2222-2222-222222222222|3")
        XCTAssertEqual(uitslag(1_700_000_000_123).sleutel, "p|x01|1700000000123|Jan\u{1F}Piet")
        XCTAssertEqual(toernooi(5).sleutel, "T|22222222-2222-2222-2222-222222222222")
        XCTAssertEqual(oefening(1_700_000_002_789).sleutel, "o|bobs27|1700000002789|Jan|")
        XCTAssertEqual(oefening(1000, bereik: "laag").sleutel, "o|bobs27|1000|Jan|laag")
    }

    func testSyncVoegtToeEnTeltDubbel() {
        let a = uitslag(1000), b = uitslag(2000), c = uitslag(3000)
        let hier = backup(uitslagen: [b])
        let daar = backup(uitslagen: [a, b, c])
        let s = Samenvoegen.sync(hier: hier, daar: daar)
        XCTAssertEqual(s.nieuweUitslagen.count, 2)
        XCTAssertEqual(s.alAanwezig, 1)
        let na = pas(s, toe: hier)
        let nogmaals = Samenvoegen.sync(hier: na, daar: daar)
        XCTAssertEqual(nogmaals.nieuweUitslagen.count, 0)
        XCTAssertEqual(nogmaals.alAanwezig, 3)
    }

    func testSyncVerwijderingWint() {
        let a = uitslag(1000)
        let weg = Verwijdering(sleutel: a.sleutel, datum: Date(timeIntervalSince1970: 5))
        let s1 = Samenvoegen.sync(hier: backup(verwijderd: [weg]), daar: backup(uitslagen: [a]))
        XCTAssertTrue(s1.nieuweUitslagen.isEmpty)
        let s2 = Samenvoegen.sync(hier: backup(uitslagen: [a]), daar: backup(verwijderd: [weg]))
        XCTAssertEqual(s2.weg, [a.sleutel])
    }

    func testSyncNieuwerItemWintVanOudeVerwijdering() {
        let a = uitslag(10_000)
        let oud = Verwijdering(sleutel: a.sleutel, datum: Date(timeIntervalSince1970: 5))
        let s = Samenvoegen.sync(hier: backup(verwijderd: [oud]), daar: backup(uitslagen: [a]))
        XCTAssertEqual(s.nieuweUitslagen, [a])
        let t = Samenvoegen.sync(hier: backup(uitslagen: [a]), daar: backup(verwijderd: [oud]))
        XCTAssertTrue(t.weg.isEmpty)
    }

    func testSyncToernooipotjeAangepast() {
        let oud = uitslag(1000, toernooi: toernooiID, wedstrijd: 1)
        let nieuw = uitslag(9000, toernooi: toernooiID, wedstrijd: 1)
        let s = Samenvoegen.sync(hier: backup(uitslagen: [oud]), daar: backup(uitslagen: [nieuw]))
        XCTAssertEqual(s.vervangUitslagen, [nieuw])
        XCTAssertTrue(s.nieuweUitslagen.isEmpty)
        let omgekeerd = Samenvoegen.sync(hier: backup(uitslagen: [nieuw]), daar: backup(uitslagen: [oud]))
        XCTAssertTrue(omgekeerd.vervangUitslagen.isEmpty)
        XCTAssertEqual(omgekeerd.alAanwezig, 1)
    }

    func testTerugzettenNegeertVerwijderingen() {
        let a = uitslag(1000)
        let weg = Verwijdering(sleutel: a.sleutel, datum: Date(timeIntervalSince1970: 5))
        let s = Samenvoegen.terugzetten(hier: backup(verwijderd: [weg]),
                                        bestand: backup(uitslagen: [a], verwijderd: [weg]))
        XCTAssertEqual(s.nieuweUitslagen, [a])
        XCTAssertTrue(s.weg.isEmpty)
    }
}
