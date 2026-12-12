import XCTest
@testable import Darts

final class ProefTests: XCTestCase {
    func testProefDoubleInPietIsNogNietIn() {
        let s = Proef.spel("doublein")
        XCTAssertEqual(s?.stand.isIn, [true, false])
        XCTAssertEqual(s?.stand.aanBeurt, 1)
    }

    func testVoorbeeldenKloppen() {
        let twee = Proef.spel("twee")!
        XCTAssertEqual(twee.stand.legsTotaal, [1, 0])
        XCTAssertEqual(twee.stand.rest, [80, 160])
        XCTAssertEqual(twee.stand.aanBeurt, 1)
        XCTAssertEqual(Proef.spel("einde")?.stand.winnaar, 0)
        XCTAssertEqual(Proef.spel("een")?.stand.rest, [116])
        XCTAssertNil(Proef.spel("leeg"))
        let u = Proef.uitslagen()
        XCTAssertEqual(u.count, 9)
        XCTAssertEqual(u[1].winnaar, 1)
        XCTAssertEqual(u[1].standTekst, "1–2")
        XCTAssertEqual(u[3].standTekst, "1–0–0–0")
        XCTAssertEqual(u[3].startScore, 301)
        let vier = Proef.spel("vier")
        XCTAssertEqual(vier?.aantal, 4)
        XCTAssertEqual(vier?.stand.aanBeurt, 2)
    }

    func testToernooiVoorbeelden() {
        let bezig = Proef.toernooi("toernooi")!
        XCTAssertEqual(bezig.spelers.count, 6)
        XCTAssertEqual(bezig.wedstrijden.filter { $0.fase == .poule && $0.gespeeld }.count, 9)
        XCTAssertFalse(bezig.klaar)
        XCTAssertNotNil(bezig.volgende)
        let klaar = Proef.toernooi("toernooiklaar")!
        XCTAssertTrue(klaar.klaar)
        XCTAssertEqual(ToernooiUitslag.van(klaar)?.volgorde.count, 6)
        XCTAssertNil(Proef.toernooi("leeg"))
    }
}
