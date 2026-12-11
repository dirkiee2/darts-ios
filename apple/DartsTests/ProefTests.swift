import XCTest
@testable import Darts

final class ProefTests: XCTestCase {
    func testVoorbeeldenKloppen() {
        let twee = Proef.spel("twee")!
        XCTAssertEqual(twee.stand.legsTotaal, [1, 0])
        XCTAssertEqual(twee.stand.rest, [80, 160])
        XCTAssertEqual(twee.stand.aanBeurt, 1)
        XCTAssertEqual(Proef.spel("einde")?.stand.winnaar, 0)
        XCTAssertEqual(Proef.spel("een")?.stand.rest, [116])
        XCTAssertNil(Proef.spel("leeg"))
        let u = Proef.uitslagen()
        XCTAssertEqual(u.count, 3)
        XCTAssertEqual(u[1].winnaar, 1)
        XCTAssertEqual(u[1].standTekst, "1–2")
    }
}
