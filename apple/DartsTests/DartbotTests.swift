import XCTest
@testable import Darts

final class DartbotTests: XCTestCase {
    func testVerwachtGemiddelde() {
        XCTAssertEqual(Dartbot.verwachtGemiddelde(1), 20)
        XCTAssertEqual(Dartbot.verwachtGemiddelde(5), 56)
        XCTAssertEqual(Dartbot.verwachtGemiddelde(10), 100)
    }

    /// Gemiddelde = punten / pijlen × 3; een bust telt als 3 pijlen en 0 punten.
    func testGemiddeldePerNiveau() {
        for niveau in [1, 3, 5, 7, 10] {
            var rng = VasteToeval(zaad: 42)
            let bot = Dartbot(niveau: niveau)
            var punten = 0
            var pijlen = 0
            for _ in 0..<300 {
                var rest = 501
                while rest > 0 {
                    let b = bot.beurt(rest: rest, rng: &rng)
                    punten += b.score
                    pijlen += b.bust ? 3 : b.pijlen.count
                    rest -= b.score
                }
            }
            let gemiddelde = Double(punten) / Double(pijlen) * 3
            let verwacht = Double(Dartbot.verwachtGemiddelde(niveau))
            print("dartbot niveau \(niveau): gemiddelde \(gemiddelde), verwacht \(verwacht)")
            XCTAssertEqual(gemiddelde, verwacht, accuracy: 5, "niveau \(niveau)")
        }
    }

    func testUitgooiAlleenOpDubbel() {
        var rng = VasteToeval(zaad: 7)
        for niveau in [1, 5, 10] {
            let bot = Dartbot(niveau: niveau)
            for rest in [2, 16, 32, 40, 50, 60, 100, 170] {
                for _ in 0..<200 {
                    let b = bot.beurt(rest: rest, rng: &rng)
                    if b.uit {
                        let laatste = b.pijlen.last ?? ""
                        XCTAssertTrue(laatste.hasPrefix("D") || laatste == "Bull", "\(b.pijlen)")
                        XCTAssertEqual(b.score, rest)
                    }
                }
            }
        }
    }

    func testNooitMeerDanDriePijlen() {
        var rng = VasteToeval(zaad: 3)
        let bot = Dartbot(niveau: 6)
        for rest in [501, 170, 100, 41, 8, 3, 2] {
            for _ in 0..<200 {
                let b = bot.beurt(rest: rest, rng: &rng)
                XCTAssertTrue((1...3).contains(b.pijlen.count))
            }
        }
    }

    func testBustLaatRestStaan() {
        var rng = VasteToeval(zaad: 11)
        let bot = Dartbot(niveau: 1)
        var bustGezien = false
        for _ in 0..<500 {
            let b = bot.beurt(rest: 2, rng: &rng)
            if b.bust { bustGezien = true; XCTAssertEqual(b.score, 0); XCTAssertFalse(b.uit) }
            else if !b.uit { XCTAssertEqual(b.score, 0) }
        }
        XCTAssertTrue(bustGezien)
    }
}
