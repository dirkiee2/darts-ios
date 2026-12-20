import XCTest
import SwiftData
@testable import Darts

@MainActor
final class ToernooiModelTests: XCTestCase {
    private var opslag: UserDefaults!

    override func setUp() {
        super.setUp()
        opslag = UserDefaults(suiteName: "darts.tests.\(UUID().uuidString)")
    }

    private func nieuw(_ n: Int, na: NaPoule? = nil) -> Toernooi {
        let namen = ["Jan", "Piet", "Klaas", "Mark", "Kees", "Wim", "Henk", "Bert"]
        return Toernooi(spelers: Array(namen.prefix(n)), startScore: 501, pouleBestOf: 3,
                        naPoule: na ?? Toernooi.standaardNaPoule(n), knockoutBestOf: 5)
    }

    private func leg(_ spel: inout Spel, voor wie: Int) {
        let nu = spel.stand.legNummer
        while spel.stand.legNummer == nu {
            let s = spel.stand
            let score = s.aanBeurt == wie ? min(180, s.rest[wie]) : 0
            _ = try? spel.gooi(score)
        }
    }

    /// Speelt wedstrijd `id` uit. Standaard wint de speler met de laagste index met alle legs;
    /// `wint` kiest anders de winnende speler-index.
    private func speelUit(_ model: ToernooiModel, _ id: Int,
                          wint: (Int, Int) -> Int = { min($0, $1) }) {
        guard let t = model.toernooi, let w = t.wedstrijden.first(where: { $0.id == id }),
              let a = w.a, let b = w.b else { return }
        var spel = Spel(t.instellingen(id, beginner: a))
        let kant = wint(a, b) == a ? 0 : 1
        for _ in 0..<spel.instellingen.legsPerSet { leg(&spel, voor: kant) }
        model.verwerk(id, spel)
    }

    private func speelAlles(_ model: ToernooiModel, wint: (Int, Int) -> Int = { min($0, $1) }) {
        while let w = model.toernooi?.volgende { speelUit(model, w.id, wint: wint) }
    }

    func testToernooiBewaardEnTeruggeladen() {
        let model = ToernooiModel(opslag: opslag)
        XCTAssertNil(model.toernooi)
        model.begin(nieuw(4))
        speelUit(model, 0)
        let terug = ToernooiModel(opslag: opslag)
        XCTAssertEqual(terug.toernooi, model.toernooi)
        XCTAssertTrue(terug.toernooi?.wedstrijden[0].gespeeld == true)
        let spel = terug.heropen(0)
        XCTAssertNotNil(spel)
        XCTAssertEqual(ToernooiModel(opslag: opslag).toernooi?.wedstrijden[0].gespeeld, false)
        terug.stop()
        XCTAssertNil(ToernooiModel(opslag: opslag).toernooi)
    }

    func testBeginVervangtBestaandToernooi() {
        let model = ToernooiModel(opslag: opslag)
        model.begin(nieuw(3))
        let tweede = nieuw(4)
        model.begin(tweede)
        XCTAssertEqual(ToernooiModel(opslag: opslag).toernooi?.id, tweede.id)
    }

    func testKapotteOpslagLaadtAlsNil() {
        opslag.set(Data("geen json".utf8), forKey: "darts.toernooi")
        XCTAssertNil(ToernooiModel(opslag: opslag).toernooi)
    }

    func testZonderToernooiDoetNietsBijVerwerkEnHeropen() {
        let model = ToernooiModel(opslag: opslag)
        model.verwerk(0, Spel(Instellingen(spelers: ["A", "B"])))
        XCTAssertNil(model.heropen(0))
        XCTAssertNil(model.toernooi)
    }

    func testSpelModelToernooiWedstrijdBewaard() {
        let model = SpelModel(opslag: opslag, tikRust: .zero)
        XCTAssertNil(model.toernooiWedstrijd)
        model.start(Instellingen(spelers: ["A", "B"]), toernooiWedstrijd: 3)
        XCTAssertEqual(model.toernooiWedstrijd, 3)
        XCTAssertEqual(SpelModel(opslag: opslag, tikRust: .zero).toernooiWedstrijd, 3)
        model.stop()
        XCTAssertNil(model.toernooiWedstrijd)
        XCTAssertNil(SpelModel(opslag: opslag, tikRust: .zero).toernooiWedstrijd)
        model.start(Instellingen(spelers: ["A", "B"]))
        XCTAssertNil(SpelModel(opslag: opslag, tikRust: .zero).toernooiWedstrijd)
    }

    func testOudLopendPotjeZonderToernooiWedstrijdLaadtMetNil() throws {
        let spel = Spel(Instellingen(spelers: ["A", "B"]))
        opslag.set(try JSONEncoder().encode(spel), forKey: SpelModel.sleutel)
        let model = SpelModel(opslag: opslag, tikRust: .zero)
        XCTAssertNotNil(model.spel)
        XCTAssertNil(model.toernooiWedstrijd)
    }

    func testToernooiUitslagVolgorde() {
        let model = ToernooiModel(opslag: opslag)
        model.begin(nieuw(6))
        XCTAssertNil(ToernooiUitslag.van(model.toernooi!))
        speelAlles(model)
        guard let t = model.toernooi, let u = ToernooiUitslag.van(t) else {
            return XCTFail("toernooi hoort klaar te zijn")
        }
        XCTAssertEqual(u.namen, t.spelers)
        XCTAssertEqual(u.startScore, 501)
        XCTAssertEqual(u.volgorde.count, 6)
        XCTAssertEqual(Set(u.volgorde), Set(0..<6))
        XCTAssertEqual(u.volgorde[0], t.winnaar)
        let finale = t.wedstrijden.last!
        let finalist = finale.a == t.winnaar ? finale.b : finale.a
        XCTAssertEqual(u.volgorde[1], finalist)
        XCTAssertEqual(u.naPoule, "halveFinales")
        XCTAssertEqual(u.pouleBestOf, 3)
        XCTAssertEqual(u.knockoutBestOf, 5)
        XCTAssertEqual(u.aantalWedstrijden, t.wedstrijden.count)
        // Plaatsen 3 en 4: de verliezers van de halve finales, dan de rest van de poulestand.
        let halve = t.wedstrijden.filter { $0.fase == .halveFinale }
        let verliezers = halve.compactMap { $0.winnaar == $0.a ? $0.b : $0.a }
        XCTAssertEqual(Array(u.volgorde[2...3]), t.stand.map(\.speler).filter { verliezers.contains($0) })
        let rest = t.stand.map(\.speler).filter { !u.volgorde[0...3].contains($0) }
        XCTAssertEqual(Array(u.volgorde[4...]), rest)
    }

    func testToernooiUitslagHalveFinalesExacteVolgorde() {
        let model = ToernooiModel(opslag: opslag)
        model.begin(nieuw(6))
        // Poule: laagste index wint. Halve finales: 3 wint van 0, 2 wint van 1. Finale: 2 wint van 3.
        speelAlles(model) { a, b in
            switch Set([a, b]) {
            case [0, 3]: return 3
            case [1, 2]: return 2
            case [2, 3]: return 2
            default: return min(a, b)
            }
        }
        let u = ToernooiUitslag.van(model.toernooi!)
        XCTAssertEqual(u?.volgorde, [2, 3, 0, 1, 4, 5])
    }

    func testToernooiUitslagFinaleEnNiets() {
        let m1 = ToernooiModel(opslag: opslag)
        m1.begin(nieuw(4, na: .finale))
        speelAlles(m1)
        let u1 = ToernooiUitslag.van(m1.toernooi!)!
        XCTAssertEqual(u1.volgorde, [0, 1, 2, 3])
        let m2 = ToernooiModel(opslag: UserDefaults(suiteName: "darts.tests.\(UUID().uuidString)")!)
        m2.begin(nieuw(3, na: .niets))
        speelAlles(m2)
        let u2 = ToernooiUitslag.van(m2.toernooi!)!
        XCTAssertEqual(u2.volgorde, m2.toernooi!.stand.map(\.speler))
    }

    func testToernooiUitslagFinaleWinnaarNietBovenaanPoule() {
        let model = ToernooiModel(opslag: opslag)
        model.begin(nieuw(3, na: .finale))
        // Poule: laagste index wint (stand 0, 1, 2). Finale: 1 wint van 0.
        speelAlles(model) { a, b in
            let finale = model.toernooi?.pouleKlaar == true
            return finale && Set([a, b]) == [0, 1] ? 1 : min(a, b)
        }
        XCTAssertEqual(ToernooiUitslag.van(model.toernooi!)?.volgorde, [1, 0, 2])
    }

    func testUitslagKoppelingStandaardNil() {
        var s = Spel(Instellingen(spelers: ["A", "B"], legsPerSet: 1, sets: 1))
        leg(&s, voor: 0)
        let los = Uitslag.van(s)
        XCTAssertNil(los?.toernooiID)
        XCTAssertNil(los?.toernooiWedstrijd)
        let id = UUID()
        let gekoppeld = Uitslag.van(s, toernooi: id, wedstrijd: 2)
        XCTAssertEqual(gekoppeld?.toernooiID, id)
        XCTAssertEqual(gekoppeld?.toernooiWedstrijd, 2)
    }

    func testOudeOpslagGaatOpenMetToernooiUitslag() throws {
        let map = FileManager.default.temporaryDirectory
            .appendingPathComponent("darts-migratie-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: map, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: map) }
        let url = map.appendingPathComponent("oud.store")
        do {
            let oud = try ModelContainer(for: Uitslag.self, configurations: ModelConfiguration(url: url, cloudKitDatabase: .none))
            var s = Spel(Instellingen(spelers: ["Jan", "Piet"], legsPerSet: 1, sets: 1))
            leg(&s, voor: 0)
            let u = try XCTUnwrap(Uitslag.van(s))
            oud.mainContext.insert(u)
            try oud.mainContext.save()
        }
        let nieuw = try ModelContainer(for: Uitslag.self, ToernooiUitslag.self,
                                       configurations: ModelConfiguration(url: url, cloudKitDatabase: .none))
        let rijen = try nieuw.mainContext.fetch(FetchDescriptor<Uitslag>())
        XCTAssertEqual(rijen.count, 1)
        XCTAssertEqual(rijen.first?.namen, ["Jan", "Piet"])
        XCTAssertNil(rijen.first?.toernooiID)
    }
}
