import XCTest
import SwiftData
@testable import Darts

/// De leider bewaart ook de potjes van andere borden als `Uitslag`.
@MainActor
final class BordenUitslagenTests: XCTestCase {
    private func toernooi() -> Toernooi {
        Toernooi(spelers: ["Jan", "Piet", "Klaas", "Kees"], startScore: 501, pouleBestOf: 1,
                 naPoule: .finale, knockoutBestOf: 1)
    }

    private func gespeeld(_ t: Toernooi, _ id: Int) -> Spel {
        var spel = Spel(t.instellingen(id, beginner: t.wedstrijden[id].a ?? 0))
        while spel.stand.winnaar == nil {
            let s = spel.stand
            _ = try? spel.gooi(s.aanBeurt == 0 ? min(180, s.rest[0]) : 0)
        }
        return spel
    }

    func testBewaartElkGespeeldPotjeEenKeer() throws {
        let container = try Opslag.inGeheugen()
        let context = container.mainContext
        var t = toernooi()
        t.verwerk(0, gespeeld(t, 0))
        t.verwerk(1, gespeeld(t, 1))
        let bewaarder = BordenUitslagBewaarder()
        bewaarder.bewaar(t, in: context)
        bewaarder.bewaar(t, in: context)
        XCTAssertEqual(try context.fetch(FetchDescriptor<Uitslag>()).count, 2)
        // Een nieuw exemplaar (app herstart) vervangt dezelfde rijen in plaats van ze te verdubbelen.
        BordenUitslagBewaarder().bewaar(t, in: context)
        XCTAssertEqual(try context.fetch(FetchDescriptor<Uitslag>()).count, 2)
    }

    func testNieuwePotjesKomenErBijEnHeropendBlijftStaan() throws {
        let container = try Opslag.inGeheugen()
        let context = container.mainContext
        var t = toernooi()
        t.verwerk(0, gespeeld(t, 0))
        let bewaarder = BordenUitslagBewaarder()
        bewaarder.bewaar(t, in: context)
        XCTAssertEqual(try context.fetch(FetchDescriptor<Uitslag>()).count, 1)
        t.verwerk(1, gespeeld(t, 1))
        _ = t.heropen(0)
        bewaarder.bewaar(t, in: context)
        // Potje 0 wordt opnieuw gespeeld: zijn oude rij blijft tot de nieuwe uitslag er is.
        XCTAssertEqual(try context.fetch(FetchDescriptor<Uitslag>()).count, 2)
    }

    /// Een verse bewaarder (app herstart, toernooi stoppen) schrijft niets opnieuw: aantal en datum blijven gelijk.
    func testVerseBewaarderLaatBestaandeRijenStaan() throws {
        let container = try Opslag.inGeheugen()
        let context = container.mainContext
        var t = toernooi()
        t.verwerk(0, gespeeld(t, 0))
        BordenUitslagBewaarder().bewaar(t, in: context)
        let eerste = try context.fetch(FetchDescriptor<Uitslag>())
        XCTAssertEqual(eerste.count, 1)
        let datum = eerste[0].datum
        t.verwerk(1, gespeeld(t, 1))
        BordenUitslagBewaarder().bewaar(t, in: context)
        let rijen = try context.fetch(FetchDescriptor<Uitslag>())
        XCTAssertEqual(rijen.count, 2)
        XCTAssertEqual(rijen.first { $0.toernooiWedstrijd == 0 }?.datum, datum)
    }
}
