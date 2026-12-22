import XCTest
import SwiftData
@testable import Darts

/// Een mislukte save gaat nooit stil voorbij en gooit niets anders weg.
@MainActor
final class BewarenTests: XCTestCase {
    private struct Vol: Error {}

    private var opslag: UserDefaults!
    private var container: ModelContainer!
    private var echt: ((ModelContext) throws -> Void)!

    override func setUpWithError() throws {
        opslag = UserDefaults(suiteName: "darts.tests.\(UUID().uuidString)")
        container = try Opslag.inGeheugen()
        BewaarMelding.gedeeld.wacht = false
        echt = Bewaren.save
    }

    override func tearDownWithError() throws {
        Bewaren.save = echt
        BewaarMelding.gedeeld.wacht = false
    }

    private var context: ModelContext { container.mainContext }

    private func schijfVol() { Bewaren.save = { _ in throw Vol() } }

    private func rijen() throws -> [Uitslag] { try context.fetch(FetchDescriptor<Uitslag>()) }

    /// Speler 0 wint.
    private func gewonnen() -> Spel {
        var spel = Spel(Instellingen(spelers: ["Jan", "Piet"], legsPerSet: 1, sets: 1))
        while spel.stand.winnaar == nil {
            let s = spel.stand
            _ = try? spel.gooi(s.aanBeurt == 0 ? min(180, s.rest[0]) : 0)
        }
        return spel
    }

    func testOpEindschermWordtAlleenDeEigenRijTeruggedraaid() throws {
        schijfVol()
        let u = try XCTUnwrap(Uitslag.van(gewonnen()))
        XCTAssertFalse(Bewaren.voer(context, bijFout: .terugdraaien) { context.insert(u) })
        XCTAssertEqual(try rijen().count, 0)
        XCTAssertFalse(BewaarMelding.gedeeld.wacht)
    }

    func testWachtendeRijOverleeftEenLatereRollback() throws {
        schijfVol()
        let u = try XCTUnwrap(Uitslag.van(gewonnen()))
        XCTAssertFalse(Bewaren.voer(context, bijFout: .wachten) { context.insert(u) })
        XCTAssertTrue(BewaarMelding.gedeeld.wacht)
        XCTAssertEqual(try rijen().count, 1)
        // Een eindscherm en een samenvoeging die daarna mislukken laten de wachtende rij staan.
        let tweede = try XCTUnwrap(Uitslag.van(gewonnen()))
        XCTAssertFalse(Bewaren.voer(context, bijFout: .terugdraaien) { context.insert(tweede) })
        XCTAssertThrowsError(try Gegevens.pasToe(Samenvoeging(), context: context, opslag: opslag))
        XCTAssertEqual(try rijen().count, 1)
        // Weer ruimte: de volgende save neemt hem mee.
        Bewaren.save = echt
        XCTAssertTrue(Bewaren.voer(context, bijFout: .terugdraaien) {})
        XCTAssertFalse(context.hasChanges)
        XCTAssertEqual(try rijen().count, 1)
    }

    func testMislukteToernooiuitslagLaatDeOudeStaan() throws {
        let id = UUID()
        XCTAssertTrue(Uitslag.bewaarToernooipotje(gewonnen(), toernooi: id, wedstrijd: 0, in: context))
        let oud = try XCTUnwrap(rijen().first).datum
        schijfVol()
        XCTAssertFalse(Uitslag.bewaarToernooipotje(gewonnen(), toernooi: id, wedstrijd: 0, in: context,
                                                   bijFout: .terugdraaien))
        XCTAssertEqual(try rijen().map(\.datum), [oud])
    }

    func testOefeningBlijftOnbewaardEnKanOpnieuw() throws {
        var bobs = Bobs27()
        while !bobs.klaar { bobs.ronde(raak: 0) }
        let model = OefenModel(soort: .bobs27, naam: "Jan", bereik: .laag, eerder: nil, spel: .bobs27(bobs))
        schijfVol()
        XCTAssertFalse(model.bewaar(in: context))
        XCTAssertFalse(model.opgeslagen)
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<OefenUitslag>()), 0)
        Bewaren.save = echt
        XCTAssertTrue(model.bewaar(in: context))
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<OefenUitslag>()), 1)
    }

    func testWinnaarBuitenDeLijstWordtNietGelezen() throws {
        let u = try XCTUnwrap(Uitslag.van(gewonnen()))
        XCTAssertEqual(u.winnaarNaam, "Jan")
        u.winnaar = 7
        XCTAssertNil(u.winnaarNaam)
    }

    func testOnthoudVoegtHoofdlettersSamen() {
        let voorkeuren = Voorkeuren(opslag: opslag)
        voorkeuren.onthoud(["jan"])
        voorkeuren.onthoud(["Jan"])
        voorkeuren.voegNaamToe("JAN ")
        XCTAssertEqual(voorkeuren.namen, ["Jan"])
    }

    func testGeslaagdeSaveHaaltDeWachtendeMeldingWeg() throws {
        schijfVol()
        let u = try XCTUnwrap(Uitslag.van(gewonnen()))
        Bewaren.voer(context, bijFout: .wachten) { context.insert(u) }
        XCTAssertFalse(Bewaren.probeerOpnieuw(context))
        XCTAssertTrue(BewaarMelding.gedeeld.wacht)
        Bewaren.save = echt
        XCTAssertTrue(Bewaren.probeerOpnieuw(context))
        XCTAssertFalse(BewaarMelding.gedeeld.wacht)
        // Ook een gewone save daarna (hier de save vooraf en die erna) haalt de melding weg.
        BewaarMelding.gedeeld.wacht = true
        XCTAssertTrue(Bewaren.voer(context, bijFout: .terugdraaien) {})
        XCTAssertFalse(BewaarMelding.gedeeld.wacht)
    }

    func testNieuwPotjeBegintNietAlsHetVorigeNietBewaardKanWorden() throws {
        let x01 = SpelModel(opslag: opslag, tikRust: .zero, stem: nil)
        let cricket = CricketModel(opslag: opslag, stem: nil)
        let killer = KillerModel(opslag: opslag, stem: nil)
        let toernooi = ToernooiModel(opslag: opslag)
        let oud = gewonnen()
        x01.zet(oud)
        let nieuw = Instellingen(spelers: ["Kees", "Klaas"])
        schijfVol()
        XCTAssertFalse(OpenPotje.startX01(nieuw, x01: x01, cricket: cricket, killer: killer,
                                          toernooi: toernooi, context: context))
        XCTAssertEqual(x01.spel, oud)
        XCTAssertEqual(try rijen().count, 0)
        Bewaren.save = echt
        XCTAssertTrue(OpenPotje.startX01(nieuw, x01: x01, cricket: cricket, killer: killer,
                                         toernooi: toernooi, context: context))
        XCTAssertEqual(try rijen().count, 1)
    }
}
