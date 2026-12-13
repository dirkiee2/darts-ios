import XCTest
@testable import Darts

final class UitgooiTests: XCTestCase {
    private let geenUitgooi: Set<Int> = [159, 162, 163, 165, 166, 168, 169]

    private func waarde(_ t: String) -> Int {
        if t == "Bull" { return 50 }
        if t.hasPrefix("T") { return 3 * Int(t.dropFirst())! }
        if t.hasPrefix("D") { return 2 * Int(t.dropFirst())! }
        return Int(t)!
    }

    func testElkeRouteKlopt() {
        for rest in 2...170 {
            let route = Uitgooi.route(rest)
            if geenUitgooi.contains(rest) {
                XCTAssertNil(route, "\(rest) is niet uit te gooien")
                XCTAssertFalse(Uitgooi.kanUitgooien(rest))
                continue
            }
            guard let route else { XCTFail("geen route voor \(rest)"); continue }
            XCTAssertTrue((1...3).contains(route.count), "\(rest): \(route)")
            let laatste = route.last!
            XCTAssertTrue(laatste == "Bull" || laatste.hasPrefix("D"), "\(rest) eindigt niet op een dubbel: \(route)")
            XCTAssertEqual(route.map(waarde).reduce(0, +), rest, "\(rest): \(route)")
        }
        XCTAssertNil(Uitgooi.route(1))
        XCTAssertNil(Uitgooi.route(171))
        XCTAssertNil(Uitgooi.route(501))
    }

    func testAdviesNaElkePijl() {
        XCTAssertEqual(Uitgooi.advies(160, over: 3), .finish(["T20", "T20", "D20"]))
        XCTAssertEqual(Uitgooi.advies(100, over: 2), .finish(["T20", "D20"]))
        XCTAssertEqual(Uitgooi.advies(40, over: 1), .finish(["D20"]))
        XCTAssertEqual(Uitgooi.advies(100, over: 1), .klaarzetten(pijl: "T20", laatOver: 40))
        XCTAssertNil(Uitgooi.advies(169, over: 3))
        XCTAssertNil(Uitgooi.advies(40, over: 0))
        for rest in 2...170 {
            for over in 1...3 {
                switch Uitgooi.advies(rest, over: over) {
                case .finish(let route):
                    XCTAssertLessThanOrEqual(route.count, over)
                    XCTAssertEqual(route.map(waarde).reduce(0, +), rest)
                case .klaarzetten(let pijl, let na):
                    XCTAssertGreaterThan(Uitgooi.minstePijlen(rest) ?? 4, over)
                    XCTAssertEqual(rest - waarde(pijl), na)
                    XCTAssertTrue(Uitgooi.kanUitgooien(na))
                case nil:
                    XCTAssertEqual(over, 3)
                    XCTAssertFalse(Uitgooi.kanUitgooien(rest))
                }
            }
        }
    }

    func testVasteVoorbeelden() {
        XCTAssertEqual(Uitgooi.route(170), ["T20", "T20", "Bull"])
        XCTAssertEqual(Uitgooi.route(100), ["T20", "D20"])
        XCTAssertEqual(Uitgooi.route(32), ["D16"])
        XCTAssertEqual(Uitgooi.route(50), ["Bull"])
        XCTAssertEqual(Uitgooi.route(40), ["D20"])
        XCTAssertEqual(Uitgooi.minstePijlen(141), 3)
    }

    func testMogelijkeTotalen() {
        let onmogelijk = (0...180).filter { !Spel.mogelijk($0) }
        XCTAssertEqual(onmogelijk, [163, 166, 169, 172, 173, 175, 176, 178, 179])
    }
}
