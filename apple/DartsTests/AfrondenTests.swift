import XCTest
import SwiftData
@testable import Darts

/// Een afgerond potje dat nog openstaat mag niet verdwijnen als er een ander potje begint.
@MainActor
final class AfrondenTests: XCTestCase {
    private var opslag: UserDefaults!
    private var container: ModelContainer!
    private var x01: SpelModel!
    private var cricket: CricketModel!
    private var killer: KillerModel!
    private var toernooi: ToernooiModel!

    override func setUpWithError() throws {
        opslag = UserDefaults(suiteName: "darts.tests.\(UUID().uuidString)")
        container = try Opslag.inGeheugen()
        x01 = SpelModel(opslag: opslag, tikRust: .zero, stem: nil)
        cricket = CricketModel(opslag: opslag, stem: nil)
        killer = KillerModel(opslag: opslag, stem: nil)
        toernooi = ToernooiModel(opslag: opslag)
    }

    private var context: ModelContext { container.mainContext }

    private func rijen() throws -> [Uitslag] {
        try context.fetch(FetchDescriptor<Uitslag>())
    }

    /// Speler 0 wint alle legs van dit potje.
    private func wint(_ spel: inout Spel) {
        while spel.stand.winnaar == nil {
            let s = spel.stand
            let score = s.aanBeurt == 0 ? min(180, s.rest[0]) : 0
            _ = try? spel.gooi(score)
        }
    }

    private func nieuwToernooi() -> Toernooi {
        Toernooi(spelers: ["Jan", "Piet", "Klaas"], startScore: 501, pouleBestOf: 1, naPoule: .finale, knockoutBestOf: 3)
    }

    private func startNieuw() {
        OpenPotje.startX01(Instellingen(spelers: ["Kees", "Klaas"]), x01: x01, cricket: cricket, killer: killer,
                           toernooi: toernooi, context: context)
    }

    func testAfgerondGewoonPotjeWordtBewaardBijNieuwPotje() throws {
        var spel = Spel(Instellingen(spelers: ["Jan", "Piet"], legsPerSet: 1, sets: 1))
        wint(&spel)
        x01.zet(spel)
        startNieuw()
        let lijst = try rijen()
        XCTAssertEqual(lijst.count, 1)
        XCTAssertEqual(lijst.first?.namen, ["Jan", "Piet"])
        XCTAssertNil(lijst.first?.toernooiID)
        XCTAssertEqual(x01.spel?.instellingen.spelers, ["Kees", "Klaas"])
        // Nog een keer starten bewaart niets extra: het nieuwe potje is nog bezig.
        startNieuw()
        XCTAssertEqual(try rijen().count, 1)
    }

    /// "Stoppen en meedoen" bewaart het open potje; daarna mag het niet nog eens bewaard kunnen worden.
    func testBewaardPotjeGaatDichtEnTeltMaarEenKeer() throws {
        var spel = Spel(Instellingen(spelers: ["Jan", "Piet"], legsPerSet: 1, sets: 1))
        wint(&spel)
        x01.zet(spel)
        for _ in 0..<2 {
            XCTAssertTrue(Afronden.bewaarAfgerondPotje(x01: x01, cricket: cricket, toernooi: toernooi, context: context))
        }
        XCTAssertNil(x01.spel)
        XCTAssertEqual(try rijen().count, 1)
    }

    func testPotjeDatNogBezigIsWordtNietBewaard() throws {
        x01.start(Instellingen(spelers: ["Jan", "Piet"]))
        x01.snel(60)
        startNieuw()
        XCTAssertEqual(try rijen().count, 0)
    }

    func testAfgerondToernooipotjeKomtInHetToernooi() throws {
        toernooi.begin(nieuwToernooi())
        let t = try XCTUnwrap(toernooi.toernooi)
        let w = try XCTUnwrap(t.volgende)
        var spel = Spel(t.instellingen(w.id, beginner: try XCTUnwrap(w.a)))
        wint(&spel)
        x01.zet(spel, toernooiWedstrijd: w.id)
        startNieuw()
        let lijst = try rijen()
        XCTAssertEqual(lijst.count, 1)
        XCTAssertEqual(lijst.first?.toernooiID, t.id)
        XCTAssertEqual(lijst.first?.toernooiWedstrijd, w.id)
        XCTAssertEqual(toernooi.toernooi?.wedstrijden[w.id].gespeeld, true)
        XCTAssertNil(x01.toernooiWedstrijd)
    }

    func testAfgerondCricketWordtBewaardBijNieuwX01() throws {
        var c = CricketSpel(CricketInstellingen(spelers: ["Jan", "Piet"]))
        for groep in [[20, 19, 18], [17, 16, 15]] {
            for doel in groep { try c.gooi(doel: doel, keer: 3) }
            for _ in 0..<3 { try c.gooi(doel: nil, keer: 0) }
        }
        try c.gooi(doel: 25, keer: 2)
        try c.gooi(doel: 25, keer: 1)
        XCTAssertNotNil(c.stand.winnaar)
        cricket.zet(c)
        startNieuw()
        let lijst = try rijen()
        XCTAssertEqual(lijst.count, 1)
        XCTAssertEqual(lijst.first?.soort, "cricket")
        XCTAssertNil(cricket.spel)
    }

    func testToernooipotjeNogEenKeerBewarenGeeftGeenDubbeleRij() throws {
        toernooi.begin(nieuwToernooi())
        let t = try XCTUnwrap(toernooi.toernooi)
        let w = try XCTUnwrap(t.volgende)
        var spel = Spel(t.instellingen(w.id, beginner: try XCTUnwrap(w.a)))
        wint(&spel)
        Uitslag.bewaarToernooipotje(spel, toernooi: t.id, wedstrijd: w.id, in: context)
        toernooi.verwerk(w.id, spel)
        // "Uitslag aanpassen": het potje gaat open, maar de bewaarde uitslag blijft staan.
        let heropend = try XCTUnwrap(toernooi.heropen(w.id))
        XCTAssertEqual(try rijen().count, 1)
        // Weer uitgespeeld: de oude rij wordt vervangen, er komt er geen bij.
        Uitslag.bewaarToernooipotje(heropend, toernooi: t.id, wedstrijd: w.id, in: context)
        XCTAssertEqual(try rijen().count, 1)
    }

    func testHeropendMaarNietAangepastToernooipotjeKomtTerug() throws {
        toernooi.begin(nieuwToernooi())
        let t = try XCTUnwrap(toernooi.toernooi)
        let w = try XCTUnwrap(t.volgende)
        var spel = Spel(t.instellingen(w.id, beginner: try XCTUnwrap(w.a)))
        wint(&spel)
        Uitslag.bewaarToernooipotje(spel, toernooi: t.id, wedstrijd: w.id, in: context)
        toernooi.verwerk(w.id, spel)
        let heropend = try XCTUnwrap(toernooi.heropen(w.id))
        x01.zet(heropend, toernooiWedstrijd: w.id)
        XCTAssertEqual(toernooi.toernooi?.wedstrijden[w.id].gespeeld, false)
        // De gebruiker begint iets anders zonder het potje opnieuw te spelen: de uitslag blijft behouden.
        startNieuw()
        XCTAssertEqual(try rijen().count, 1)
        XCTAssertEqual(toernooi.toernooi?.wedstrijden[w.id].gespeeld, true)
    }
}
