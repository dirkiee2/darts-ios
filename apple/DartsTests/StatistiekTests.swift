import XCTest
@testable import Darts

final class StatistiekTests: XCTestCase {
    private func uitslag(_ namen: [String], dag: Double, winnaar: Int = 0, gem: [Double],
                         tachtig: [Int] = [0, 0], uit: [Int] = [0, 0], leg: [Int] = [],
                         kansen: [Int] = [], benut: [Int] = [], start: Int = 501) -> Uitslag {
        let n = namen.count
        let u = Uitslag(datum: Date(timeIntervalSince1970: dag * 86_400), namen: namen, winnaar: winnaar,
                        sets: Array(repeating: 0, count: n), legs: Array(repeating: 0, count: n),
                        gemiddeldes: gem, hoogste: Array(repeating: 100, count: n),
                        honderdTachtigs: Array(tachtig.prefix(n)), hoogsteUitgooi: Array(uit.prefix(n)),
                        setsNodig: 1, legsPerSet: 1)
        u.besteLeg = leg
        u.startScore = start
        u.uitgooiKansen = kansen
        u.uitgooiBenut = benut
        return u
    }

    func testNamenHoofdletterOngevoelig() {
        let a = uitslag(["Jan", "Piet"], dag: 1, gem: [50, 40])
        let b = uitslag(["jan ", "Klaas"], dag: 2, gem: [50, 40])
        let namen = Statistiek.namen([a, b])
        XCTAssertEqual(namen.first, "jan")
        XCTAssertEqual(namen.count, 3)
        XCTAssertEqual(namen.filter { $0.lowercased() == "jan" }.count, 1)
    }

    func testSpelerTotalen() {
        let a = uitslag(["Jan", "Piet"], dag: 1, winnaar: 0, gem: [50, 40], tachtig: [1, 0], uit: [81, 0],
                        leg: [15, 0], kansen: [4, 2], benut: [1, 0])
        let b = uitslag(["Piet", "jan"], dag: 2, winnaar: 1, gem: [30, 60], tachtig: [0, 2], uit: [0, 100],
                        leg: [0, 12], kansen: [1, 3], benut: [0, 1])
        let c = uitslag(["Jan"], dag: 3, winnaar: 0, gem: [70], tachtig: [3], uit: [121])
        // Een 301-potje met een kortere leg telt niet mee voor "Beste leg".
        let d = uitslag(["Jan"], dag: 4, winnaar: 0, gem: [80], tachtig: [0], leg: [6], start: 301)
        let s = Statistiek.speler("Jan", [a, b, c, d])
        XCTAssertEqual(s.potjes, 4)
        XCTAssertEqual(s.gewonnen, 4)
        XCTAssertEqual(s.gemiddelde, 65, accuracy: 0.001)
        XCTAssertEqual(s.besteGemiddelde, 80, accuracy: 0.001)
        XCTAssertEqual(s.honderdTachtigs, 6)
        XCTAssertEqual(s.hoogsteUitgooi, 121)
        XCTAssertEqual(s.besteLeg, 12)
        XCTAssertEqual(try XCTUnwrap(s.uitgooiPercentage), 200.0 / 7.0, accuracy: 0.001)
        XCTAssertEqual(s.eersteNegen, 0)
        let p = Statistiek.speler("Piet", [a, b, c])
        XCTAssertEqual(p.gewonnen, 0)
        XCTAssertNil(p.besteLeg)
        XCTAssertNil(Statistiek.speler("Klaas", [a]).uitgooiPercentage)
    }

    func testVormVergelijktAlleenDeLaatsteTweeReeksenVanTien() throws {
        let lijst = (1...25).map { uitslag(["Jan"], dag: Double($0), gem: [Double($0)]) }
        XCTAssertNil(Statistiek.speler("Jan", Array(lijst.prefix(19))).vormverschil)
        let cijfers = Statistiek.speler("Jan", lijst.shuffled())
        XCTAssertEqual(try XCTUnwrap(cijfers.vormverschil), 10, accuracy: 0.001)
    }

    func testVerloopOudNaarNieuw() {
        let lijst = (1...35).map { uitslag(["Jan"], dag: Double($0), gem: [Double($0)]) }
        let s = Statistiek.speler("Jan", lijst.shuffled())
        XCTAssertEqual(s.verloop.count, 30)
        XCTAssertEqual(s.verloop.first?.gemiddelde, 6)
        XCTAssertEqual(s.verloop.last?.gemiddelde, 35)
        XCTAssertEqual(s.potjes, 35)
    }
}
