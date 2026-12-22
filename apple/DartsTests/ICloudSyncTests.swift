import XCTest
import SwiftData
@testable import Darts

/// Alleen op GitHub (SwiftData): de iCloud-map is hier een tijdelijke map.
@MainActor
final class ICloudSyncTests: XCTestCase {
    private var opslag: UserDefaults!
    private var container: ModelContainer!
    private var map: URL!

    override func setUpWithError() throws {
        opslag = UserDefaults(suiteName: "darts.tests.\(UUID().uuidString)")
        container = try Opslag.inGeheugen()
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("icloud-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        map = url
        addTeardownBlock { try? FileManager.default.removeItem(at: url) }
    }

    private var context: ModelContext { container.mainContext }

    private func maakSync(actief: Bool = true) -> ICloudSync {
        let url: URL = map
        let sync = ICloudSync(opslag: opslag, actief: actief, map: { url })
        sync.koppel(context: context)
        return sync
    }

    private func aantalUitslagen() throws -> Int {
        try context.fetchCount(FetchDescriptor<Uitslag>())
    }

    /// Schrijft het bestand van een ander toestel met de gegeven uitslagen.
    @discardableResult
    private func schrijfAnder(_ uitslagen: [Uitslag], naam: String? = nil) throws -> URL {
        let toestel = UUID()
        let backup = Backup(versie: Backup.huidigeVersie, gemaakt: .now, toestel: toestel,
                            uitslagen: uitslagen.map { UitslagGegevens($0) }, toernooien: [], oefeningen: [],
                            verwijderd: [])
        let url = map.appendingPathComponent(naam ?? ICloudBestanden.bestandsnaam(toestel))
        try BackupCodec.codeer(backup).write(to: url)
        return url
    }

    private func gelezenEigen() throws -> Backup {
        let eigen = map.appendingPathComponent(ICloudBestanden.bestandsnaam(Gegevens.toestel(opslag)))
        return try BackupCodec.decodeer(Data(contentsOf: eigen))
    }

    func testBestandenVanAnderenWordenSamengevoegd() async throws {
        let proef = Proef.uitslagen()
        try schrijfAnder([proef[0]])
        try schrijfAnder([proef[1]])
        let sync = maakSync()
        await sync.synchroniseerNu()
        XCTAssertEqual(try aantalUitslagen(), 2)
        guard case .bijgewerkt = sync.status else { return XCTFail("status \(sync.status)") }
    }

    func testTweeKeerSynchroniserenGeeftGeenDubbelen() async throws {
        let proef = Proef.uitslagen()
        try schrijfAnder([proef[0], proef[1]])
        let sync = maakSync()
        await sync.synchroniseerNu()
        await sync.synchroniseerNu()
        XCTAssertEqual(try aantalUitslagen(), 2)
        XCTAssertEqual(try gelezenEigen().uitslagen.count, 2)
    }

    func testEigenBestandWordtOvergeslagenEnGeschreven() async throws {
        let proef = Proef.uitslagen()
        // Een bestand met de naam van dit toestel telt niet mee als invoer.
        let eigenNaam = ICloudBestanden.bestandsnaam(Gegevens.toestel(opslag))
        try schrijfAnder([proef[0]], naam: eigenNaam)
        let sync = maakSync()
        await sync.synchroniseerNu()
        XCTAssertEqual(try aantalUitslagen(), 0)
        // En het is opnieuw geschreven met de eigen gegevens (nu leeg).
        XCTAssertEqual(try gelezenEigen().uitslagen.count, 0)
    }

    func testEigenGegevensKomenInEigenBestand() async throws {
        context.insert(Proef.uitslagen()[0])
        try context.save()
        await maakSync().synchroniseerNu()
        XCTAssertEqual(try gelezenEigen().uitslagen.count, 1)
    }

    func testKapotBestandWordtOvergeslagen() async throws {
        try Data("geen json".utf8).write(to: map.appendingPathComponent("darts-kapot.json"))
        try schrijfAnder([Proef.uitslagen()[0]])
        let sync = maakSync()
        await sync.synchroniseerNu()
        XCTAssertEqual(try aantalUitslagen(), 1)
        guard case .bijgewerkt = sync.status else { return XCTFail("status \(sync.status)") }
    }

    func testNietActiefDoetNiets() async throws {
        try schrijfAnder([Proef.uitslagen()[0]])
        let sync = maakSync(actief: false)
        await sync.synchroniseerNu()
        XCTAssertEqual(try aantalUitslagen(), 0)
        XCTAssertEqual(sync.status, .nietIngelogd)
        let namen = try FileManager.default.contentsOfDirectory(atPath: map.path)
        XCTAssertEqual(namen.count, 1)
    }

    func testSchakelaarStaatStandaardAanEnWordtOnthouden() {
        let sync = maakSync()
        XCTAssertTrue(sync.aan)
        sync.zetAan(false)
        XCTAssertEqual(sync.status, .uit)
        XCTAssertFalse(maakSync().aan)
    }

    func testUitDoetNietsBijSynchroniseren() async throws {
        try schrijfAnder([Proef.uitslagen()[0]])
        let sync = maakSync()
        sync.zetAan(false)
        await sync.synchroniseerNu()
        XCTAssertEqual(try aantalUitslagen(), 0)
    }

    func testMapNietBereikbaar() async {
        let sync = ICloudSync(opslag: opslag, actief: true, map: { nil })
        sync.koppel(context: context)
        await sync.synchroniseerNu()
        XCTAssertEqual(sync.status, .nietBereikbaar)
    }

    func testKapotteRijWordtOvergeslagenNietHetHeleBestand() async throws {
        let proef = Proef.uitslagen()
        let goed = UitslagGegevens(proef[0])
        proef[1].winnaar = 9
        try schrijfAnder([proef[0], proef[1]])
        let sync = maakSync()
        await sync.synchroniseerNu()
        XCTAssertEqual(try context.fetch(FetchDescriptor<Uitslag>()).map { UitslagGegevens($0) }, [goed])
    }

    func testNietTeLezenOpslagSchrijftNiets() async throws {
        struct Kapot: Error {}
        let echt = Gegevens.leesUitslagen
        defer { Gegevens.leesUitslagen = echt }
        Gegevens.leesUitslagen = { _ in throw Kapot() }
        let sync = maakSync()
        await sync.synchroniseerNu()
        XCTAssertEqual(sync.status, .nietGelezen)
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: map.path), [])
    }
}
