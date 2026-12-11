import XCTest
@testable import Darts

@MainActor
final class SpelModelTests: XCTestCase {
    private var opslag: UserDefaults!

    override func setUp() {
        super.setUp()
        opslag = UserDefaults(suiteName: "darts.tests.\(UUID().uuidString)")
    }

    private func tik(_ model: SpelModel, _ tekst: String) {
        for c in tekst { model.tik(Int(String(c))!) }
    }

    func testOpslaanEnTerugladen() {
        let model = SpelModel(opslag: opslag)
        model.start(Instellingen(spelers: ["A", "B"]))
        tik(model, "85"); model.bevestig()
        let terug = SpelModel(opslag: opslag)
        XCTAssertEqual(terug.spel, model.spel)
        XCTAssertEqual(terug.spel?.stand.rest, [416, 501])
        terug.stop()
        XCTAssertNil(SpelModel(opslag: opslag).spel)
    }

    func testInvoerMaxDrieCijfers() {
        let model = SpelModel(opslag: opslag)
        model.start(Instellingen(spelers: ["A"]))
        tik(model, "1234")
        XCTAssertEqual(model.invoer, "123")
        model.wis()
        XCTAssertEqual(model.invoer, "12")
        model.wis(); model.wis(); model.wis()
        XCTAssertEqual(model.invoer, "")
        tik(model, "007")
        XCTAssertEqual(model.invoer, "7")
    }

    func testOngeldigeInvoerWisNiet() {
        let model = SpelModel(opslag: opslag)
        model.start(Instellingen(spelers: ["A"]))
        tik(model, "179"); model.bevestig()
        XCTAssertEqual(model.invoer, "179", "foute invoer blijft staan zodat je hem kunt verbeteren")
        XCTAssertEqual(model.fouten, 1)
        XCTAssertEqual(model.laatsteFout, .onmogelijk)
        XCTAssertEqual(model.spel?.beurten.count, 0)
    }

    func testLeegIsNul() {
        let model = SpelModel(opslag: opslag)
        model.start(Instellingen(spelers: ["A", "B"]))
        model.bevestig()
        XCTAssertEqual(model.spel?.beurten.last?.score, 0)
        XCTAssertEqual(model.spel?.stand.aanBeurt, 1)
    }

    func testUitgooiVraagtPijlen() {
        var i = Instellingen(spelers: ["A"], legsPerSet: 1, sets: 1)
        i.startScore = 40
        let model = SpelModel(opslag: opslag)
        model.start(i)
        tik(model, "40"); model.bevestig()
        XCTAssertEqual(model.vraagPijlen?.minst, 1)
        XCTAssertEqual(model.spel?.beurten.count, 0)
        model.uitgegooid(pijlen: 2)
        XCTAssertNil(model.vraagPijlen)
        XCTAssertEqual(model.spel?.stand.winnaar, 0)
        XCTAssertEqual(model.spel?.beurten.last?.pijlen, 2)
        XCTAssertEqual(model.melding, .potjeGewonnen(0))
    }

    func testVoorkeurenOnthoudNamen() {
        let v = Voorkeuren(opslag: opslag)
        v.onthoud(["Dirk", "Sanne"])
        v.onthoud(["Piet", "Dirk"])
        XCTAssertEqual(v.namen, ["Piet", "Dirk", "Sanne"])
        XCTAssertEqual(v.legsPerSet, 3)
        v.legsPerSet = 1
        XCTAssertEqual(v.legsPerSet, 1)
    }

    func testUitslagVanGewonnenPotje() throws {
        var spel = Spel(Instellingen(spelers: ["A", "B"], legsPerSet: 1, sets: 1))
        XCTAssertNil(Uitslag.van(spel))
        for score in [180, 0, 180, 0, 141] { try spel.gooi(score) }
        let u = try XCTUnwrap(Uitslag.van(spel))
        XCTAssertEqual(u.winnaar, 0)
        XCTAssertEqual(u.standTekst, "1–0")
        XCTAssertEqual(u.honderdTachtigs, [2, 0])
    }
}
