import XCTest
@testable import Darts

final class LaatstePotjeTests: XCTestCase {
    private func nieuweOpslag() -> UserDefaults {
        let naam = "darts.test.laatste.\(UUID().uuidString)"
        let d = UserDefaults(suiteName: naam)!
        d.removePersistentDomain(forName: naam)
        return d
    }

    func testX01OpslaanEnTerugLezen() {
        let v = Voorkeuren(opslag: nieuweOpslag())
        XCTAssertNil(v.laatstePotje)
        let i = Instellingen(spelers: ["Jan", "Piet"], legsPerSet: 2, sets: 1, beginner: 1,
                             startScore: 301, doubleIn: true)
        v.bewaarLaatste(i)
        XCTAssertEqual(v.laatsteX01, i)
        XCTAssertEqual(v.laatstePotje, .x01(i))
    }

    func testCricketOpslaanEnTerugLezen() {
        let v = Voorkeuren(opslag: nieuweOpslag())
        v.bewaarLaatste(Instellingen(spelers: ["Jan"]))
        let c = CricketInstellingen(spelers: ["Klaas", "Kees", "Mark"], legs: 2, beginner: 2)
        v.bewaarLaatste(c)
        XCTAssertEqual(v.laatsteCricket, c)
        XCTAssertTrue(v.laatsteIsCricket)
        XCTAssertEqual(v.laatstePotje, .cricket(c))
    }

    func testOngeldigeJSONGeeftNil() {
        let d = nieuweOpslag()
        let v = Voorkeuren(opslag: d)
        d.set(Data("kapot".utf8), forKey: "darts.laatsteX01")
        d.set(Data("{\"spelers\":[]}".utf8), forKey: "darts.laatsteCricket")
        XCTAssertNil(v.laatsteX01)
        XCTAssertNil(v.laatsteCricket)
        XCTAssertNil(v.laatstePotje)
        d.set(true, forKey: "darts.laatsteIsCricket")
        XCTAssertNil(v.laatstePotje)
    }

    func testOnzinnigeInstellingenGevenNil() {
        let d = nieuweOpslag()
        let v = Voorkeuren(opslag: d)
        let slecht: [Instellingen] = [
            Instellingen(spelers: ["Jan", "Piet"], startScore: 401),
            Instellingen(spelers: ["Jan", "Piet"], legsPerSet: 0),
            Instellingen(spelers: ["Jan", "Piet"], legsPerSet: 6),
            Instellingen(spelers: ["Jan", "Piet"], sets: 0),
            Instellingen(spelers: ["Jan", "Piet"], dartbot: 11),
            Instellingen(spelers: ["Jan", "Piet", "Klaas"], dartbot: 5),
        ]
        for i in slecht {
            d.set(try? JSONEncoder().encode(i), forKey: "darts.laatsteX01")
            XCTAssertNil(v.laatsteX01, "\(i)")
        }
        d.set(try? JSONEncoder().encode(Instellingen(spelers: ["Jan", "Dartbot"], dartbot: 10)), forKey: "darts.laatsteX01")
        XCTAssertNotNil(v.laatsteX01)
        for c in [CricketInstellingen(spelers: ["Jan", "Piet"], legs: 6),
                  CricketInstellingen(spelers: ["Jan"]),
                  CricketInstellingen(spelers: ["A", "B", "C", "D", "E"])] {
            d.set(try? JSONEncoder().encode(c), forKey: "darts.laatsteCricket")
            XCTAssertNil(v.laatsteCricket)
        }
    }

    func testBeginnerSchuiftOpEnBotBlijft() {
        let x = LaatstePotje.x01(Instellingen(spelers: ["Jan", "Piet"], beginner: 1))
        XCTAssertEqual(x.volgende, .x01(Instellingen(spelers: ["Jan", "Piet"], beginner: 0)))
        let bot = LaatstePotje.x01(Instellingen(spelers: ["Jan", "Dartbot"], beginner: 0, dartbot: 5))
        XCTAssertEqual(bot.volgende, bot)
        let c = LaatstePotje.cricket(CricketInstellingen(spelers: ["Jan", "Piet", "Klaas"], beginner: 0))
        XCTAssertEqual(c.volgende, .cricket(CricketInstellingen(spelers: ["Jan", "Piet", "Klaas"], beginner: 1)))
    }

    func testSpelvorm() {
        XCTAssertEqual(LaatstePotje.x01(Instellingen(spelers: ["Jan", "Piet"], legsPerSet: 2)).spelvorm,
                       "501 · best of 3 legs")
        XCTAssertEqual(LaatstePotje.x01(Instellingen(spelers: ["Jan", "Piet"], legsPerSet: 1, startScore: 301,
                                                     doubleIn: true)).spelvorm, "301 double-in")
        XCTAssertEqual(LaatstePotje.x01(Instellingen(spelers: ["Jan", "Piet"], legsPerSet: 3, sets: 3)).spelvorm,
                       "501 · 3 sets")
        XCTAssertEqual(LaatstePotje.cricket(CricketInstellingen(spelers: ["Jan", "Piet"])).spelvorm, "Cricket")
    }
}
