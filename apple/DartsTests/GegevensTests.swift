import XCTest
import SwiftData
@testable import Darts

@MainActor
final class GegevensTests: XCTestCase {
    private var opslag: UserDefaults!
    private var container: ModelContainer!

    override func setUpWithError() throws {
        opslag = UserDefaults(suiteName: "darts.tests.\(UUID().uuidString)")
        container = try Opslag.inGeheugen()
    }

    private var context: ModelContext { container.mainContext }

    private func aantal<T: PersistentModel>(_ type: T.Type) throws -> Int {
        try context.fetchCount(FetchDescriptor<T>())
    }

    private func vul() throws -> (UUID) {
        let id = UUID()
        let u = Proef.uitslagen()[0]
        u.eersteNegen = [88.5, 70]
        u.honderdPlus = [3, 1]
        u.besteLeg = [15, 0]
        u.uitgooiKansen = [4, 2]
        u.uitgooiBenut = [2, 0]
        u.bot = 4
        let toernooipotje = Proef.uitslagen()[1]
        toernooipotje.toernooiID = id
        toernooipotje.toernooiWedstrijd = 2
        let t = ToernooiUitslag(id: id, datum: .now, namen: ["Jan", "Piet"], volgorde: [1, 0], startScore: 301,
                                pouleBestOf: 5, naPoule: "niets", knockoutBestOf: 7, aantalWedstrijden: 1)
        let o = OefenUitslag(datum: .now, naam: "Jan", soort: "uitgooi", score: 7, bereik: "klein")
        context.insert(u)
        context.insert(toernooipotje)
        context.insert(t)
        context.insert(o)
        try context.save()
        return id
    }

    func testOmzettenHeenEnWeerBehoudtAlleVelden() throws {
        _ = try vul()
        for u in try context.fetch(FetchDescriptor<Uitslag>()) {
            XCTAssertEqual(UitslagGegevens(Uitslag(UitslagGegevens(u))), UitslagGegevens(u))
        }
        for t in try context.fetch(FetchDescriptor<ToernooiUitslag>()) {
            XCTAssertEqual(ToernooiGegevens(ToernooiUitslag(ToernooiGegevens(t))), ToernooiGegevens(t))
        }
        for o in try context.fetch(FetchDescriptor<OefenUitslag>()) {
            XCTAssertEqual(OefenGegevens(OefenUitslag(OefenGegevens(o))), OefenGegevens(o))
        }
    }

    func testBackupBevatAllesEnHetToestelBlijftGelijk() throws {
        _ = try vul()
        let b = try Gegevens.backup(context: context, opslag: opslag)
        XCTAssertEqual(b.uitslagen.count, 2)
        XCTAssertEqual(b.toernooien.count, 1)
        XCTAssertEqual(b.oefeningen.count, 1)
        XCTAssertEqual(Gegevens.toestel(opslag), b.toestel)
        XCTAssertEqual(Gegevens.toestel(opslag), Gegevens.toestel(opslag))
    }

    func testImporterenInLegeOpslagEnTweedeKeerNietsDubbel() throws {
        _ = try vul()
        let data = try BackupCodec.codeer(Gegevens.backup(context: context, opslag: opslag))
        let nieuw = try Opslag.inGeheugen()
        let andereOpslag = UserDefaults(suiteName: "darts.tests.\(UUID().uuidString)")!
        let eerst = Gegevens.importeer(data, context: nieuw.mainContext, opslag: andereOpslag)
        XCTAssertEqual(eerst, "2 potjes, 1 toernooi en 1 oefening toegevoegd.")
        let tweede = Gegevens.importeer(data, context: nieuw.mainContext, opslag: andereOpslag)
        XCTAssertEqual(tweede, "Alles uit dit bestand stond er al.")
        XCTAssertEqual(try nieuw.mainContext.fetchCount(FetchDescriptor<Uitslag>()), 2)
        XCTAssertEqual(try nieuw.mainContext.fetchCount(FetchDescriptor<ToernooiUitslag>()), 1)
        XCTAssertEqual(try nieuw.mainContext.fetchCount(FetchDescriptor<OefenUitslag>()), 1)
    }

    func testMeldingMetAlAanwezig() {
        var s = Samenvoeging()
        s.nieuweUitslagen = Array(Proef.uitslagen().prefix(1)).map { UitslagGegevens($0) }
        s.alAanwezig = 12
        XCTAssertEqual(Gegevens.melding(s), "1 potje toegevoegd; 12 stonden er al.")
        s.alAanwezig = 1
        XCTAssertEqual(Gegevens.melding(s), "1 potje toegevoegd; 1 stond er al.")
    }

    func testKapotOfVreemdBestandLaatAllesStaan() throws {
        _ = try vul()
        let voor = try Gegevens.backup(context: context, opslag: opslag)
        XCTAssertEqual(Gegevens.importeer(Data("geen json".utf8), context: context, opslag: opslag),
                       "Dit bestand is geen back-up van Darts.")
        XCTAssertEqual(Gegevens.importeer(Data("{\"versie\":1}".utf8), context: context, opslag: opslag),
                       "Dit bestand is geen back-up van Darts.")
        var nieuwer = voor
        nieuwer.versie = 2
        let data = try BackupCodec.codeer(nieuwer)
        XCTAssertEqual(Gegevens.importeer(data, context: context, opslag: opslag),
                       "Deze back-up komt uit een nieuwere versie van Darts.")
        XCTAssertEqual(try aantal(Uitslag.self), 2)
        XCTAssertEqual(try aantal(ToernooiUitslag.self), 1)
        XCTAssertEqual(try aantal(OefenUitslag.self), 1)
    }

    func testVerwijderenLegtSleutelVastEnTerugzettenVergeetHem() throws {
        _ = try vul()
        let voorBackup = try BackupCodec.codeer(Gegevens.backup(context: context, opslag: opslag))
        let u = try context.fetch(FetchDescriptor<Uitslag>()).first { $0.toernooiID == nil }!
        let sleutel = UitslagGegevens(u).sleutel
        try UitslagItem.potje(u).verwijder(in: context, opslag: opslag)
        XCTAssertEqual(Verwijderd.lijst(opslag).map(\.sleutel), [sleutel])
        XCTAssertEqual(try aantal(Uitslag.self), 1)
        let tekst = Gegevens.importeer(voorBackup, context: context, opslag: opslag)
        XCTAssertEqual(tekst, "1 potje toegevoegd; 3 stonden er al.")
        XCTAssertEqual(try aantal(Uitslag.self), 2)
        XCTAssertTrue(Verwijderd.lijst(opslag).isEmpty)
        XCTAssertEqual(Verwijderd.teruggezet(opslag).map(\.sleutel), [sleutel])
    }

    func testToernooiVerwijderenLegtOokAllePotjesVast() throws {
        let t = ToernooiUitslag(id: UUID(), datum: .now, namen: ["Jan", "Piet"], volgorde: [0, 1], startScore: 501)
        context.insert(t)
        let oud = Proef.uitslagen()[0]   // oud toernooipotje zonder wedstrijdnummer
        oud.toernooiID = t.id
        let nieuw = Proef.uitslagen()[1]
        nieuw.toernooiID = t.id
        nieuw.toernooiWedstrijd = 1
        let los = Proef.uitslagen()[2]
        [oud, nieuw, los].forEach { context.insert($0) }
        try context.save()
        let verwacht = Set(["T|\(t.id.uuidString)", UitslagGegevens(oud).sleutel, UitslagGegevens(nieuw).sleutel])
        let sleutels = try UitslagItem.toernooi(t).verwijderSleutels(in: context)
        XCTAssertEqual(Set(sleutels), verwacht)
        try UitslagItem.toernooi(t).verwijder(in: context, opslag: opslag)
        XCTAssertEqual(Set(Verwijderd.lijst(opslag).map(\.sleutel)), verwacht)
        XCTAssertEqual(try aantal(Uitslag.self), 1)
        XCTAssertEqual(try aantal(ToernooiUitslag.self), 0)
    }

    func testPasToeVervangtToernooipotjeEnVerwijdertWeg() throws {
        let id = UUID()
        let oud = Proef.uitslagen()[0]
        oud.toernooiID = id
        oud.toernooiWedstrijd = 0
        let weg = Proef.uitslagen()[1]
        context.insert(oud)
        context.insert(weg)
        try context.save()
        let vervanger = UitslagGegevens(oud)
        var nieuwer = vervanger
        nieuwer.datum = oud.datum.addingTimeInterval(60)
        nieuwer.winnaar = 1
        var s = Samenvoeging()
        s.vervangUitslagen = [nieuwer]
        s.weg = [UitslagGegevens(weg).sleutel]
        let teken = Verwijdering(sleutel: "p|x", datum: .now)
        s.nieuweVerwijderingen = [teken]
        try Gegevens.pasToe(s, context: context, opslag: opslag)
        let rijen = try context.fetch(FetchDescriptor<Uitslag>())
        XCTAssertEqual(rijen.count, 1)
        XCTAssertEqual(rijen[0].winnaar, 1)
        XCTAssertEqual(Verwijderd.lijst(opslag).map(\.sleutel), ["p|x"])
    }

    func testDezelfdeSamenvoegingTweeKeerGeeftGeenDubbelen() throws {
        let u = UitslagGegevens(Proef.uitslagen()[0])
        let t = ToernooiGegevens(ToernooiUitslag(id: UUID(), datum: .now, namen: ["Jan", "Piet"], volgorde: [0, 1],
                                                 startScore: 301, pouleBestOf: 3, naPoule: "niets",
                                                 knockoutBestOf: 3, aantalWedstrijden: 1))
        let o = OefenGegevens(OefenUitslag(datum: .now, naam: "Jan", soort: "uitgooi", score: 7, bereik: "klein"))
        var s = Samenvoeging()
        s.nieuweUitslagen = [u]
        s.nieuweToernooien = [t]
        s.nieuweOefeningen = [o]
        try Gegevens.pasToe(s, context: context, opslag: opslag)
        try Gegevens.pasToe(s, context: context, opslag: opslag)
        XCTAssertEqual(try aantal(Uitslag.self), 1)
        XCTAssertEqual(try aantal(ToernooiUitslag.self), 1)
        XCTAssertEqual(try aantal(OefenUitslag.self), 1)
    }

    func testToestelIdBlijftTenzijApparaatVerandert() {
        let a = Gegevens.toestel(opslag, apparaat: "A")
        XCTAssertEqual(Gegevens.toestel(opslag, apparaat: "A"), a)
        // Zonder apparaat-id (geen UIKit) verandert er niets.
        XCTAssertEqual(Gegevens.toestel(opslag, apparaat: nil), a)
        // Een telefoon die het id uit een back-up kreeg maar een ander apparaat-id heeft, krijgt een nieuw id.
        let b = Gegevens.toestel(opslag, apparaat: "B")
        XCTAssertNotEqual(b, a)
        XCTAssertEqual(Gegevens.toestel(opslag, apparaat: "B"), b)
    }

    func testToestelIdBlijftBijEersteKeerApparaatOpslaan() {
        let eerst = Gegevens.toestel(opslag, apparaat: nil)
        XCTAssertEqual(Gegevens.toestel(opslag, apparaat: "A"), eerst)
        XCTAssertEqual(Gegevens.toestel(opslag, apparaat: "A"), eerst)
    }

    func testTweeKeerBackupCodeertGelijkZonderTijd() throws {
        _ = try vul()
        context.insert(Proef.uitslagen()[2])
        try context.save()
        var a = try Gegevens.backup(context: context, opslag: opslag)
        var b = try Gegevens.backup(context: context, opslag: opslag)
        a.gemaakt = Date(timeIntervalSince1970: 0)
        b.gemaakt = Date(timeIntervalSince1970: 0)
        XCTAssertEqual(try BackupCodec.codeer(a), try BackupCodec.codeer(b))
    }

    func testKapotteRijBlijftUitDeBackup() throws {
        let goed = Proef.uitslagen()[0]
        let kapot = Proef.uitslagen()[1]
        kapot.winnaar = 9
        context.insert(goed)
        context.insert(kapot)
        try context.save()
        let data = try BackupCodec.codeer(try Gegevens.backup(context: context, opslag: opslag))
        XCTAssertEqual(try BackupCodec.decodeer(data).uitslagen, [UitslagGegevens(goed)])
        // De rij zelf blijft gewoon staan.
        XCTAssertEqual(try aantal(Uitslag.self), 2)
    }
}
