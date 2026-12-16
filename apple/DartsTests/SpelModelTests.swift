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

    func testFinishInvoerPerSpelerEnNaOngedaan() {
        let model = SpelModel(opslag: opslag, tikRust: .zero)
        model.start(Instellingen(spelers: ["A", "B"], startScore: 301))
        model.zetScoreInvoer(.finish)
        XCTAssertFalse(model.perPijl)
        model.snel(141) // A heeft 160
        model.snel(132) // B heeft 169, geen finish
        XCTAssertTrue(model.perPijl)
        model.gooiPijl(20, keer: 1) // 140 kan niet meer met twee pijlen
        XCTAssertTrue(model.perPijl)
        model.gooiPijl(20, keer: 1)
        let terug = SpelModel(opslag: opslag, tikRust: .zero)
        XCTAssertEqual(terug.scoreInvoer, .finish)
        XCTAssertTrue(terug.perPijl)
        terug.gooiPijl(20, keer: 1)
        XCTAssertFalse(terug.perPijl)
        XCTAssertTrue(terug.corrigeertPijl)
        terug.ongedaan()
        XCTAssertTrue(terug.perPijl)
        XCTAssertEqual(terug.spel?.worpen.count, 2)
        terug.gooiPijl(20, keer: 3)
        terug.snel(60)
        XCTAssertTrue(terug.perPijl)
        XCTAssertFalse(terug.corrigeertPijl)
        terug.ongedaan()
        XCTAssertFalse(terug.perPijl)
        XCTAssertEqual(terug.spel?.stand.rest, [60, 169])
    }

    func testFinishNaUitgooiEnBijBot() {
        let model = SpelModel(opslag: opslag, tikRust: .zero)
        model.zetScoreInvoer(.finish)
        model.start(Instellingen(spelers: ["A"], startScore: 301))
        model.snel(131)
        XCTAssertTrue(model.perPijl)
        model.gooiPijl(20, keer: 3)
        model.gooiPijl(20, keer: 3)
        model.gooiPijl(25, keer: 2)
        XCTAssertFalse(model.perPijl)
        XCTAssertEqual(model.spel?.stand.legNummer, 1)
        model.ongedaan()
        XCTAssertTrue(model.perPijl)
        XCTAssertEqual(model.spel?.stand.rest, [50])
        model.start(Instellingen(spelers: ["A", "Dartbot"], beginner: 1, startScore: 40, dartbot: 5))
        XCTAssertFalse(model.perPijl)
        model.start(Instellingen(spelers: ["A"], startScore: 40, doubleIn: true))
        XCTAssertFalse(model.perPijl)
    }

    func testOudePijlVoorkeurBlijftBewaard() {
        opslag.set(true, forKey: "darts.perPijl")
        let model = SpelModel(opslag: opslag, tikRust: .zero)
        XCTAssertEqual(model.scoreInvoer, .perPijl)
        model.zetScoreInvoer(.totaal)
        XCTAssertEqual(SpelModel(opslag: opslag, tikRust: .zero).scoreInvoer, .totaal)
    }

    func testPijlenBewarenEnWisselen() {
        let model = SpelModel(opslag: opslag, tikRust: .zero)
        model.start(Instellingen(spelers: ["A", "B"]))
        XCTAssertFalse(model.perPijl)
        model.snel(60)
        model.zetPerPijl(true)
        model.keer = 3
        model.gooiPijl(20, keer: model.keer)
        XCTAssertEqual(model.keer, 1)
        let terug = SpelModel(opslag: opslag, tikRust: .zero)
        XCTAssertTrue(terug.perPijl)
        XCTAssertEqual(terug.spel?.stand.rest, [441, 441])
        terug.zetPerPijl(false)
        XCTAssertTrue(terug.perPijl)
        terug.zetPerPijl(false, wisInvoer: true)
        XCTAssertEqual(terug.spel?.stand.rest, [441, 501])
        terug.tik(6)
        terug.zetPerPijl(true)
        XCTAssertFalse(terug.perPijl)
        terug.zetPerPijl(true, wisInvoer: true)
        XCTAssertTrue(terug.invoer.isEmpty)
        terug.snel(180)
        XCTAssertEqual(terug.spel?.beurten.count, 1)
        terug.stop()
        XCTAssertTrue(SpelModel(opslag: opslag, tikRust: .zero).perPijl)
    }

    func testUitPerPijlVraagtGeenAantal() {
        let model = SpelModel(opslag: opslag, tikRust: .zero)
        model.start(Instellingen(spelers: ["A"], legsPerSet: 1, startScore: 40))
        model.zetPerPijl(true)
        model.gooiPijl(0, keer: 1)
        model.gooiPijl(20, keer: 2)
        XCTAssertNil(model.vraagPijlen)
        XCTAssertEqual(model.spel?.stand.winnaar, 0)
        XCTAssertEqual(model.spel?.besteLeg(0), 2)
        model.ongedaan()
        XCTAssertNil(model.spel?.stand.winnaar)
        XCTAssertEqual(model.spel?.worpen.count, 1)
        XCTAssertTrue(model.kanOngedaan)
        model.ongedaan()
        XCTAssertFalse(model.kanOngedaan)
    }

    func testBotWachtOpHeleBeurtEnCorrigeertPerPijl() async {
        let model = botModel(botSpel())
        model.zetPerPijl(true)
        model.gooiPijl(20, keer: 3)
        model.gooiPijl(5, keer: 1)
        XCTAssertNil(model.botTaak)
        model.gooiPijl(20, keer: 1)
        XCTAssertTrue(model.botDenkt)
        model.gooiPijl(20, keer: 3)
        XCTAssertEqual(model.spel?.worpen.count, 0)
        await model.botTaak?.value
        model.gooiPijl(1, keer: 1)
        model.ongedaan()
        XCTAssertEqual(model.spel?.beurten.count, 2)
        model.ongedaan()
        XCTAssertEqual(model.spel?.beurten.count, 0)
        XCTAssertEqual(model.spel?.beurtTotaal, 65)
        XCTAssertEqual(model.spel?.stand.aanBeurt, 0)
        XCTAssertNil(model.botTaak)
    }

    func testOpslaanEnTerugladen() {
        let model = SpelModel(opslag: opslag, tikRust: .zero)
        model.start(Instellingen(spelers: ["A", "B"]))
        tik(model, "85"); model.bevestig()
        let terug = SpelModel(opslag: opslag, tikRust: .zero)
        XCTAssertEqual(terug.spel, model.spel)
        XCTAssertEqual(terug.spel?.stand.rest, [416, 501])
        terug.stop()
        XCTAssertNil(SpelModel(opslag: opslag, tikRust: .zero).spel)
    }

    func testInvoerMaxDrieCijfers() {
        let model = SpelModel(opslag: opslag, tikRust: .zero)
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
        let model = SpelModel(opslag: opslag, tikRust: .zero)
        model.start(Instellingen(spelers: ["A"]))
        tik(model, "179"); model.bevestig()
        XCTAssertEqual(model.invoer, "179", "foute invoer blijft staan zodat je hem kunt verbeteren")
        XCTAssertEqual(model.fouten, 1)
        XCTAssertEqual(model.laatsteFout, .onmogelijk)
        XCTAssertEqual(model.spel?.beurten.count, 0)
    }

    func testLeegIsNul() {
        let model = SpelModel(opslag: opslag, tikRust: .zero)
        model.start(Instellingen(spelers: ["A", "B"]))
        model.bevestig()
        XCTAssertEqual(model.spel?.beurten.last?.score, 0)
        XCTAssertEqual(model.spel?.stand.aanBeurt, 1)
    }

    func testUitgooiVraagtPijlen() {
        var i = Instellingen(spelers: ["A"], legsPerSet: 1, sets: 1)
        i.startScore = 40
        let model = SpelModel(opslag: opslag, tikRust: .zero)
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

    /// Direct na een spelerwissel wordt een tik op OK of een snelknop genegeerd; na de rusttijd telt hij weer.
    func testTikRustNegeertDubbeleTik() async throws {
        let model = SpelModel(opslag: opslag, tikRust: .milliseconds(150))
        model.start(Instellingen(spelers: ["A", "B"], startScore: 501))
        model.snel(60)
        XCTAssertEqual(model.spel?.beurten.count, 1)
        model.snel(0)
        model.bevestig()
        XCTAssertEqual(model.spel?.beurten.count, 1, "binnen de rusttijd telt de tik niet")
        XCTAssertEqual(model.fouten, 0)
        try await Task.sleep(for: .milliseconds(300))
        model.snel(45)
        XCTAssertEqual(model.spel?.beurten.count, 2, "na de rusttijd telt de tik weer")
    }

    /// Na het laatste cijfer wissen (en na OK en ongedaan) blijft de wis-toets even in rust; daarna kan hij terug worden.
    func testWisRustBlijftEvenActief() async throws {
        let model = SpelModel(opslag: opslag, tikRust: .zero, wisRust: .milliseconds(150))
        model.start(Instellingen(spelers: ["A", "B"], startScore: 501))
        model.tik(1)
        model.tik(4)
        model.wis()
        XCTAssertFalse(model.wisBlok, "er staat nog een cijfer")
        model.wis()
        XCTAssertTrue(model.wisBlok, "het laatste cijfer is gewist")
        model.wis()
        XCTAssertEqual(model.invoer, "")
        try await Task.sleep(for: .milliseconds(500))
        XCTAssertFalse(model.wisBlok)
        model.snel(60)
        XCTAssertTrue(model.wisBlok, "na een beurt")
        model.ongedaan()
        XCTAssertTrue(model.wisBlok, "na ongedaan")
        let zonder = SpelModel(opslag: opslag, tikRust: .zero, wisRust: .zero)
        zonder.start(Instellingen(spelers: ["A", "B"], startScore: 501))
        zonder.snel(60)
        XCTAssertFalse(zonder.wisBlok)
    }

    /// De eerste pijl van een nieuwe speler (per pijl) telt niet direct na de vorige beurt; dezelfde speler wel.
    func testEerstePijlInRust() {
        let model = SpelModel(opslag: opslag, tikRust: .seconds(5))
        model.start(Instellingen(spelers: ["A", "B"], startScore: 501))
        model.zetPerPijl(true)
        for _ in 0..<3 { model.gooiPijl(20, keer: 1) }
        XCTAssertEqual(model.spel?.beurten.count, 1)
        model.gooiPijl(20, keer: 1)
        XCTAssertEqual(model.spel?.worpen.count, 0, "binnen de rusttijd telt de eerste pijl niet")
        let alleen = SpelModel(opslag: opslag, tikRust: .seconds(5))
        alleen.start(Instellingen(spelers: ["A"], startScore: 501))
        // De opslag onthoudt "per pijl" van het eerste model; snelknoppen werken alleen bij totaal.
        alleen.zetPerPijl(false)
        alleen.snel(60)
        alleen.snel(45)
        XCTAssertEqual(alleen.spel?.beurten.count, 2, "dezelfde speler: geen rusttijd")
    }

    // MARK: Dartbot

    private func botSpel(beginner: Int = 0, legs: Int = 3) -> Spel {
        Spel(Instellingen(spelers: ["Jan", "Dartbot"], legsPerSet: legs, beginner: beginner, dartbot: 5))
    }

    /// Een model waarin de bot meteen (zonder wachttijd) gooit.
    private func botModel(_ spel: Spel? = nil, wachtijd: Duration = .zero) -> SpelModel {
        let model = SpelModel(opslag: opslag, tikRust: .zero, wachtijd: wachtijd)
        model.hervatBot() // het spelscherm is in beeld
        if let spel { model.zet(spel) }
        return model
    }

    func testBotGooitNaMens() async {
        let model = botModel(botSpel())
        model.snel(60)
        XCTAssertTrue(model.botDenkt)
        XCTAssertEqual(model.spel?.beurten.count, 1)
        await model.botTaak?.value
        XCTAssertFalse(model.botDenkt)
        XCTAssertEqual(model.spel?.beurten.count, 2)
        XCTAssertEqual(model.spel?.beurten.last?.speler, 1)
        XCTAssertEqual(model.spel?.stand.aanBeurt, 0)
        XCTAssertNotNil(model.botPijlen)
        XCTAssertEqual(model.spel?.stand.rest[1], 501 - (model.spel?.beurten.last?.score ?? 0))
    }

    func testInvoerUitTijdensBotDenkt() {
        let model = botModel(botSpel(), wachtijd: .seconds(3600))
        model.snel(60)
        XCTAssertTrue(model.botDenkt)
        model.tik(5)
        model.snel(100)
        model.bevestig()
        XCTAssertEqual(model.invoer, "")
        XCTAssertEqual(model.spel?.beurten.count, 1)
        model.stop()
    }

    func testOngedaanHaaltBeideWeg() async {
        let model = botModel(botSpel())
        model.snel(60)
        await model.botTaak?.value
        model.snel(45)
        await model.botTaak?.value
        XCTAssertEqual(model.spel?.beurten.count, 4)
        model.ongedaan()
        XCTAssertEqual(model.spel?.beurten.count, 2)
        XCTAssertEqual(model.spel?.stand.aanBeurt, 0)
        XCTAssertFalse(model.botDenkt)
        XCTAssertNil(model.botTaak)
    }

    func testOngedaanTijdensBotDenktAnnuleertDeBot() async {
        let model = botModel(botSpel(), wachtijd: .seconds(3600))
        model.snel(60)
        XCTAssertTrue(model.botDenkt)
        model.ongedaan()
        XCTAssertFalse(model.botDenkt)
        XCTAssertNil(model.botTaak)
        XCTAssertEqual(model.spel?.beurten.count, 0)
        XCTAssertEqual(model.spel?.stand.aanBeurt, 0)
        XCTAssertFalse(model.kanOngedaan)
    }

    func testBotBegint() async {
        let model = botModel(botSpel(beginner: 1))
        XCTAssertTrue(model.botDenkt)
        XCTAssertFalse(model.kanOngedaan, "jij hebt nog niet gegooid")
        await model.botTaak?.value
        XCTAssertEqual(model.spel?.beurten.count, 1)
        XCTAssertEqual(model.spel?.beurten.first?.speler, 1)
        XCTAssertEqual(model.spel?.stand.aanBeurt, 0)
        XCTAssertFalse(model.kanOngedaan, "alleen de bot heeft gegooid")
        model.ongedaan()
        XCTAssertEqual(model.spel?.beurten.count, 1)
    }

    /// Jij wint de leg, de bot begint de volgende en gooit; ongedaan maken geeft je de winnende beurt terug.
    func testOngedaanOverLegGrens() async throws {
        var spel = botSpel(legs: 2)
        for score in [180, 0, 180, 0, 141] { try spel.gooi(score) }
        XCTAssertEqual(spel.stand.aanBeurt, 1)
        let model = botModel(spel)
        XCTAssertTrue(model.botDenkt)
        await model.botTaak?.value
        XCTAssertEqual(model.spel?.beurten.count, 6)
        model.ongedaan()
        XCTAssertEqual(model.spel?.beurten.count, 4)
        XCTAssertEqual(model.spel?.stand.aanBeurt, 0)
        XCTAssertEqual(model.spel?.stand.rest, [141, 501])
        XCTAssertEqual(model.spel?.stand.legsTotaal, [0, 0])
    }

    func testOngedaanOverLegGrensTerwijlBotDenkt() async throws {
        var spel = botSpel(legs: 2)
        for score in [180, 0, 180, 0, 141] { try spel.gooi(score) }
        let model = botModel(spel, wachtijd: .seconds(3600))
        XCTAssertTrue(model.botDenkt)
        model.ongedaan()
        XCTAssertFalse(model.botDenkt)
        XCTAssertEqual(model.spel?.stand.rest, [141, 501])
        XCTAssertEqual(model.spel?.stand.aanBeurt, 0)
    }

    /// Na een herstart gebeurt er niets zolang het spelscherm er niet is; daarna gooit hij na de volle wachttijd.
    func testBotGooitNaHerstartPasAlsHetSchermErIs() async {
        let eerste = botModel(botSpel(beginner: 1), wachtijd: .seconds(3600))
        eerste.pauzeBot()
        let terug = SpelModel(opslag: opslag, tikRust: .zero, wachtijd: .milliseconds(50))
        XCTAssertEqual(terug.spel?.instellingen.dartbot, 5)
        XCTAssertFalse(terug.botDenkt)
        try? await Task.sleep(for: .milliseconds(150))
        XCTAssertEqual(terug.spel?.beurten.count, 0, "geen worp op het beginscherm")
        terug.hervatBot()
        XCTAssertTrue(terug.botDenkt)
        await terug.botTaak?.value
        XCTAssertEqual(terug.spel?.beurten.count, 1)
        XCTAssertEqual(terug.spel?.stand.aanBeurt, 0)
    }

    /// Een nieuw potje waarin de bot begint, wacht tot het scherm er is.
    func testNieuwPotjeBotBegintPasMetScherm() async {
        let model = SpelModel(opslag: opslag, tikRust: .zero, wachtijd: .zero)
        model.zet(botSpel(beginner: 1))
        XCTAssertFalse(model.botDenkt)
        model.hervatBot()
        XCTAssertTrue(model.botDenkt)
        await model.botTaak?.value
        XCTAssertEqual(model.spel?.beurten.count, 1)
    }

    func testPauzeStaatDeBotStil() async {
        let model = botModel(botSpel(beginner: 1), wachtijd: .milliseconds(50))
        model.pauzeBot()
        XCTAssertFalse(model.botDenkt)
        try? await Task.sleep(for: .milliseconds(150))
        XCTAssertEqual(model.spel?.beurten.count, 0)
        model.hervatBot()
        await model.botTaak?.value
        XCTAssertEqual(model.spel?.beurten.count, 1)
    }

    /// De bot gooit het potje uit; ongedaan geeft jou de beurt terug en het potje is weer open.
    func testOngedaanNaUitgooiVanDeBot() async throws {
        var spel = Spel(Instellingen(spelers: ["Jan", "Dartbot"], legsPerSet: 1, startScore: 301, dartbot: 10))
        for score in [0, 180, 0, 119] { try spel.gooi(score) }
        XCTAssertEqual(spel.stand.rest, [301, 2])
        let model = botModel()
        var gewonnen = false
        for zaad in UInt64(1)...400 {
            model.toeval = VasteToeval(zaad: zaad)
            model.zet(spel)
            model.snel(0)
            await model.botTaak?.value
            if model.spel?.stand.winnaar == 1 { gewonnen = true; break }
        }
        XCTAssertTrue(gewonnen, "de bot gooit binnen 400 pogingen uit")
        model.ongedaan()
        XCTAssertNil(model.spel?.stand.winnaar)
        XCTAssertEqual(model.spel?.stand.aanBeurt, 0)
        XCTAssertEqual(model.spel?.beurten.count, 4)
        XCTAssertFalse(model.botDenkt)
    }

    func testStopAnnuleertDeBot() async {
        let model = botModel(botSpel(beginner: 1), wachtijd: .milliseconds(50))
        XCTAssertTrue(model.botDenkt)
        model.stop()
        XCTAssertNil(model.botTaak)
        XCTAssertFalse(model.botDenkt)
        try? await Task.sleep(for: .milliseconds(150))
        XCTAssertNil(model.spel)
        XCTAssertNil(model.botPijlen)
    }

    func testNieuwPotjeVervangtLopendeBotBeurt() async {
        let model = botModel(botSpel(beginner: 1), wachtijd: .milliseconds(50))
        model.zet(Spel(Instellingen(spelers: ["Jan", "Piet"])))
        XCTAssertFalse(model.botDenkt)
        try? await Task.sleep(for: .milliseconds(150))
        XCTAssertEqual(model.spel?.beurten.count, 0)
    }

    func testRevancheHoudtHetNiveau() async throws {
        var spel = botSpel(legs: 1)
        for score in [180, 0, 180, 0, 141] { try spel.gooi(score) }
        let model = botModel(spel)
        model.revanche()
        XCTAssertEqual(model.spel?.instellingen.dartbot, 5)
        XCTAssertEqual(model.spel?.instellingen.beginner, 1)
        XCTAssertTrue(model.botDenkt, "de bot begint de revanche")
        model.stop()
    }

    func testRevancheBewaartDeNieuweBeginnerAlsLaatste() {
        let model = SpelModel(opslag: opslag, tikRust: .zero)
        model.start(Instellingen(spelers: ["Jan", "Piet"], beginner: 0))
        model.revanche()
        XCTAssertEqual(Voorkeuren(opslag: opslag).laatsteX01?.beginner, 1)
        model.revanche()
        XCTAssertEqual(Voorkeuren(opslag: opslag).laatsteX01?.beginner, 0)
    }

    func testBotGooitEenKeerPerBeurt() async {
        let model = botModel(botSpel(beginner: 1))
        await model.botTaak?.value
        try? await Task.sleep(for: .milliseconds(100))
        XCTAssertEqual(model.spel?.beurten.count, 1, "na zijn beurt is jouw beurt; hij gooit niet nog eens")
        XCTAssertNil(model.botTaak)
    }

    func testUitslagMetBotTeltNiet() throws {
        var spel = botSpel(legs: 1)
        for score in [180, 0, 180, 0, 141] { try spel.gooi(score) }
        let u = try XCTUnwrap(Uitslag.van(spel))
        XCTAssertEqual(u.bot, 5)
        XCTAssertEqual(Statistiek.namen([u]), ["Jan"])
        XCTAssertEqual(Statistiek.speler("Dartbot", [u]).potjes, 0)
        let jan = Statistiek.speler("Jan", [u])
        XCTAssertEqual(jan.potjes, 1)
        XCTAssertEqual(jan.gewonnen, 1)
        XCTAssertEqual(jan.honderdTachtigs, 2)
    }

    func testUitslagZonderBotHeeftGeenNiveau() throws {
        var spel = Spel(Instellingen(spelers: ["Jan", "Piet"], legsPerSet: 1))
        for score in [180, 0, 180, 0, 141] { try spel.gooi(score) }
        XCTAssertNil(try XCTUnwrap(Uitslag.van(spel)).bot)
    }

    func testDartbotVoorkeuren() {
        let v = Voorkeuren(opslag: opslag)
        XCTAssertEqual(v.dartbotNiveau, 5)
        XCTAssertFalse(v.dartbotAan)
        v.dartbotNiveau = 8
        XCTAssertEqual(Voorkeuren(opslag: opslag).dartbotNiveau, 8)
        v.dartbotNiveau = 40
        XCTAssertEqual(v.dartbotNiveau, 5, "buiten 1 tot 10 valt terug op 5")
        v.onthoud(["Jan"])
        XCTAssertFalse(v.namen.contains("Dartbot"))
    }
}
