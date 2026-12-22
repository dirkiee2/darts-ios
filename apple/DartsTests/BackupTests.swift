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

    func testCodecWeigertGekkeDatum() {
        let b = backup(uitslagen: [uitslag(1_700_000_000_000)])
        var tekst = String(decoding: try! BackupCodec.codeer(b), as: UTF8.self)
        tekst = tekst.replacingOccurrences(of: "\"datum\":1700000000", with: "\"datum\":1e300")
        XCTAssertTrue(tekst.contains("1e300"))
        XCTAssertThrowsError(try BackupCodec.decodeer(Data(tekst.utf8))) { XCTAssertEqual($0 as? BackupFout, .onleesbaar) }
        var gek = uitslag(1000)
        gek.datum = Date(timeIntervalSince1970: -1e300)
        XCTAssertNotNil(gek.sleutel)
        XCTAssertThrowsError(try BackupCodec.decodeer(try! BackupCodec.codeer(backup(uitslagen: [gek])))) {
            XCTAssertEqual($0 as? BackupFout, .onleesbaar)
        }
    }

    func testToernooiVerwijderingBlokkeertEnVerwijdertPotjes() {
        let potje = uitslag(5000, toernooi: toernooiID, wedstrijd: 1)
        let weg = Verwijdering(sleutel: toernooi(5000).sleutel, datum: Date(timeIntervalSince1970: 6))
        let s = Samenvoegen.sync(hier: backup(uitslagen: [potje], toernooien: [toernooi(5000)]),
                                 daar: backup(verwijderd: [weg]))
        XCTAssertEqual(s.weg, [potje.sleutel, toernooi(5000).sleutel])
        let b = Samenvoegen.sync(hier: backup(verwijderd: [weg]),
                                 daar: backup(uitslagen: [potje], toernooien: [toernooi(5000)]))
        XCTAssertTrue(b.nieuweUitslagen.isEmpty)
        XCTAssertTrue(b.nieuweToernooien.isEmpty)
        let z = Samenvoegen.terugzetten(hier: backup(verwijderd: [weg]), bestand: backup(uitslagen: [potje]))
        XCTAssertEqual(z.nieuweUitslagen, [potje])
    }

    func testGelijkeMillisecondenGeenVervanging() {
        var a = uitslag(0, toernooi: toernooiID, wedstrijd: 1)
        a.datum = Date(timeIntervalSinceReferenceDate: 700_000_000.123456789)
        let b = backup(uitslagen: [a])
        let terug = try! BackupCodec.decodeer(try! BackupCodec.codeer(b))
        let s = Samenvoegen.sync(hier: b, daar: terug)
        XCTAssertTrue(s.vervangUitslagen.isEmpty)
        XCTAssertEqual(s.alAanwezig, 1)
    }

    func testNieuweVerwijderingenReizenDoor() {
        let nieuw = Verwijdering(sleutel: "p|x01|1|Jan", datum: Date(timeIntervalSince1970: 50))
        let oud = Verwijdering(sleutel: "p|x01|1|Jan", datum: Date(timeIntervalSince1970: 10))
        let s = Samenvoegen.sync(hier: backup(verwijderd: [oud]), daar: backup(verwijderd: [nieuw]))
        XCTAssertEqual(s.nieuweVerwijderingen, [nieuw])
        let gelijk = Samenvoegen.sync(hier: backup(verwijderd: [nieuw]), daar: backup(verwijderd: [oud]))
        XCTAssertTrue(gelijk.nieuweVerwijderingen.isEmpty)
        let z = Samenvoegen.terugzetten(hier: backup(), bestand: backup(verwijderd: [nieuw]))
        XCTAssertTrue(z.nieuweVerwijderingen.isEmpty)
    }

    func testTerugzettenVergeetSleutels() {
        let a = uitslag(1000), t = toernooi(2000), o = oefening(3000)
        let s = Samenvoegen.terugzetten(hier: backup(), bestand: backup(uitslagen: [a], toernooien: [t], oefeningen: [o]))
        XCTAssertEqual(s.vergeten, [a.sleutel, t.sleutel, o.sleutel])
        let sync = Samenvoegen.sync(hier: backup(), daar: backup(uitslagen: [a]))
        XCTAssertTrue(sync.vergeten.isEmpty)
    }

    func testVervangEnWegOverlappenNooit() {
        let oud = uitslag(1000, toernooi: toernooiID, wedstrijd: 1)
        let nieuw = uitslag(9000, toernooi: toernooiID, wedstrijd: 1)
        let weg = Verwijdering(sleutel: oud.sleutel, datum: Date(timeIntervalSince1970: 5))
        let s = Samenvoegen.sync(hier: backup(uitslagen: [oud]), daar: backup(uitslagen: [nieuw], verwijderd: [weg]))
        XCTAssertEqual(s.vervangUitslagen, [nieuw])
        XCTAssertTrue(s.weg.isEmpty)
    }

    func testSyncToernooienEnOefeningen() {
        let hier = backup(toernooien: [toernooi(1000)], oefeningen: [oefening(1000)])
        let daar = backup(toernooien: [toernooi(1000)], oefeningen: [oefening(1000), oefening(2000)])
        let s = Samenvoegen.sync(hier: hier, daar: daar)
        XCTAssertTrue(s.nieuweToernooien.isEmpty)
        XCTAssertEqual(s.nieuweOefeningen, [oefening(2000)])
        XCTAssertEqual(s.alAanwezig, 2)
        let nieuw = Samenvoegen.sync(hier: backup(), daar: daar)
        XCTAssertEqual(nieuw.nieuweToernooien.count, 1)
        XCTAssertEqual(nieuw.nieuweOefeningen.count, 2)
    }

    func testDubbeleSleutelsInBestandTellenEenmaal() {
        let a = uitslag(1000)
        let s = Samenvoegen.sync(hier: backup(), daar: backup(uitslagen: [a, a], oefeningen: [oefening(5), oefening(5)]))
        XCTAssertEqual(s.nieuweUitslagen.count, 1)
        XCTAssertEqual(s.nieuweOefeningen.count, 1)
        let nieuwer = uitslag(9000, toernooi: toernooiID, wedstrijd: 1)
        let oud = uitslag(1000, toernooi: toernooiID, wedstrijd: 1)
        let t = Samenvoegen.sync(hier: backup(), daar: backup(uitslagen: [oud, nieuwer]))
        XCTAssertEqual(t.nieuweUitslagen, [nieuwer])
    }

    func testVerwijderingMetGelijkeDatumBlokkeert() {
        let a = uitslag(5000)
        let weg = Verwijdering(sleutel: a.sleutel, datum: a.datum)
        let s = Samenvoegen.sync(hier: backup(verwijderd: [weg]), daar: backup(uitslagen: [a]))
        XCTAssertTrue(s.nieuweUitslagen.isEmpty)
    }

    func testTerugzettenOverleeftSync() {
        let x = uitslag(1_700_000_000_000)
        let weg = Verwijdering(sleutel: x.sleutel, datum: Date(timeIntervalSince1970: 1_700_000_100))
        let nu = Date(timeIntervalSince1970: 1_700_000_200)
        var a = backup(verwijderd: [weg])
        var b = backup(uitslagen: [x])
        // A verwijderde X; B neemt de verwijdering over.
        let naB = Samenvoegen.sync(hier: b, daar: a)
        XCTAssertEqual(naB.weg, [x.sleutel])
        b.uitslagen = []
        b.verwijderd += naB.nieuweVerwijderingen
        // A zet X terug en onthoudt de markering.
        let terug = Samenvoegen.terugzetten(hier: a, bestand: backup(uitslagen: [x]), nu: nu)
        a.uitslagen += terug.nieuweUitslagen
        a.verwijderd.removeAll { terug.vergeten.contains($0.sleutel) }
        a.teruggezet += terug.nieuweTeruggezet
        XCTAssertEqual(a.teruggezet, [Verwijdering(sleutel: x.sleutel, datum: nu)])
        for _ in 0..<2 {
            let opA = Samenvoegen.sync(hier: a, daar: b)
            XCTAssertTrue(opA.weg.isEmpty)
            XCTAssertTrue(opA.nieuweVerwijderingen.isEmpty)
            a.uitslagen += opA.nieuweUitslagen
            a.teruggezet += opA.nieuweTeruggezet
            let opB = Samenvoegen.sync(hier: b, daar: a)
            b.uitslagen += opB.nieuweUitslagen
            b.uitslagen.removeAll { opB.weg.contains($0.sleutel) }
            b.teruggezet += opB.nieuweTeruggezet
        }
        XCTAssertEqual(a.uitslagen, [x])
        XCTAssertEqual(b.uitslagen, [x])
        let rustig = Samenvoegen.sync(hier: b, daar: a)
        XCTAssertEqual(rustig, Samenvoeging(alAanwezig: 1))
        let andersom = Samenvoegen.sync(hier: a, daar: b)
        XCTAssertEqual(andersom, Samenvoeging(alAanwezig: 1))
    }

    func testOpnieuwVerwijderenNaTerugzettenWint() {
        let x = uitslag(1_700_000_000_000)
        let t1 = Date(timeIntervalSince1970: 1_700_000_200)
        let t2 = Date(timeIntervalSince1970: 1_700_000_300)
        var a = backup(uitslagen: [x])
        a.teruggezet = [Verwijdering(sleutel: x.sleutel, datum: t1)]
        var b = backup()
        b.verwijderd = [Verwijdering(sleutel: x.sleutel, datum: t2)]
        let s = Samenvoegen.sync(hier: a, daar: b)
        XCTAssertEqual(s.weg, [x.sleutel])
        XCTAssertEqual(s.nieuweVerwijderingen, [Verwijdering(sleutel: x.sleutel, datum: t2)])
        // De verwijdering staat daarna in de eigen back-up en reist verder.
        let na = pas(s, toe: a)
        XCTAssertTrue(na.uitslagen.isEmpty)
        var volgende = na
        volgende.verwijderd += s.nieuweVerwijderingen
        XCTAssertTrue(volgende.verwijderd.contains(Verwijdering(sleutel: x.sleutel, datum: t2)))
    }

    func testOudBestandZonderTeruggezetLeest() {
        let b = backup(uitslagen: [uitslag(1_700_000_000_000)])
        var tekst = String(decoding: try! BackupCodec.codeer(b), as: UTF8.self)
        tekst = tekst.replacingOccurrences(of: ",\"teruggezet\":[]", with: "")
        XCTAssertFalse(tekst.contains("teruggezet"))
        XCTAssertEqual(try! BackupCodec.decodeer(Data(tekst.utf8)), b)
    }

    private func toernooi(namen: [String], volgorde: [Int]) -> ToernooiGegevens {
        ToernooiGegevens(id: toernooiID, datum: Date(timeIntervalSince1970: 1_700_000_000), namen: namen,
                         volgorde: volgorde, startScore: 501, pouleBestOf: 3, naPoule: "niets",
                         knockoutBestOf: 5, aantalWedstrijden: 3)
    }

    private func leest(_ b: Backup) -> Bool {
        (try? BackupCodec.decodeer(try! BackupCodec.codeer(b))) != nil
    }

    func testBeschadigdeNamenOfWinnaarWordtAfgekeurd() {
        let goed = uitslag(1_700_000_000_000)
        XCTAssertTrue(leest(backup(uitslagen: [goed])))
        var leeg = goed
        leeg.namen = []
        XCTAssertFalse(leest(backup(uitslagen: [leeg])))
        for winnaar in [-1, 2] {
            var fout = goed
            fout.winnaar = winnaar
            XCTAssertFalse(leest(backup(uitslagen: [fout])), "winnaar \(winnaar)")
        }
    }

    func testAlleenSpelenEnOudeLegeVeldenBlijvenGeldig() {
        var alleen = uitslag(1_700_000_000_000, namen: ["Jan"])
        alleen.eersteNegen = []
        alleen.besteLeg = []
        XCTAssertTrue(leest(backup(uitslagen: [alleen])))
    }

    func testBeschadigdToernooiWordtAfgekeurd() {
        var b = backup()
        b.toernooien = [toernooi(namen: ["Jan", "Piet"], volgorde: [1, 0])]
        XCTAssertTrue(leest(b))
        b.toernooien = [toernooi(namen: ["Jan", "Piet"], volgorde: [0, 2])]
        XCTAssertFalse(leest(b))
        b.toernooien = [toernooi(namen: [], volgorde: [])]
        XCTAssertFalse(leest(b))
    }

    func testKapotteRijValtWegEnIsGeenVerwijdering() {
        let goed = uitslag(1_700_000_000_000)
        var kapot = uitslag(1_700_000_100_000)
        kapot.winnaar = 5
        let data = try! BackupCodec.codeer(backup(uitslagen: [goed, kapot]))
        XCTAssertThrowsError(try BackupCodec.decodeer(data))
        let daar = try! BackupCodec.decodeer(data, streng: false)
        XCTAssertEqual(daar.uitslagen, [goed])
        // Hier staat de rij nog goed; dat hij daar wegvalt haalt hem hier niet weg.
        var was = kapot
        was.winnaar = 0
        let s = Samenvoegen.sync(hier: backup(uitslagen: [goed, was]), daar: daar)
        XCTAssertTrue(s.weg.isEmpty)
        XCTAssertTrue(s.nieuweVerwijderingen.isEmpty)
    }
}
