import XCTest
import SwiftData
@testable import Darts

final class OefenUitslagTests: XCTestCase {
    private func rij(_ soort: OefenSoort, _ naam: String, _ score: Int, dag: Double = 1,
                     bereik: UitgooiBereik? = nil) -> OefenUitslag {
        OefenUitslag(datum: Date(timeIntervalSince1970: dag * 86_400), naam: naam, soort: soort.rawValue,
                     score: score, bereik: bereik?.rawValue)
    }

    func testBesteHogerIsBeter() {
        let lijst = [rij(.shanghai, "Jan", 120), rij(.shanghai, "Jan", 180), rij(.shanghai, "jan ", 90),
                     rij(.shanghai, "Piet", 400), rij(.halveIt, "Jan", 999)]
        XCTAssertEqual(OefenUitslag.beste(.shanghai, naam: "Jan", in: lijst), 180)
        XCTAssertEqual(OefenUitslag.beste(.shanghai, naam: "Piet", in: lijst), 400)
        XCTAssertNil(OefenUitslag.beste(.bobs27, naam: "Jan", in: lijst))
        XCTAssertNil(OefenUitslag.beste(.shanghai, naam: "Klaas", in: lijst))
    }

    func testBesteRondDeKlokMinder() {
        let lijst = [rij(.rondDeKlok, "Jan", 61), rij(.rondDeKlok, "Jan", 48), rij(.rondDeKlok, "Jan", 75)]
        XCTAssertEqual(OefenUitslag.beste(.rondDeKlok, naam: "Jan", in: lijst), 48)
        XCTAssertTrue(OefenUitslag.verbetert(.rondDeKlok, score: 47, beste: 48))
        XCTAssertFalse(OefenUitslag.verbetert(.rondDeKlok, score: 48, beste: 48))
        XCTAssertTrue(OefenUitslag.verbetert(.bobs27, score: 300, beste: 200))
        XCTAssertFalse(OefenUitslag.verbetert(.bobs27, score: 200, beste: 200))
        XCTAssertFalse(OefenUitslag.verbetert(.bobs27, score: 200, beste: nil))
    }

    func testStatistiekOefenen() {
        let lijst = [rij(.shanghai, "Jan", 120), rij(.shanghai, "Jan", 180), rij(.rondDeKlok, "Jan", 70),
                     rij(.rondDeKlok, "JAN", 55), rij(.bobs27, "Piet", 300)]
        let jan = Statistiek.oefenen("Jan", lijst)
        XCTAssertEqual(jan.map(\.soort), [.rondDeKlok, .shanghai])
        XCTAssertEqual(jan[0].beste, 55)
        XCTAssertEqual(jan[0].aantal, 2)
        XCTAssertEqual(jan[1].beste, 180)
        XCTAssertEqual(jan[1].aantal, 2)
        XCTAssertTrue(Statistiek.oefenen("Klaas", lijst).isEmpty)
    }

    func testNamenMetOefenen() {
        let lijst = [rij(.shanghai, "Jan", 120), rij(.shanghai, "Klaas", 100, dag: 3)]
        XCTAssertEqual(Statistiek.namen([], oefenen: lijst), ["Klaas", "Jan"])
    }

    // MARK: Bewaren

    @MainActor
    private func context() throws -> ModelContext {
        let container = try ModelContainer(for: OefenUitslag.self,
                                           configurations: ModelConfiguration(isStoredInMemoryOnly: true, cloudKitDatabase: .none))
        return ModelContext(container)
    }

    @MainActor
    func testBewaartPreciesEenKeer() throws {
        let ctx = try context()
        let m = OefenModel(soort: .rondDeKlok, naam: "Jan", bereik: .midden, eerder: nil)
        XCTAssertFalse(m.bewaar(in: ctx), "nog niet klaar")
        for _ in 0..<21 { m.rondDeKlok(raak: true) }
        XCTAssertTrue(m.klaar)
        XCTAssertTrue(m.bewaar(in: ctx))
        XCTAssertFalse(m.bewaar(in: ctx))
        XCTAssertEqual(try ctx.fetch(FetchDescriptor<OefenUitslag>()).count, 1)
        XCTAssertEqual(try ctx.fetch(FetchDescriptor<OefenUitslag>()).first?.score, 21)
    }

    @MainActor
    func testRecordAlleenBijStrikteVerbetering() {
        func klaarMetPijlen(_ extra: Int, eerder: Int?) -> OefenModel {
            let m = OefenModel(soort: .rondDeKlok, naam: "Jan", bereik: .midden, eerder: eerder)
            for _ in 0..<extra { m.rondDeKlok(raak: false) }
            for _ in 0..<21 { m.rondDeKlok(raak: true) }
            return m
        }
        XCTAssertFalse(klaarMetPijlen(0, eerder: nil).isRecord, "eerste keer is geen record")
        XCTAssertTrue(klaarMetPijlen(0, eerder: 30).isRecord)
        XCTAssertFalse(klaarMetPijlen(9, eerder: 30).isRecord, "gelijk is geen record")
        XCTAssertFalse(klaarMetPijlen(10, eerder: 30).isRecord)
    }

    @MainActor
    func testNogEenKeerHoudtBesteBij() {
        let m = OefenModel(soort: .rondDeKlok, naam: "Jan", bereik: .midden, eerder: 40)
        for _ in 0..<21 { m.rondDeKlok(raak: true) }
        let volgende = m.opnieuw()
        XCTAssertEqual(volgende.eerder, 21)
        XCTAssertEqual(volgende.naam, "Jan")
        XCTAssertFalse(volgende.klaar)
    }

    @MainActor
    func testHalveItOnmogelijkGeeftFout() {
        let m = OefenModel(soort: .halveIt, naam: "Jan", bereik: .midden, eerder: nil)
        m.tik(7)
        m.bevestig()
        XCTAssertEqual(m.fouten, 1)
        XCTAssertEqual(m.invoer, "7")
        m.wis()
        m.bevestig()
        XCTAssertEqual(m.score, 20, "leeg telt als 0: score halveert")
        XCTAssertEqual(m.fouten, 1)
    }

    func testBesteUitgooiPerBereik() {
        let lijst = [rij(.uitgooi, "Jan", 9, bereik: .laag), rij(.uitgooi, "Jan", 4, bereik: .hoog),
                     rij(.uitgooi, "Jan", 6, dag: 5, bereik: .hoog)]
        XCTAssertEqual(OefenUitslag.beste(.uitgooi, naam: "Jan", bereik: .laag, in: lijst), 9)
        XCTAssertEqual(OefenUitslag.beste(.uitgooi, naam: "Jan", bereik: .hoog, in: lijst), 6)
        XCTAssertNil(OefenUitslag.beste(.uitgooi, naam: "Jan", bereik: .midden, in: lijst))
        XCTAssertEqual(OefenUitslag.laatsteBereik(naam: "jan", in: lijst), .hoog)
        XCTAssertNil(OefenUitslag.laatsteBereik(naam: "Piet", in: lijst))
    }

    func testStatistiekUitgooiPerBereik() {
        let lijst = [rij(.uitgooi, "Jan", 9, bereik: .laag), rij(.uitgooi, "Jan", 7, bereik: .laag),
                     rij(.uitgooi, "Jan", 4, bereik: .hoog), rij(.shanghai, "Jan", 100)]
        let jan = Statistiek.oefenen("Jan", lijst)
        XCTAssertEqual(jan.map(\.soort), [.uitgooi, .uitgooi, .shanghai])
        XCTAssertEqual(jan.map(\.bereik), [.laag, .hoog, nil])
        XCTAssertEqual(jan[0].beste, 9)
        XCTAssertEqual(jan[0].aantal, 2)
        XCTAssertEqual(jan[1].beste, 4)
    }

    @MainActor
    func testUitgooiBewaartBereik() throws {
        let ctx = try context()
        let m = OefenModel(soort: .uitgooi, naam: "Jan", bereik: .hoog, eerder: nil)
        for _ in 0..<10 { m.uitgooi(gelukt: true) }
        XCTAssertTrue(m.bewaar(in: ctx))
        XCTAssertEqual(try ctx.fetch(FetchDescriptor<OefenUitslag>()).first?.bereik, "hoog")
    }

    @MainActor
    func testOngedaanNaAfloopBewaartNiets() throws {
        let ctx = try context()
        let m = OefenModel(soort: .rondDeKlok, naam: "Jan", bereik: .midden, eerder: nil)
        for _ in 0..<21 { m.rondDeKlok(raak: true) }
        XCTAssertTrue(m.klaar)
        m.ongedaan()
        XCTAssertFalse(m.klaar)
        XCTAssertEqual(try ctx.fetch(FetchDescriptor<OefenUitslag>()).count, 0)
        XCTAssertFalse(m.bewaar(in: ctx), "nog niet klaar")
        m.rondDeKlok(raak: true)
        XCTAssertTrue(m.bewaar(in: ctx))
        XCTAssertFalse(m.bewaar(in: ctx))
        XCTAssertEqual(try ctx.fetch(FetchDescriptor<OefenUitslag>()).count, 1)
    }

    @MainActor
    func testFeestPerScoreEenKeer() {
        let m = OefenModel(soort: .rondDeKlok, naam: "Jan", bereik: .midden, eerder: 50)
        for _ in 0..<21 { m.rondDeKlok(raak: true) }
        XCTAssertTrue(m.moetFeesten())
        XCTAssertFalse(m.moetFeesten())
        m.ongedaan()
        m.rondDeKlok(raak: true)
        XCTAssertFalse(m.moetFeesten(), "dezelfde score: geen tweede feest")
    }
}
