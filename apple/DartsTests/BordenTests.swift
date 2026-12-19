import XCTest
@testable import Darts

final class BordenTests: XCTestCase {
    private let tA = UUID()
    private let tB = UUID()

    private func toernooi(_ n: Int = 4, na: NaPoule = .finale) -> Toernooi {
        let namen = ["Jan", "Piet", "Klaas", "Mark", "Kees", "Wim"]
        return Toernooi(spelers: Array(namen.prefix(n)), startScore: 501, pouleBestOf: 1,
                        naPoule: na, knockoutBestOf: 1)
    }

    private func toestand(_ n: Int = 4, na: NaPoule = .finale) -> BordToestand {
        BordToestand(toernooi: toernooi(n, na: na))
    }

    /// Een uitgespeeld potje voor wedstrijd `id`; de a-kant wint (of de b-kant).
    private func spel(_ t: Toernooi, _ id: Int, aWint: Bool = true) -> Spel {
        let w = t.wedstrijden[id]
        var spel = Spel(t.instellingen(id, beginner: w.a!))
        let wie = aWint ? 0 : 1
        while spel.stand.winnaar == nil {
            let s = spel.stand
            try! spel.gooi(s.aanBeurt == wie ? min(180, s.rest[wie]) : 0)
        }
        return spel
    }

    private func spelsVoor(_ b: BordToestand, _ id: Int) -> Spel { spel(b.toernooi, id) }

    /// Speelt alle potjes van een fase uit via de gewone weg.
    private func speelFase(_ b: inout BordToestand, _ fase: Fase) {
        for w in b.toernooi.wedstrijden where w.fase == fase && !w.gespeeld {
            _ = b.start(w.id, door: tA)
            _ = b.uitslag(w.id, spel: spelsVoor(b, w.id), van: tA)
        }
    }

    private func spelers(_ w: Wedstrijd) -> Set<Int> { [w.a!, w.b!] }

    // MARK: Vrije potjes

    func testVrijGeenSpelerOpTweeBorden() {
        var b = toestand()
        _ = b.start(0, door: tA)
        let bezet = spelers(b.toernooi.wedstrijden[0])
        let vrij = b.vrijePotjes(borden: 2)
        XCTAssertFalse(vrij.isEmpty)
        for w in vrij { XCTAssertTrue(spelers(w).isDisjoint(with: bezet)) }
        XCTAssertFalse(vrij.contains { $0.id == 0 })
    }

    func testVrijHooguitAantalBorden() {
        let b = toestand()
        XCTAssertEqual(b.vrijePotjes(borden: 1).count, 1)
        XCTAssertEqual(b.vrijePotjes(borden: 0).count, 1)
        XCTAssertEqual(b.vrijePotjes(borden: 2).count, 2)
    }

    func testKanStarten() {
        var b = toestand()
        XCTAssertTrue(b.kanStarten(0))
        XCTAssertFalse(b.kanStarten(99))
        let finale = b.toernooi.wedstrijden.last!.id
        XCTAssertFalse(b.kanStarten(finale))

        _ = b.start(0, door: tA)
        XCTAssertFalse(b.kanStarten(0))
        let bezet = spelers(b.toernooi.wedstrijden[0])
        let overlap = b.toernooi.wedstrijden.first {
            $0.fase == .poule && $0.id != 0 && !spelers($0).isDisjoint(with: bezet)
        }!
        let vrij = b.toernooi.wedstrijden.first {
            $0.fase == .poule && spelers($0).isDisjoint(with: bezet)
        }!
        XCTAssertFalse(b.kanStarten(overlap.id))
        XCTAssertTrue(b.kanStarten(vrij.id))

        _ = b.uitslag(0, spel: spelsVoor(b, 0), van: tA)
        XCTAssertFalse(b.kanStarten(0))
        XCTAssertTrue(b.kanStarten(overlap.id))
    }

    func testUitgerustEerst() {
        var b = toestand()
        // Het eerste potje van het programma heeft spelers die net klaar zijn.
        b.laatstKlaar = Array(spelers(b.toernooi.wedstrijden[0]))
        let moe = Set(b.laatstKlaar)
        let vrij = b.vrijePotjes(borden: 10)
        let frisse = vrij.filter { spelers($0).isDisjoint(with: moe) }
        XCTAssertFalse(frisse.isEmpty)
        XCTAssertNotEqual(vrij.first?.id, 0)
        XCTAssertEqual(vrij.prefix(frisse.count).map(\.id), frisse.map(\.id))
        XCTAssertEqual(vrij.count, 6)
    }

    // MARK: Starten

    func testStartTegelijk() {
        var b = toestand()
        XCTAssertEqual(b.start(0, door: tA), .ok)
        XCTAssertEqual(b.start(0, door: tB), .alBezig)
        let bezet = spelers(b.toernooi.wedstrijden[0])
        let overlap = b.toernooi.wedstrijden.first {
            $0.id != 0 && !spelers($0).isDisjoint(with: bezet)
        }!
        XCTAssertEqual(b.start(overlap.id, door: tB), .nietVrij)
        XCTAssertEqual(b.bezig.count, 1)
    }

    // MARK: Uitslag

    func testUitslagEenKeer() {
        var b = toestand()
        _ = b.start(0, door: tA)
        let nummer = b.volgnummer
        let s = spelsVoor(b, 0)
        XCTAssertEqual(b.uitslag(0, spel: s, van: tA), .verwerkt)
        XCTAssertEqual(b.volgnummer, nummer + 1)
        XCTAssertTrue(b.toernooi.wedstrijden[0].gespeeld)
        XCTAssertTrue(b.bezig.isEmpty)
        XCTAssertEqual(Set(b.laatstKlaar), spelers(b.toernooi.wedstrijden[0]))
        XCTAssertEqual(b.uitslag(0, spel: s, van: tA), .alOntvangen)
        XCTAssertEqual(b.volgnummer, nummer + 1)
    }

    func testUitslagNaVrijgevenGeweigerd() {
        var b = toestand()
        _ = b.start(0, door: tA)
        b.vrijgeven(0)
        XCTAssertEqual(b.start(0, door: tB), .ok)
        let s = spelsVoor(b, 0)
        XCTAssertEqual(b.uitslag(0, spel: s, van: tA), .geweigerd)
        XCTAssertFalse(b.toernooi.wedstrijden[0].gespeeld)
        XCTAssertEqual(b.uitslag(0, spel: s, van: tB), .verwerkt)
    }

    func testUitslagZonderBezigNaHerstart() {
        var b = toestand()
        let fout = Spel(Instellingen(spelers: ["Jan", "Henk"], legsPerSet: 1, startScore: 501))
        var verkeerd = fout
        while verkeerd.stand.winnaar == nil {
            let s = verkeerd.stand
            try! verkeerd.gooi(s.aanBeurt == 0 ? min(180, s.rest[0]) : 0)
        }
        XCTAssertEqual(b.uitslag(0, spel: verkeerd, van: tA), .geweigerd)
        XCTAssertEqual(b.uitslag(0, spel: spelsVoor(b, 0), van: tA), .verwerkt)
        XCTAssertTrue(b.toernooi.wedstrijden[0].gespeeld)
    }

    func testUitslagZonderWinnaarGeweigerd() {
        var b = toestand()
        _ = b.start(0, door: tA)
        let open = Spel(b.toernooi.instellingen(0, beginner: b.toernooi.wedstrijden[0].a!))
        XCTAssertEqual(b.uitslag(0, spel: open, van: tA), .geweigerd)
        XCTAssertEqual(b.bezig.count, 1)
    }

    func testUitslagAndereSpelNaGespeeldGeweigerd() {
        var b = toestand()
        _ = b.uitslag(0, spel: spel(b.toernooi, 0, aWint: true), van: tA)
        let nummer = b.volgnummer
        XCTAssertEqual(b.uitslag(0, spel: spel(b.toernooi, 0, aWint: false), van: tB), .geweigerd)
        XCTAssertEqual(b.volgnummer, nummer)
    }

    // MARK: Heropenen

    func testHeropenEnVrijgevenZetOudTerug() {
        var b = toestand()
        let oud = spelsVoor(b, 0)
        _ = b.start(0, door: tA)
        _ = b.uitslag(0, spel: oud, van: tA)
        XCTAssertTrue(b.kanHeropenen(0))
        XCTAssertEqual(b.heropen(0, door: tB), oud)
        XCTAssertFalse(b.toernooi.wedstrijden[0].gespeeld)
        XCTAssertEqual(b.bezig.first?.oudSpel, oud)
        XCTAssertEqual(b.bezig.first?.telefoon, tB)
        XCTAssertFalse(b.kanHeropenen(0))
        b.vrijgeven(0)
        XCTAssertTrue(b.bezig.isEmpty)
        XCTAssertEqual(b.toernooi.wedstrijden[0].spel, oud)
    }

    func testHeropenNietAlsSpelerBezig() {
        var b = toestand()
        _ = b.uitslag(0, spel: spelsVoor(b, 0), van: tA)
        XCTAssertTrue(b.kanHeropenen(0))
        let jan = b.toernooi.wedstrijden[0].a!
        let ander = b.toernooi.wedstrijden.first { $0.id != 0 && spelers($0).contains(jan) }!
        XCTAssertEqual(b.start(ander.id, door: tB), .ok)
        XCTAssertFalse(b.kanHeropenen(0))
        XCTAssertNil(b.heropen(0, door: tA))
    }

    func testStopPotjeZetOudTerugEnNegeertAndereTelefoon() {
        var b = toestand()
        let oud = spelsVoor(b, 0)
        _ = b.uitslag(0, spel: oud, van: tA)
        _ = b.heropen(0, door: tA)
        b.stopPotje(0, van: tB)
        XCTAssertEqual(b.bezig.count, 1)
        b.stopPotje(0, van: tA)
        XCTAssertTrue(b.bezig.isEmpty)
        XCTAssertEqual(b.toernooi.wedstrijden[0].spel, oud)
    }

    func testHeropenNietAlsKnockoutBezig() {
        var b = toestand()
        speelFase(&b, .poule)
        let finale = b.toernooi.wedstrijden.last!.id
        XCTAssertTrue(b.kanHeropenen(0))
        XCTAssertEqual(b.start(finale, door: tA), .ok)
        XCTAssertFalse(b.kanHeropenen(0))
        XCTAssertNil(b.heropen(0, door: tB))
    }

    func testHeropenHalveFinaleNietAlsFinaleBezig() {
        var b = toestand(5, na: .halveFinales)
        speelFase(&b, .poule)
        speelFase(&b, .halveFinale)
        let halve = b.toernooi.wedstrijden.first { $0.fase == .halveFinale }!.id
        let finale = b.toernooi.wedstrijden.last!.id
        XCTAssertTrue(b.kanHeropenen(halve))
        _ = b.start(finale, door: tA)
        XCTAssertFalse(b.kanHeropenen(halve))
    }

    // MARK: Tussenstand, telefoons

    func testTussenstandVerhoogtVolgnummerNiet() {
        var b = toestand()
        _ = b.start(0, door: tA)
        let nummer = b.volgnummer
        let t = Tussenstand(legs: [1, 0], rest: [200, 301], aanBeurt: 1)
        b.tussenstand(0, t)
        XCTAssertEqual(b.volgnummer, nummer)
        XCTAssertEqual(b.bezig[0].tussenstand, t)
    }

    func testTussenstandVanSpel() {
        var s = Spel(Instellingen(spelers: ["Jan", "Piet"], legsPerSet: 2))
        try! s.gooi(100)
        let t = Tussenstand.van(s)
        XCTAssertEqual(t.rest, [401, 501])
        XCTAssertEqual(t.legs, [0, 0])
        XCTAssertEqual(t.aanBeurt, 1)
    }

    func testMeedoenEnVerlaten() {
        var b = toestand()
        let id = UUID()
        b.meedoen(Telefoon(id: id, naam: "Bord 1"))
        b.meedoen(Telefoon(id: id, naam: "Keuken"))
        XCTAssertEqual(b.telefoons.count, 1)
        XCTAssertEqual(b.telefoons[0].naam, "Keuken")
        _ = b.start(0, door: id)
        b.verlaat(id)
        XCTAssertTrue(b.telefoons.isEmpty)
        XCTAssertEqual(b.bezig.count, 1)
    }

    // MARK: Berichten

    func testCodecHeenEnWeer() throws {
        let b = toestand()
        let s = spelsVoor(b, 0)
        let t = Telefoon(id: UUID(), naam: "Bord 2")
        let stand = Tussenstand(legs: [1, 0], rest: [100, 200], aanBeurt: 0)
        let berichten: [Bericht] = [
            .meedoen(t), .toestand(b), .start(wedstrijd: 1, telefoon: t.id),
            .startAntwoord(wedstrijd: 1, antwoord: .alBezig),
            .tussenstand(wedstrijd: 1, stand),
            .uitslag(wedstrijd: 0, spel: s, telefoon: t.id),
            .uitslagAntwoord(wedstrijd: 0, antwoord: .alOntvangen),
            .heropen(wedstrijd: 0, telefoon: t.id),
            .heropenAntwoord(wedstrijd: 0, spel: s), .heropenAntwoord(wedstrijd: 0, spel: nil),
            .stopPotje(wedstrijd: 2, telefoon: t.id), .verlaat(t.id), .toernooiGestopt,
        ]
        for bericht in berichten {
            let data = try BerichtCodec.codeer(bericht)
            XCTAssertEqual(try BerichtCodec.decodeer(data), bericht)
        }
    }

    func testCodecWeigert() throws {
        let goed = try BerichtCodec.codeer(.toernooiGestopt)
        let tekst = String(decoding: goed, as: UTF8.self)
        let anders = tekst.replacingOccurrences(of: "\"versie\":1", with: "\"versie\":2")
        XCTAssertNotEqual(tekst, anders)
        XCTAssertThrowsError(try BerichtCodec.decodeer(Data(anders.utf8))) {
            XCTAssertEqual($0 as? BerichtFout, .andereVersie)
        }
        XCTAssertThrowsError(try BerichtCodec.decodeer(Data("x".utf8))) {
            XCTAssertEqual($0 as? BerichtFout, .onleesbaar)
        }
        var groot = goed
        groot.append(Data(repeating: 0x20, count: BerichtCodec.maximum))
        XCTAssertThrowsError(try BerichtCodec.decodeer(groot)) {
            XCTAssertEqual($0 as? BerichtFout, .teGroot)
        }
    }

    // MARK: Framing

    func testFrameInStukjes() throws {
        let een = Data("eerste".utf8), twee = Data("tweede bericht".utf8)
        let alles = Frame.verpak(een) + Frame.verpak(twee)
        var buffer = Data()
        var uit: [Data] = []
        var i = 0
        let stappen = [1, 3, 2, 7, 1, 5]
        var k = 0
        while i < alles.count {
            let n = min(stappen[k % stappen.count], alles.count - i)
            buffer.append(alles[i..<(i + n)])
            uit += try Frame.lees(&buffer)
            i += n
            k += 1
        }
        XCTAssertEqual(uit, [een, twee])
        XCTAssertTrue(buffer.isEmpty)
        var halve = Frame.verpak(een) + Frame.verpak(twee).prefix(6)
        XCTAssertEqual(try Frame.lees(&halve), [een])
        XCTAssertEqual(halve.count, 6)
    }

    func testFrameTeGroot() {
        var lengte = UInt32(BerichtCodec.maximum + 1).bigEndian
        var buffer = withUnsafeBytes(of: &lengte) { Data($0) }
        XCTAssertThrowsError(try Frame.lees(&buffer))
    }
}
