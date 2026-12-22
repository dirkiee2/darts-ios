import XCTest
@testable import Darts

@MainActor
final class BordenModelTests: XCTestCase {
    /// Elke test heeft zijn eigen net (XCTest maakt per test een nieuw object).
    private lazy var net = NepNet()

    /// Wat de tests van een telefoon nodig hebben: de opslag, de kanalen en het aantal gemaakte kanalen.
    private final class Doos {
        var deelnemer: DeelnemerKanaal?
        var leiderGemaakt = 0
        var deelnemerGemaakt = 0
    }

    private struct Telefoontje {
        let opslag: UserDefaults
        let toernooiOpslag: UserDefaults
        let toernooi: ToernooiModel
        let model: BordenModel
        let doos: Doos
    }

    private func suite() -> UserDefaults {
        UserDefaults(suiteName: "darts.tests.\(UUID().uuidString)")!
    }

    /// Een telefoon op het nep-net; met `opslag` en `toernooiOpslag` start hij opnieuw op oude gegevens.
    private func maak(opslag: UserDefaults? = nil, toernooiOpslag: UserDefaults? = nil,
                      startWacht: Duration = .milliseconds(200)) -> Telefoontje {
        let eigen = opslag ?? suite()
        let tOpslag = toernooiOpslag ?? suite()
        let doos = Doos()
        let tm = ToernooiModel(opslag: tOpslag)
        let net = self.net
        let model = BordenModel(
            opslag: eigen, toernooi: tm,
            maakLeider: { doos.leiderGemaakt += 1; return net.leider() },
            maakDeelnemer: {
                doos.deelnemerGemaakt += 1
                let k = net.deelnemer()
                doos.deelnemer = k
                return k
            },
            startWacht: startWacht)
        return Telefoontje(opslag: eigen, toernooiOpslag: tOpslag, toernooi: tm, model: model, doos: doos)
    }

    private func nieuwToernooi(_ n: Int = 4) -> Toernooi {
        let namen = ["Jan", "Piet", "Klaas", "Kees", "Mark", "Wim"]
        return Toernooi(spelers: Array(namen.prefix(n)), startScore: 501, pouleBestOf: 1,
                        naPoule: .finale, knockoutBestOf: 1)
    }

    private func leider(_ n: Int = 4) -> Telefoontje {
        let l = maak()
        l.model.begin(nieuwToernooi(n))
        return l
    }

    private func deelnemer(_ l: Telefoontje) -> Telefoontje {
        let d = maak()
        verbind(d)
        return d
    }

    private func verbind(_ d: Telefoontje) {
        d.model.zoek()
        guard let g = d.model.gevonden.first else { return XCTFail("geen toernooi gevonden") }
        d.model.meedoen(g)
    }

    /// Een uitgespeeld potje voor wedstrijd `id`; de a-kant wint.
    private func spel(_ t: Toernooi, _ id: Int) -> Spel {
        let w = t.wedstrijden[id]
        var spel = Spel(t.instellingen(id, beginner: w.a!))
        while spel.stand.winnaar == nil {
            let s = spel.stand
            _ = try? spel.gooi(s.aanBeurt == 0 ? min(180, s.rest[0]) : 0)
        }
        return spel
    }

    @discardableResult
    private func start(_ t: Telefoontje, _ id: Int) -> Bool {
        var uitkomst = false
        t.model.vraagStart(id) { uitkomst = $0 }
        return uitkomst
    }

    private func speelAlles(_ l: Telefoontje) {
        while let w = l.model.toernooi?.volgende {
            XCTAssertTrue(start(l, w.id))
            l.model.potjeKlaar(w.id, spel(l.model.toernooi!, w.id))
        }
    }

    // MARK: Meedoen

    func testDeelnemerKrijgtToestandBijMeedoen() {
        let l = leider()
        let vrij = l.model.vrijePotjes()
        XCTAssertTrue(start(l, vrij[0].id))
        l.model.potjeKlaar(vrij[0].id, spel(l.model.toernooi!, vrij[0].id))
        let tweede = l.model.vrijePotjes()[0].id
        XCTAssertTrue(start(l, tweede))

        let d = deelnemer(l)
        XCTAssertEqual(d.model.rol, .deelnemer)
        XCTAssertEqual(d.model.toestand, l.model.toestand)
        XCTAssertTrue(d.model.toernooi?.wedstrijden[vrij[0].id].gespeeld == true)
        XCTAssertEqual(d.model.bezig(tweede)?.telefoon, l.model.telefoon.id)
        XCTAssertFalse(d.model.isVanMij(tweede))
        XCTAssertTrue(l.model.isVanMij(tweede))
        XCTAssertEqual(l.model.aantalVerbonden, 1)
        XCTAssertEqual(l.model.toestand?.telefoons.map(\.naam), ["Bord 1", "Bord 2"])

        // Ook als het toernooi al klaar is, ziet een nieuwe telefoon meteen de eindstand.
        net = NepNet()
        let l2 = leider()
        speelAlles(l2)
        XCTAssertTrue(l2.model.toernooi?.klaar == true)
        let laat = deelnemer(l2)
        XCTAssertEqual(laat.model.toestand, l2.model.toestand)
        XCTAssertTrue(laat.model.toernooi?.klaar == true)
        XCTAssertEqual(l2.model.toestand?.telefoons.map(\.naam), ["Bord 1", "Bord 2"])
    }

    func testDeelnemersKrijgenNamenInVolgorde() {
        let l = leider()
        _ = deelnemer(l)
        _ = deelnemer(l)
        XCTAssertEqual(l.model.toestand?.telefoons.map(\.naam), ["Bord 1", "Bord 2", "Bord 3"])
        XCTAssertEqual(l.model.aantalVerbonden, 2)
    }

    // MARK: Starten

    func testStartenOpTweeBordenTegelijk() {
        let l = leider()
        let d1 = deelnemer(l)
        let d2 = deelnemer(l)
        // Drie borden: de lijst heeft drie kandidaten; kies er twee zonder gemeenschappelijke speler.
        let vrij = l.model.vrijePotjes()
        XCTAssertEqual(vrij.count, 3)
        let eerste = vrij[0]
        guard let tweede = vrij.first(where: {
            Set([$0.a, $0.b]).isDisjoint(with: Set([eerste.a, eerste.b]))
        }) else { return XCTFail("geen tweede potje zonder dezelfde speler") }
        XCTAssertTrue(start(l, eerste.id))
        XCTAssertTrue(start(d1, tweede.id))
        XCTAssertEqual(l.model.toestand?.bezig.count, 2)
        XCTAssertEqual(d2.model.toestand?.bezig.count, 2)

        XCTAssertFalse(start(d2, tweede.id))
        XCTAssertEqual(d2.model.melding, "Dit potje is net op een ander bord begonnen")
        XCTAssertFalse(start(l, tweede.id))
        XCTAssertEqual(l.model.melding, "Dit potje is net op een ander bord begonnen")

        // Een potje met een speler die al op een ander bord speelt is niet vrij.
        let bezet = Set([eerste.a, eerste.b])
        if let overlap = l.model.toernooi?.wedstrijden.first(where: {
            $0.fase == .poule && $0.id != eerste.id && $0.id != tweede.id
                && !Set([$0.a, $0.b]).isDisjoint(with: bezet)
        }) {
            XCTAssertFalse(start(d2, overlap.id))
            XCTAssertEqual(d2.model.melding, "Dit potje is niet meer vrij")
        }
    }

    func testStartZonderAntwoordLooptAf() async throws {
        let stil = StilKanaal()
        let model = BordenModel(opslag: suite(), toernooi: ToernooiModel(opslag: suite()),
                                maakLeider: { fatalError("geen leider") },
                                maakDeelnemer: { stil },
                                startWacht: .milliseconds(30))
        model.meedoen(GevondenToernooi(id: "x", omschrijving: "Jan, Piet · 501"))
        stil.ontvangen?(try BerichtCodec.codeer(.toestand(BordToestand(toernooi: nieuwToernooi()))))
        var uitkomst: Bool?
        model.vraagStart(0) { uitkomst = $0 }
        XCTAssertNil(uitkomst)
        XCTAssertTrue(model.wachtOpAntwoord)
        // Op een drukke Mac kan het langer duren: hooguit 5 s wachten.
        for _ in 0..<100 where uitkomst == nil { try? await Task.sleep(for: .milliseconds(50)) }
        XCTAssertEqual(uitkomst, false)
        XCTAssertFalse(model.wachtOpAntwoord)
        XCTAssertEqual(model.melding, "Geen antwoord van het toernooi")
    }

    /// Het antwoord komt pas na de time-out: de deelnemer wacht niet meer en moet het potje vrijgeven.
    /// Nagebootst door het verzoek rechtstreeks over het kanaal te sturen, zonder dat het model wacht.
    func testLaatAntwoordGeeftPotjeVrij() {
        let l = leider()
        let d = deelnemer(l)
        let id = l.model.vrijePotjes()[0].id
        let kanaal = d.doos.deelnemer!
        kanaal.stuur(try! BerichtCodec.codeer(.start(wedstrijd: id, telefoon: d.model.telefoon.id)))
        XCTAssertNil(l.model.bezig(id))
        XCTAssertTrue(start(d, id))

        // Heropenen: de oude uitslag komt terug.
        d.model.stopPotje(id)
        let uitslag = spel(l.model.toernooi!, id)
        XCTAssertTrue(start(d, id))
        d.model.potjeKlaar(id, uitslag)
        kanaal.stuur(try! BerichtCodec.codeer(.heropen(wedstrijd: id, telefoon: d.model.telefoon.id)))
        XCTAssertNil(l.model.bezig(id))
        XCTAssertEqual(l.model.toernooi?.wedstrijden[id].spel, uitslag)
        XCTAssertEqual(l.toernooi.toernooi, l.model.toernooi)
    }

    func testTussenstandWordtNietBewaard() {
        let l = leider()
        let d = deelnemer(l)
        let id = l.model.vrijePotjes()[0].id
        XCTAssertTrue(start(d, id))
        let voorL = l.opslag.data(forKey: BordenModel.sleutelToestand)
        let voorD = d.opslag.data(forKey: BordenModel.sleutelToestand)
        var s = Spel(l.model.toernooi!.instellingen(id, beginner: l.model.toernooi!.wedstrijden[id].a!))
        _ = try? s.gooi(100)
        d.model.tussenstand(id, s)
        XCTAssertNotNil(l.model.bezig(id)?.tussenstand)
        XCTAssertNotNil(d.model.bezig(id)?.tussenstand)
        XCTAssertEqual(l.opslag.data(forKey: BordenModel.sleutelToestand), voorL)
        XCTAssertEqual(d.opslag.data(forKey: BordenModel.sleutelToestand), voorD)
    }

    // MARK: Uitslagen

    func testUitslagKomtOverEnTeltEenKeer() {
        let l = leider()
        let d = deelnemer(l)
        let id = l.model.vrijePotjes()[0].id
        XCTAssertTrue(start(d, id))
        let uitslag = spel(l.model.toernooi!, id)
        d.model.potjeKlaar(id, uitslag)
        XCTAssertTrue(l.model.toernooi?.wedstrijden[id].gespeeld == true)
        XCTAssertEqual(l.toernooi.toernooi, l.model.toernooi)
        XCTAssertEqual(d.model.toernooi, l.model.toernooi)
        XCTAssertTrue(d.model.wachtendeUitslagen.isEmpty)
        let volgnummer = l.model.toestand?.volgnummer

        net.knip(d.doos.deelnemer!)
        d.model.potjeKlaar(id, uitslag)
        XCTAssertEqual(d.model.wachtendeUitslagen, [id])
        net.herstel(d.doos.deelnemer!)
        XCTAssertTrue(d.model.wachtendeUitslagen.isEmpty)
        XCTAssertEqual(l.model.toestand?.volgnummer, volgnummer)
        XCTAssertEqual(l.model.toernooi?.wedstrijden[id].spel, uitslag)
        XCTAssertNil(d.model.melding)
    }

    func testUitslagWachtTotVerbindingTerug() {
        let l = leider()
        let d = deelnemer(l)
        let id = l.model.vrijePotjes()[0].id
        XCTAssertTrue(start(d, id))
        net.knip(d.doos.deelnemer!)
        XCTAssertFalse(d.model.leiderBereikbaar)
        d.model.potjeKlaar(id, spel(l.model.toernooi!, id))
        XCTAssertEqual(d.model.wachtendeUitslagen, [id])
        XCTAssertFalse(l.model.toernooi?.wedstrijden[id].gespeeld == true)
        net.herstel(d.doos.deelnemer!)
        XCTAssertTrue(d.model.leiderBereikbaar)
        XCTAssertTrue(l.model.toernooi?.wedstrijden[id].gespeeld == true)
        XCTAssertTrue(d.model.wachtendeUitslagen.isEmpty)
        XCTAssertEqual(l.toernooi.toernooi, l.model.toernooi)
    }

    func testVrijgevenEnLateUitslagGeweigerd() {
        let l = leider()
        let d = deelnemer(l)
        let id = l.model.vrijePotjes()[0].id
        let w = l.model.toernooi!.wedstrijden[id]
        let t = l.model.toernooi!
        let namen = "\(t.spelers[w.a!]) – \(t.spelers[w.b!])"
        XCTAssertTrue(start(d, id))
        net.knip(d.doos.deelnemer!)
        d.model.potjeKlaar(id, spel(t, id))
        l.model.vrijgeven(id)
        XCTAssertNil(l.model.bezig(id))
        XCTAssertTrue(start(l, id))
        net.herstel(d.doos.deelnemer!)
        XCTAssertEqual(d.model.melding,
                       "De uitslag van \(namen) telde niet meer: het potje was al vrijgegeven.")
        XCTAssertTrue(d.model.wachtendeUitslagen.isEmpty)
        XCTAssertFalse(l.model.toernooi?.wedstrijden[id].gespeeld == true)
        XCTAssertTrue(l.model.isVanMij(id))
    }

    // MARK: Herstarten

    func testLeiderHerstartBehoudtBezig() {
        let l = leider()
        let d = deelnemer(l)
        let vrij = l.model.vrijePotjes()
        XCTAssertTrue(start(l, vrij[0].id))
        XCTAssertTrue(start(d, vrij[1].id))
        net.knip(d.doos.deelnemer!)
        d.model.potjeKlaar(vrij[1].id, spel(l.model.toernooi!, vrij[1].id))
        let bezig = l.model.toestand?.bezig
        let telefoons = l.model.toestand?.telefoons
        XCTAssertEqual(bezig?.count, 2)

        let nieuw = maak(opslag: l.opslag, toernooiOpslag: l.toernooiOpslag)
        XCTAssertEqual(nieuw.model.rol, .leider)
        nieuw.model.hervat()
        XCTAssertEqual(nieuw.model.toestand?.bezig, bezig)
        XCTAssertEqual(nieuw.model.toestand?.telefoons, telefoons)
        XCTAssertEqual(nieuw.model.telefoon.id, l.model.telefoon.id)
        XCTAssertEqual(nieuw.doos.leiderGemaakt, 1)

        net.herstel(d.doos.deelnemer!)
        XCTAssertTrue(d.model.leiderBereikbaar)
        XCTAssertTrue(nieuw.model.toernooi?.wedstrijden[vrij[1].id].gespeeld == true)
        XCTAssertTrue(d.model.wachtendeUitslagen.isEmpty)
        XCTAssertEqual(nieuw.toernooi.toernooi, nieuw.model.toernooi)
        XCTAssertEqual(nieuw.model.toestand?.bezig.map(\.wedstrijd), [vrij[0].id])
    }

    func testDeelnemerHerstartBehoudtWachtrij() {
        let l = leider()
        let d = deelnemer(l)
        let id = l.model.vrijePotjes()[0].id
        XCTAssertTrue(start(d, id))
        net.knip(d.doos.deelnemer!)
        d.model.potjeKlaar(id, spel(l.model.toernooi!, id))
        XCTAssertEqual(d.model.wachtendeUitslagen, [id])

        let nieuw = maak(opslag: d.opslag, toernooiOpslag: d.toernooiOpslag)
        XCTAssertEqual(nieuw.model.rol, .deelnemer)
        XCTAssertEqual(nieuw.model.wachtendeUitslagen, [id])
        XCTAssertEqual(nieuw.model.telefoon.id, d.model.telefoon.id)
        XCTAssertNotNil(nieuw.model.toestand)
        XCTAssertEqual(nieuw.doos.deelnemerGemaakt, 0)

        nieuw.model.hervat()
        XCTAssertTrue(nieuw.model.leiderBereikbaar)
        XCTAssertTrue(nieuw.model.wachtendeUitslagen.isEmpty)
        XCTAssertTrue(l.model.toernooi?.wedstrijden[id].gespeeld == true)
        XCTAssertEqual(l.model.toestand?.telefoons.count, 2)
    }

    // MARK: Stoppen, verlaten, heropenen

    /// Een kanaal dat alles bewaart wat verstuurd wordt, zodat de volgorde te zien is.
    private final class StubDeelnemer: DeelnemerKanaal {
        var gevonden: [GevondenToernooi] = []
        var veranderd: (@MainActor () -> Void)?
        var ontvangen: (@MainActor (Data) -> Void)?
        var verbonden = false
        var verstuurd: [Bericht] = []
        func zoek() {}
        func stopZoeken() {}
        func verbind(_ t: GevondenToernooi) {}
        func verbreek() {}
        func stuur(_ data: Data) {
            if let b = try? BerichtCodec.decodeer(data) { verstuurd.append(b) }
        }
    }

    private func aantalUitslagen(_ k: StubDeelnemer) -> Int {
        k.verstuurd.filter { if case .uitslag = $0 { return true } else { return false } }.count
    }

    func testWachtrijGaatPasNaDeToestandMee() throws {
        let l = leider()
        let d = deelnemer(l)
        let id = l.model.vrijePotjes()[0].id
        XCTAssertTrue(start(d, id))
        net.knip(d.doos.deelnemer!)
        d.model.potjeKlaar(id, spel(l.model.toernooi!, id))

        let stub = StubDeelnemer()
        let nieuw = BordenModel(opslag: d.opslag, toernooi: d.toernooi,
                                maakLeider: { fatalError() }, maakDeelnemer: { stub })
        nieuw.hervat()
        stub.verbonden = true
        stub.veranderd?()
        XCTAssertEqual(stub.verstuurd.count, 1)
        XCTAssertEqual(aantalUitslagen(stub), 0)
        stub.ontvangen?(try BerichtCodec.codeer(.toestand(l.model.toestand!)))
        XCTAssertEqual(aantalUitslagen(stub), 1)
        XCTAssertEqual(nieuw.rol, .deelnemer)
    }

    func testAnderToernooiMetDezelfdeNaamWistWachtrij() {
        let l = leider()
        let d = deelnemer(l)
        let id = l.model.vrijePotjes()[0].id
        XCTAssertTrue(start(d, id))
        net.knip(d.doos.deelnemer!)
        d.model.potjeKlaar(id, spel(l.model.toernooi!, id))
        XCTAssertEqual(d.model.wachtendeUitslagen, [id])

        let nieuweLeider = leider()
        net.herstel(d.doos.deelnemer!)
        XCTAssertEqual(d.model.rol, .geen)
        XCTAssertNil(d.model.toestand)
        XCTAssertTrue(d.model.wachtendeUitslagen.isEmpty)
        XCTAssertEqual(d.model.melding, "Het toernooi is gestopt")
        XCTAssertFalse(nieuweLeider.model.toernooi?.wedstrijden[id].gespeeld == true)
        XCTAssertEqual(nieuweLeider.model.toestand?.telefoons.count, 1)
    }

    /// Sluit de leider een afgelopen toernooi, dan houdt de deelnemer de eindstand en hoort hij "afgelopen".
    func testAfgelopenToernooiLaatEindstandAanDeelnemer() {
        let l = leider()
        let d = deelnemer(l)
        speelAlles(l)
        XCTAssertEqual(l.model.toernooi?.klaar, true)
        XCTAssertNil(d.model.laatsteEindstand)
        l.model.stopToernooi()
        XCTAssertEqual(d.model.rol, .geen)
        XCTAssertEqual(d.model.laatsteEindstand?.klaar, true)
        XCTAssertEqual(d.model.melding, "Het toernooi is afgelopen")
        d.model.wisEindstand()
        XCTAssertNil(d.model.laatsteEindstand)
    }

    func testGestoptToernooiHeeftGeenEindstand() {
        let l = leider()
        let d = deelnemer(l)
        l.model.stopToernooi()
        XCTAssertNil(d.model.laatsteEindstand)
    }

    func testToernooiGestopt() {
        let l = leider()
        let d = deelnemer(l)
        l.model.stopToernooi()
        XCTAssertEqual(l.model.rol, .geen)
        XCTAssertNil(l.model.toestand)
        XCTAssertEqual(d.model.rol, .geen)
        XCTAssertNil(d.model.toestand)
        XCTAssertTrue(d.model.wachtendeUitslagen.isEmpty)
        XCTAssertEqual(d.model.melding, "Het toernooi is gestopt")
        XCTAssertNil(BordenModel(opslag: d.opslag, toernooi: d.toernooi,
                                 maakLeider: { fatalError() }, maakDeelnemer: { fatalError() }).toestand)
    }

    func testDeelnemerVerlaat() {
        let l = leider()
        let d = deelnemer(l)
        d.model.verlaat()
        XCTAssertEqual(d.model.rol, .geen)
        XCTAssertNil(d.model.toestand)
        XCTAssertEqual(l.model.toestand?.telefoons.count, 1)
    }

    func testDeelnemerHeropentPotje() {
        let l = leider()
        let d = deelnemer(l)
        let id = l.model.vrijePotjes()[0].id
        XCTAssertTrue(start(l, id))
        l.model.potjeKlaar(id, spel(l.model.toernooi!, id))
        var oud: Spel?
        d.model.vraagHeropen(id) { oud = $0 }
        XCTAssertNotNil(oud)
        XCTAssertEqual(l.model.bezig(id)?.telefoon, d.model.telefoon.id)
        XCTAssertFalse(l.model.toernooi?.wedstrijden[id].gespeeld == true)
        XCTAssertTrue(d.model.isVanMij(id))
    }

    func testStopPotjeZonderVerbindingWachtTotHerstel() {
        let l = leider()
        let d = deelnemer(l)
        let id = l.model.vrijePotjes()[0].id
        XCTAssertTrue(start(d, id))
        net.knip(d.doos.deelnemer!)
        d.model.stopPotje(id)
        XCTAssertNotNil(l.model.bezig(id))

        // Ook na een herstart van de deelnemer gaat het vrijgeven alsnog mee bij herverbinden.
        let nieuw = maak(opslag: d.opslag, toernooiOpslag: d.toernooiOpslag)
        nieuw.model.hervat()
        XCTAssertNil(l.model.bezig(id))
        XCTAssertNil(nieuw.model.bezig(id))
    }

    func testDubbeleVerbindingVanDezelfdeTelefoonTeltEenKeer() throws {
        let stub = StubLeider()
        let l = BordenModel(opslag: suite(), toernooi: ToernooiModel(opslag: suite()),
                            maakLeider: { stub }, maakDeelnemer: { fatalError() })
        l.begin(nieuwToernooi())
        let tel = Telefoon(id: UUID(), naam: "Bord")
        let v1 = UUID(), v2 = UUID()
        let bericht = try BerichtCodec.codeer(.meedoen(tel))
        stub.ontvangen?(v1, bericht)
        XCTAssertEqual(l.aantalVerbonden, 1)
        stub.ontvangen?(v2, bericht)
        XCTAssertEqual(l.aantalVerbonden, 1)
        stub.weg?(v1)
        XCTAssertEqual(l.aantalVerbonden, 1)
        stub.weg?(v2)
        XCTAssertEqual(l.aantalVerbonden, 0)
    }

    // MARK: Zonder netwerk

    func testGewoonToernooiGebruiktGeenKanaal() {
        let t = maak()
        t.model.hervat()
        t.toernooi.begin(nieuwToernooi())
        t.model.hervat()
        XCTAssertEqual(t.model.rol, .geen)
        XCTAssertEqual(t.doos.leiderGemaakt, 0)
        XCTAssertEqual(t.doos.deelnemerGemaakt, 0)
        XCTAssertNil(t.model.toestand)
    }
}

/// Een deelnemerkanaal dat verbonden is maar nooit antwoordt.
@MainActor
private final class StilKanaal: DeelnemerKanaal {
    var gevonden: [GevondenToernooi] = []
    var veranderd: (@MainActor () -> Void)?
    var ontvangen: (@MainActor (Data) -> Void)?
    var verbonden: Bool { true }
    func zoek() {}
    func stopZoeken() {}
    func verbind(_ t: GevondenToernooi) {}
    func verbreek() {}
    func stuur(_ data: Data) {}
}

/// Een leiderkanaal voor tests die zelf verbindingen en berichten aanleveren.
@MainActor
private final class StubLeider: LeiderKanaal {
    var ontvangen: (@MainActor (UUID, Data) -> Void)?
    var weg: (@MainActor (UUID) -> Void)?
    var veranderd: (@MainActor () -> Void)?
    func start(omschrijving: String) {}
    func stop() {}
    func stuur(_ data: Data, naar verbinding: UUID) {}
    func stuurIedereen(_ data: Data) {}
}
