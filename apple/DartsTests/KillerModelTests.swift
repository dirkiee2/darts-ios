import XCTest
import SwiftData
@testable import Darts

@MainActor
final class KillerModelTests: XCTestCase {
    private var opslag: UserDefaults!

    override func setUp() {
        super.setUp()
        opslag = UserDefaults(suiteName: "darts.tests.\(UUID().uuidString)")
    }

    private func instellingen() -> KillerInstellingen {
        KillerInstellingen(spelers: ["Jan", "Piet", "Klaas"], nummers: [20, 3, 11], levens: 3, beginner: 0)
    }

    private func nieuw() -> KillerModel {
        let model = KillerModel(opslag: opslag, stem: nil)
        model.start(instellingen())
        return model
    }

    func testStartZetEenPotjeOpEnBewaartHet() {
        let model = nieuw()
        XCTAssertTrue(model.bezig)
        XCTAssertNotNil(opslag.data(forKey: KillerModel.sleutel))
    }

    func testBewarenEnTerugladen() {
        let model = nieuw()
        model.gooi(0)
        model.gooi(1)
        let terug = KillerModel(opslag: opslag, stem: nil)
        XCTAssertEqual(terug.spel, model.spel)
        XCTAssertEqual(terug.spel?.pijlen.count, 2)
        terug.stop()
        XCTAssertNil(opslag.data(forKey: KillerModel.sleutel))
        XCTAssertNil(KillerModel(opslag: opslag, stem: nil).spel)
    }

    func testKapotteGegevensGevenEenLeegModel() {
        opslag.set(Data("kapot".utf8), forKey: KillerModel.sleutel)
        let model = KillerModel(opslag: opslag, stem: nil)
        XCTAssertNil(model.spel)
        XCTAssertFalse(model.bezig)
        XCTAssertNil(opslag.data(forKey: KillerModel.sleutel))
    }

    func testOngedaanHaaltDeLaatstePijlWeg() {
        let model = nieuw()
        XCTAssertFalse(model.kanOngedaan)
        model.gooi(0)
        XCTAssertTrue(model.kanOngedaan)
        XCTAssertEqual(model.spel?.stand.killer[0], true)
        model.ongedaan()
        XCTAssertEqual(model.spel?.stand.killer[0], false)
        XCTAssertFalse(model.kanOngedaan)
        let terug = KillerModel(opslag: opslag, stem: nil)
        XCTAssertEqual(terug.spel?.pijlen.count, 0)
    }

    func testRevancheWisseltDeBeginnerEnHoudtDeNummers() {
        let model = nieuw()
        model.gooi(0)
        model.revanche()
        XCTAssertEqual(model.spel?.instellingen.beginner, 1)
        XCTAssertEqual(model.spel?.instellingen.nummers, [20, 3, 11])
        XCTAssertEqual(model.spel?.pijlen.count, 0)
        model.revanche()
        model.revanche()
        XCTAssertEqual(model.spel?.instellingen.beginner, 0)
    }

    func testGeweigerdeInvoerTeltEenFout() {
        let model = nieuw()
        model.gooi(7)
        XCTAssertEqual(model.fouten, 1)
        XCTAssertEqual(model.spel?.pijlen.count, 0)
    }

    func testMeldingBijKillerUitEnWinst() {
        let model = nieuw()
        model.gooi(0)
        XCTAssertEqual(model.melding, .killer(0))
        XCTAssertEqual(model.meldingen, 1)
        model.gooi(1)
        model.gooi(nil)
        XCTAssertEqual(model.meldingen, 1, "geen melding voor niets of een leven kwijt")

        let snel = KillerModel(opslag: opslag, stem: nil)
        snel.start(KillerInstellingen(spelers: ["Jan", "Piet", "Klaas"], nummers: [20, 3, 11], levens: 1))
        snel.gooi(0)
        snel.gooi(1)
        XCTAssertEqual(snel.melding, .uit(1))
        snel.gooi(2)
        XCTAssertEqual(snel.melding, .gewonnen(0))
        XCTAssertEqual(snel.meldingen, 3)
    }

    func testStemInstellingIsGedeeld() {
        let stem = Stem(aan: true)
        let x01 = SpelModel(opslag: opslag, tikRust: .zero, stem: stem)
        let killer = KillerModel(opslag: opslag, stem: stem)
        XCTAssertTrue(killer.stemAan)
        killer.zetStem(false)
        XCTAssertFalse(x01.stemAan)
        XCTAssertFalse(Voorkeuren(opslag: opslag).stem)
    }

    func testNieuwPotjeVervangtDeAndereSoorten() throws {
        let x01 = SpelModel(opslag: opslag, tikRust: .zero)
        let cricket = CricketModel(opslag: opslag)
        let killer = KillerModel(opslag: opslag)
        let toernooi = ToernooiModel(opslag: opslag)
        let context = try Opslag.inGeheugen().mainContext
        OpenPotje.startKiller(instellingen(), x01: x01, cricket: cricket, killer: killer,
                              toernooi: toernooi, context: context)
        XCTAssertTrue(killer.bezig)
        XCTAssertEqual(OpenPotje.huidig(x01: x01.spel, cricket: cricket.spel, killer: killer.spel)?.soort, .killer)
        OpenPotje.startX01(Instellingen(spelers: ["Jan", "Piet"]), x01: x01, cricket: cricket, killer: killer,
                           toernooi: toernooi, context: context)
        XCTAssertTrue(x01.bezig)
        XCTAssertFalse(killer.bezig)
        XCTAssertNil(opslag.data(forKey: KillerModel.sleutel))
        OpenPotje.startKiller(instellingen(), x01: x01, cricket: cricket, killer: killer,
                              toernooi: toernooi, context: context)
        XCTAssertFalse(x01.bezig)
        OpenPotje.startCricket(CricketInstellingen(spelers: ["Jan", "Piet"]), x01: x01, cricket: cricket,
                               killer: killer, toernooi: toernooi, context: context)
        XCTAssertFalse(killer.bezig)
        XCTAssertTrue(cricket.bezig)
    }

    func testVoorkeurenKillerStandaardEnBereik() {
        let v = Voorkeuren(opslag: opslag)
        XCTAssertEqual(v.killerSpelers, 4)
        XCTAssertEqual(v.killerLevens, 3)
        v.killerSpelers = 6
        v.killerLevens = 5
        XCTAssertEqual(v.killerSpelers, 6)
        XCTAssertEqual(v.killerLevens, 5)
        opslag.set(99, forKey: "darts.killerSpelers")
        opslag.set(0, forKey: "darts.killerLevens")
        XCTAssertEqual(v.killerSpelers, 4)
        XCTAssertEqual(v.killerLevens, 3)
    }

    func testProefPotjes() {
        XCTAssertNil(Proef.killer("leeg"))
        XCTAssertNil(Proef.killer("cricket"))
        let midden = Proef.killer("killer")?.stand
        XCTAssertEqual(midden?.killer, [true, false, true, false, false, false])
        XCTAssertEqual(midden?.levens[1], 1)
        XCTAssertEqual(midden?.levens[3], 0)
        XCTAssertEqual(midden?.aanBeurt, 4)
        XCTAssertEqual(midden?.pijlInBeurt, 1)
        XCTAssertNil(midden?.winnaar)
        XCTAssertEqual(Proef.killer("killer-einde")?.stand.winnaar, 2)
    }
}
