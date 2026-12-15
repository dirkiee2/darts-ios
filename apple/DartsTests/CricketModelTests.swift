import XCTest
@testable import Darts

@MainActor
final class CricketModelTests: XCTestCase {
    private var opslag: UserDefaults!

    override func setUp() {
        super.setUp()
        opslag = UserDefaults(suiteName: "darts.tests.\(UUID().uuidString)")
    }

    private func nieuw(legs: Int = 1) -> CricketModel {
        let model = CricketModel(opslag: opslag, stem: nil)
        model.start(CricketInstellingen(spelers: ["Jan", "Piet"], legs: legs))
        return model
    }

    private func mis(_ model: CricketModel, _ aantal: Int = 3) {
        for _ in 0..<aantal { model.gooi(nil) }
    }

    /// Jan sluit 20 t/m 15 met treble en daarna de bull (dubbel + enkel); Piet gooit steeds mis.
    private func speelPotjeUit(_ model: CricketModel) {
        for groep in [[20, 19, 18], [17, 16, 15]] {
            for doel in groep {
                model.keer = 3
                model.gooi(doel)
            }
            mis(model)
        }
        model.keer = 2
        model.gooi(25)
        model.gooi(25)
    }

    func testKeerTerugNaarEnkel() {
        let model = nieuw()
        XCTAssertEqual(model.keer, 1)
        model.keer = 3
        model.gooi(20)
        XCTAssertEqual(model.keer, 1)
        XCTAssertEqual(model.spel?.pijlen.last, CricketPijl(speler: 0, doel: 20, keer: 3))
        model.keer = 2
        model.gooi(nil)
        XCTAssertEqual(model.keer, 1)
        XCTAssertEqual(model.spel?.pijlen.last, CricketPijl(speler: 0, doel: nil, keer: 0))
        model.keer = 2
        model.ongedaan()
        XCTAssertEqual(model.keer, 1)
        XCTAssertEqual(model.spel?.pijlen.count, 1)
    }

    func testBullMetTrebleWordtGeweigerd() {
        let model = nieuw()
        model.keer = 3
        model.gooi(25)
        XCTAssertEqual(model.fouten, 1)
        XCTAssertEqual(model.spel?.pijlen.count, 0)
        XCTAssertEqual(model.keer, 3, "de keuze blijft staan zodat je hem kunt aanpassen")
    }

    func testBewaardEnTeruggeladen() {
        let model = nieuw(legs: 3)
        model.keer = 3
        model.gooi(20)
        model.gooi(nil)
        let terug = CricketModel(opslag: opslag, stem: nil)
        XCTAssertEqual(terug.spel, model.spel)
        XCTAssertEqual(terug.spel?.stand.marks[0][20], 3)
        XCTAssertTrue(terug.bezig)
        XCTAssertNil(opslag.data(forKey: SpelModel.sleutel), "Cricket gebruikt een eigen sleutel")
        terug.stop()
        XCTAssertNil(CricketModel(opslag: opslag, stem: nil).spel)
    }

    func testKapotteOpslagGeeftGeenCrash() {
        opslag.set(Data("kapot".utf8), forKey: CricketModel.sleutel)
        let model = CricketModel(opslag: opslag, stem: nil)
        XCTAssertNil(model.spel)
        XCTAssertFalse(model.bezig)
    }

    func testPotjeUitspelenMeldtWinnaar() {
        let model = nieuw()
        speelPotjeUit(model)
        XCTAssertEqual(model.spel?.stand.winnaar, 0)
        XCTAssertEqual(model.melding, .potjeGewonnen(0))
        XCTAssertEqual(model.meldingen, 1)
        model.gooi(20)
        XCTAssertEqual(model.spel?.pijlen.count, 14, "na het einde komt er niets meer bij")
        model.ongedaan()
        XCTAssertNil(model.spel?.stand.winnaar)
        XCTAssertNil(model.melding)
    }

    func testRevancheBewaartDeNieuweBeginnerAlsLaatste() {
        let model = nieuw()
        speelPotjeUit(model)
        model.revanche()
        XCTAssertEqual(Voorkeuren(opslag: opslag).laatsteCricket?.beginner, 1)
        XCTAssertTrue(Voorkeuren(opslag: opslag).laatsteIsCricket)
    }

    func testRevancheDeAnderBegint() {
        let model = nieuw()
        speelPotjeUit(model)
        model.revanche()
        XCTAssertEqual(model.spel?.stand.aanBeurt, 1)
        XCTAssertEqual(model.spel?.pijlen.count, 0)
        XCTAssertEqual(model.spel?.instellingen.spelers, ["Jan", "Piet"])
    }

    func testUitslagCricket() throws {
        let model = nieuw()
        XCTAssertNil(Uitslag.van(try XCTUnwrap(model.spel)), "nog niet klaar")
        speelPotjeUit(model)
        let spel = try XCTUnwrap(model.spel)
        let u = try XCTUnwrap(Uitslag.van(spel))
        XCTAssertEqual(u.soort, "cricket")
        XCTAssertEqual(u.namen, ["Jan", "Piet"])
        XCTAssertEqual(u.winnaar, 0)
        XCTAssertEqual(u.standTekst, "1–0")
        XCTAssertEqual(u.marksPerRonde.count, 2)
        XCTAssertEqual(u.marksPerRonde[0], spel.marksPerRonde(0), accuracy: 0.0001)
        XCTAssertGreaterThan(u.marksPerRonde[0], 7)
        XCTAssertEqual(u.marksPerRonde[1], 0)
        XCTAssertEqual(u.legsPerSet, 1)
    }

    func testOudeUitslagIsX01() {
        let u = Uitslag(datum: .now, namen: ["Jan", "Piet"], winnaar: 0, sets: [1, 0], legs: [1, 0],
                        gemiddeldes: [50, 40], hoogste: [100, 60], honderdTachtigs: [0, 0],
                        hoogsteUitgooi: [81, 0], setsNodig: 1, legsPerSet: 1)
        XCTAssertEqual(u.soort, "x01")
        XCTAssertEqual(u.marksPerRonde, [])
    }

    func testStatistiekCricketRegel() throws {
        let model = nieuw()
        speelPotjeUit(model)
        let cricket = try XCTUnwrap(Uitslag.van(try XCTUnwrap(model.spel)))
        let x01 = Uitslag(datum: .now, namen: ["Jan", "Piet"], winnaar: 0, sets: [1, 0], legs: [1, 0],
                          gemiddeldes: [50, 40], hoogste: [100, 60], honderdTachtigs: [2, 0],
                          hoogsteUitgooi: [81, 0], setsNodig: 1, legsPerSet: 1)
        let alles = [cricket, x01]
        let jan = Statistiek.speler("Jan", alles)
        XCTAssertEqual(jan.potjes, 1, "Cricket telt niet mee bij de X01-cijfers")
        XCTAssertEqual(jan.gemiddelde, 50, accuracy: 0.001)
        XCTAssertEqual(Statistiek.speler("Piet", [cricket]).potjes, 0)
        let c = try XCTUnwrap(Statistiek.cricket("jan", alles))
        XCTAssertEqual(c.potjes, 1)
        XCTAssertEqual(c.gewonnen, 1)
        XCTAssertEqual(c.besteMarks, cricket.marksPerRonde[0], accuracy: 0.0001)
        let piet = try XCTUnwrap(Statistiek.cricket("Piet", alles))
        XCTAssertEqual(piet.gewonnen, 0)
        XCTAssertNil(Statistiek.cricket("Klaas", alles))
        XCTAssertNil(Statistiek.cricket("Jan", [x01]))
    }

    func testMarksMetKomma() {
        XCTAssertEqual(Opmaak.marks(2.4), "2,4")
        XCTAssertEqual(Opmaak.marks(0), "0,0")
        XCTAssertEqual(Opmaak.marks(7.875), "7,9")
    }

    func testPijlTekst() {
        XCTAssertEqual(Opmaak.cricketPijl(CricketPijl(speler: 0, doel: 20, keer: 3)), "T20")
        XCTAssertEqual(Opmaak.cricketPijl(CricketPijl(speler: 0, doel: 19, keer: 1)), "19")
        XCTAssertEqual(Opmaak.cricketPijl(CricketPijl(speler: 0, doel: 16, keer: 2)), "D16")
        XCTAssertEqual(Opmaak.cricketPijl(CricketPijl(speler: 0, doel: 25, keer: 1)), "Bull")
        XCTAssertEqual(Opmaak.cricketPijl(CricketPijl(speler: 0, doel: 25, keer: 2)), "D-Bull")
        XCTAssertEqual(Opmaak.cricketPijl(CricketPijl(speler: 0, doel: nil, keer: 0)), "mis")
    }

    func testVoorkeurenCricket() {
        let v = Voorkeuren(opslag: opslag)
        XCTAssertFalse(v.laatsteIsCricket)
        XCTAssertEqual(v.cricketLegs, 1)
        XCTAssertEqual(v.cricketSpelers, 2)
        v.laatsteIsCricket = true
        v.cricketLegs = 3
        v.cricketSpelers = 4
        XCTAssertTrue(Voorkeuren(opslag: opslag).laatsteIsCricket)
        XCTAssertEqual(v.cricketLegs, 3)
        XCTAssertEqual(v.cricketSpelers, 4)
        opslag.set(1, forKey: "darts.cricketSpelers")
        XCTAssertEqual(v.cricketSpelers, 2, "Cricket kent geen 1 speler")
    }

    func testProefVoorbeelden() throws {
        let twee = try XCTUnwrap(Proef.cricket("cricket"))
        XCTAssertEqual(twee.instellingen.spelers, ["Jan", "Piet"])
        XCTAssertNil(twee.stand.winnaar)
        XCTAssertEqual(twee.stand.legs, [1, 0])
        XCTAssertEqual(twee.stand.aanBeurt, 0)
        XCTAssertEqual(twee.stand.pijlInBeurt, 1)
        XCTAssertEqual(twee.stand.punten, [51, 38])
        let vier = try XCTUnwrap(Proef.cricket("cricket-vier"))
        XCTAssertEqual(vier.instellingen.spelers.count, 4)
        XCTAssertNil(vier.stand.winnaar)
        XCTAssertEqual(try XCTUnwrap(Proef.cricket("cricket-einde")).stand.winnaar, 0)
        XCTAssertNil(Proef.cricket("twee"))
        let uitslagen = Proef.cricketUitslagen()
        XCTAssertEqual(uitslagen.count, 3)
        XCTAssertTrue(uitslagen.allSatisfy { $0.soort == "cricket" })
        XCTAssertEqual(uitslagen[0].standTekst, "2–1")
    }

    func testStemInstellingIsGedeeld() {
        let stem = Stem(aan: true)
        let x01 = SpelModel(opslag: opslag, stem: stem)
        let cricket = CricketModel(opslag: opslag, stem: stem)
        XCTAssertTrue(x01.stemAan)
        XCTAssertTrue(cricket.stemAan)
        cricket.zetStem(false)
        XCTAssertFalse(x01.stemAan, "uit in Cricket is ook uit in X01")
        XCTAssertFalse(stem.aan)
        x01.zetStem(true)
        XCTAssertTrue(cricket.stemAan)
        XCTAssertTrue(Voorkeuren(opslag: opslag).stem)
    }

    func testNieuwPotjeVervangtHetAndereSoort() throws {
        let x01 = SpelModel(opslag: opslag)
        let cricket = CricketModel(opslag: opslag)
        let killer = KillerModel(opslag: opslag)
        let toernooi = ToernooiModel(opslag: opslag)
        let context = try Opslag.inGeheugen().mainContext
        OpenPotje.startCricket(CricketInstellingen(spelers: ["Jan", "Piet"]), x01: x01, cricket: cricket, killer: killer,
                               toernooi: toernooi, context: context)
        XCTAssertTrue(cricket.bezig)
        XCTAssertFalse(x01.bezig)
        OpenPotje.startX01(Instellingen(spelers: ["Jan", "Piet"]), x01: x01, cricket: cricket, killer: killer,
                           toernooi: toernooi, context: context)
        XCTAssertTrue(x01.bezig)
        XCTAssertFalse(cricket.bezig)
        XCTAssertNil(opslag.data(forKey: CricketModel.sleutel))
        OpenPotje.startCricket(CricketInstellingen(spelers: ["Jan", "Piet"]), x01: x01, cricket: cricket, killer: killer,
                               toernooi: toernooi, context: context)
        XCTAssertFalse(x01.bezig)
        XCTAssertNil(opslag.data(forKey: SpelModel.sleutel))
        let open = OpenPotje.huidig(x01: x01.spel, cricket: cricket.spel, killer: killer.spel)
        XCTAssertEqual(open?.cricket, true)
    }

    func testStatistiekAlleenSoortX01() throws {
        let u = Uitslag(datum: .now, namen: ["Jan", "Piet"], winnaar: 0, sets: [1, 0], legs: [1, 0],
                        gemiddeldes: [50, 40], hoogste: [100, 60], honderdTachtigs: [0, 0],
                        hoogsteUitgooi: [81, 0], setsNodig: 1, legsPerSet: 1)
        u.soort = "iets-anders"
        XCTAssertEqual(Statistiek.speler("Jan", [u]).potjes, 0)
    }
}
