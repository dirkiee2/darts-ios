import XCTest
import SwiftData
@testable import Darts

/// Bewijst dat opslag van eerdere TestFlight-builds open gaat met de opslag van nu (zelfde `Opslag.open` als de app).
@MainActor
final class MigratieTests: XCTestCase {
    private var map: URL!
    private var url: URL!

    override func setUpWithError() throws {
        map = FileManager.default.temporaryDirectory.appendingPathComponent("darts-migratie-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: map, withIntermediateDirectories: true)
        url = map.appendingPathComponent("opslag.store")
    }

    override func tearDown() {
        try? FileManager.default.removeItem(at: map)
    }

    private func maakOud(_ schema: any VersionedSchema.Type, vul: (ModelContext) -> Void) throws {
        let container = try ModelContainer(for: Schema(versionedSchema: schema),
                                           configurations: ModelConfiguration(schema: Schema(versionedSchema: schema), url: url,
                                                                                              cloudKitDatabase: .none))
        vul(container.mainContext)
        try container.mainContext.save()
    }

    func testOpslagVanBuild1GaatOpen() throws {
        let datum = Date(timeIntervalSince1970: 1_700_000_000)
        try maakOud(SchemaV1.self) { context in
            context.insert(SchemaV1.Uitslag(datum: datum, namen: ["Jan", "Piet"], winnaar: 1, sets: [0, 1],
                                            legs: [2, 3], gemiddeldes: [55.5, 61.25], hoogste: [100, 140],
                                            honderdTachtigs: [0, 1], hoogsteUitgooi: [40, 96],
                                            setsNodig: 1, legsPerSet: 3))
            context.insert(SchemaV1.Uitslag(datum: datum.addingTimeInterval(60), namen: ["Klaas"], winnaar: 0,
                                            sets: [1], legs: [1], gemiddeldes: [47], hoogste: [85],
                                            honderdTachtigs: [0], hoogsteUitgooi: [32], setsNodig: 1, legsPerSet: 1))
        }
        let nieuw = try Opslag.open(url: url)
        let rijen = try nieuw.mainContext.fetch(FetchDescriptor<Uitslag>(sortBy: [SortDescriptor(\.datum)]))
        XCTAssertEqual(rijen.count, 2)
        let eerste = try XCTUnwrap(rijen.first)
        XCTAssertEqual(eerste.namen, ["Jan", "Piet"])
        XCTAssertEqual(eerste.winnaar, 1)
        XCTAssertEqual(eerste.gemiddeldes, [55.5, 61.25])
        XCTAssertEqual(eerste.hoogsteUitgooi, [40, 96])
        XCTAssertEqual(eerste.datum, datum)
        // Nieuwe velden: de standaardwaarden.
        XCTAssertEqual(eerste.startScore, 501)
        XCTAssertFalse(eerste.doubleIn)
        XCTAssertEqual(eerste.soort, "x01")
        XCTAssertEqual(eerste.eersteNegen, [])
        XCTAssertEqual(eerste.marksPerRonde, [])
        XCTAssertNil(eerste.bot)
        XCTAssertNil(eerste.toernooiID)
        XCTAssertNil(eerste.toernooiWedstrijd)
        XCTAssertEqual(try nieuw.mainContext.fetch(FetchDescriptor<ToernooiUitslag>()).count, 0)
        XCTAssertEqual(try nieuw.mainContext.fetch(FetchDescriptor<OefenUitslag>()).count, 0)
        // Oude uitslagen laten zich gewoon tonen.
        XCTAssertFalse(CijferRij.rijen(uitslag: eerste).isEmpty)
    }

    func testOpslagVanBuild2GaatOpen() throws {
        let id = UUID()
        let datum = Date(timeIntervalSince1970: 1_750_000_000)
        try maakOud(SchemaV2.self) { context in
            let u = SchemaV2.Uitslag(datum: datum, namen: ["Jan", "Piet"], winnaar: 0, sets: [1, 0], legs: [2, 1],
                                     gemiddeldes: [60.5, 52], hoogste: [140, 100], honderdTachtigs: [1, 0],
                                     hoogsteUitgooi: [80, 0], setsNodig: 1, legsPerSet: 2)
            u.startScore = 301
            u.doubleIn = true
            u.eersteNegen = [70.5, 61]
            u.honderdPlus = [2, 1]
            u.besteLeg = [15, 0]
            u.uitgooiKansen = [3, 1]
            u.uitgooiBenut = [2, 0]
            u.toernooiID = id
            u.toernooiWedstrijd = 4
            context.insert(u)
            context.insert(SchemaV2.ToernooiUitslag(id: id, datum: datum, namen: ["Jan", "Piet", "Klaas"],
                                                    volgorde: [1, 0, 2], startScore: 301))
        }
        let nieuw = try Opslag.open(url: url)
        let rijen = try nieuw.mainContext.fetch(FetchDescriptor<Uitslag>())
        XCTAssertEqual(rijen.count, 1)
        let u = try XCTUnwrap(rijen.first)
        XCTAssertEqual(u.namen, ["Jan", "Piet"])
        XCTAssertEqual(u.startScore, 301)
        XCTAssertTrue(u.doubleIn)
        XCTAssertEqual(u.eersteNegen, [70.5, 61])
        XCTAssertEqual(u.honderdPlus, [2, 1])
        XCTAssertEqual(u.besteLeg, [15, 0])
        XCTAssertEqual(u.uitgooiKansen, [3, 1])
        XCTAssertEqual(u.toernooiID, id)
        XCTAssertEqual(u.toernooiWedstrijd, 4)
        // Nieuwe velden: de standaardwaarden.
        XCTAssertEqual(u.soort, "x01")
        XCTAssertEqual(u.marksPerRonde, [])
        XCTAssertNil(u.bot)
        let toernooien = try nieuw.mainContext.fetch(FetchDescriptor<ToernooiUitslag>())
        XCTAssertEqual(toernooien.count, 1)
        XCTAssertEqual(toernooien.first?.id, id)
        XCTAssertEqual(toernooien.first?.volgorde, [1, 0, 2])
        XCTAssertEqual(toernooien.first?.naPoule, "finale")
        XCTAssertEqual(try nieuw.mainContext.fetch(FetchDescriptor<OefenUitslag>()).count, 0)
    }

    func testNaMigratieKanNieuwWerkBewaardWorden() throws {
        try maakOud(SchemaV1.self) { context in
            context.insert(SchemaV1.Uitslag(datum: .now, namen: ["Jan"], winnaar: 0, sets: [1], legs: [1],
                                            gemiddeldes: [50], hoogste: [60], honderdTachtigs: [0],
                                            hoogsteUitgooi: [20], setsNodig: 1, legsPerSet: 1))
        }
        do {
            let nieuw = try Opslag.open(url: url)
            nieuw.mainContext.insert(OefenUitslag(naam: "Piet", soort: OefenSoort.bobs27.rawValue, score: 100))
            try nieuw.mainContext.save()
        }
        let weer = try Opslag.open(url: url)
        XCTAssertEqual(try weer.mainContext.fetch(FetchDescriptor<Uitslag>()).count, 1)
        XCTAssertEqual(try weer.mainContext.fetch(FetchDescriptor<OefenUitslag>()).count, 1)
    }
}
