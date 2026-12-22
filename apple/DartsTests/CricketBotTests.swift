import XCTest
@testable import Darts

final class CricketBotTests: XCTestCase {
    /// Bot tegen bot: marks per ronde van speler 0 over `potjes` potjes van één leg.
    private func meting(niveau: Int, potjes: Int, zaad: UInt64) throws -> (marks: Double, maxPijlen: Int) {
        var rng = VasteToeval(zaad: zaad)
        let bot = CricketBot(niveau: niveau)
        var totaal = 0.0
        var maxPijlen = 0
        for _ in 0..<potjes {
            var spel = CricketSpel(CricketInstellingen(spelers: ["A", "B"]))
            while spel.stand.winnaar == nil && spel.pijlen.count < 2000 {
                let s = spel.stand
                let p = bot.pijl(stand: s, ik: s.aanBeurt, rng: &rng)
                try spel.gooi(doel: p.doel, keer: p.keer)
            }
            XCTAssertNotNil(spel.stand.winnaar)
            totaal += spel.marksPerRonde(0)
            maxPijlen = max(maxPijlen, spel.pijlen.count)
        }
        return (totaal / Double(potjes), maxPijlen)
    }

    func testGeldigePijlenBijDuizendenWorpen() {
        var rng = VasteToeval(zaad: 7)
        let leeg = CricketSpel(CricketInstellingen(spelers: ["A", "B"])).stand
        for niveau in 1...10 {
            let bot = CricketBot(niveau: niveau)
            for _ in 0..<2000 {
                let p = bot.pijl(stand: leeg, ik: 1, rng: &rng)
                if let d = p.doel {
                    XCTAssertTrue(CricketSpel.doelen.contains(d))
                    XCTAssertTrue((1...3).contains(p.keer))
                    XCTAssertFalse(d == 25 && p.keer == 3)
                } else {
                    XCTAssertEqual(p.keer, 0)
                }
            }
        }
    }

    func testMarksPerRondeStijgtMetNiveau() throws {
        let een = try meting(niveau: 1, potjes: 300, zaad: 11).marks
        let vijf = try meting(niveau: 5, potjes: 300, zaad: 11).marks
        let tien = try meting(niveau: 10, potjes: 300, zaad: 11).marks
        XCTAssertLessThan(een, vijf)
        XCTAssertLessThan(vijf, tien)
        XCTAssertTrue((0.9...1.3).contains(een), "niveau 1: \(een)")
        XCTAssertTrue((3.1...3.8).contains(tien), "niveau 10: \(tien)")
    }

    func testVerwachtMarksPastBijDeMeting() throws {
        XCTAssertEqual(CricketBot.verwachtMarks(1), 1.09, accuracy: 0.001)
        XCTAssertEqual(CricketBot.verwachtMarks(10), 3.44, accuracy: 0.001)
        XCTAssertEqual(CricketBot.verwachtMarks(0), CricketBot.verwachtMarks(1))
        XCTAssertEqual(CricketBot.verwachtMarks(99), CricketBot.verwachtMarks(10))
        for n in 1..<10 { XCTAssertLessThan(CricketBot.verwachtMarks(n), CricketBot.verwachtMarks(n + 1)) }
        // Tussenliggende niveaus liggen dicht bij wat de bot echt haalt.
        for n in [3, 5, 7] {
            let echt = try meting(niveau: n, potjes: 400, zaad: 5).marks
            XCTAssertEqual(CricketBot.verwachtMarks(n), echt, accuracy: 0.3, "niveau \(n)")
        }
    }

    func testDubbeleBullIsNooitMakkelijkerDanTwintigTreble() {
        for n in 1...10 {
            let k = Dartbot.Kansen(niveau: n).verzwakt(enkel: CricketBot.enkelFactor, treble: CricketBot.trebleFactor, bull: CricketBot.bullFactor)
            XCTAssertLessThanOrEqual(k.bull, k.treble + 0.0001, "niveau \(n)")
        }
    }

    func testBuitensteBullWordtOpHoogNiveauGeraakt() {
        var rng = VasteToeval(zaad: 21)
        let stand = CricketSpel(CricketInstellingen(spelers: ["A", "B"])).stand
        var dicht = stand
        for d in CricketSpel.doelen where d != 25 { dicht.marks[1][d] = 3 }
        dicht.punten = [0, 100] // voor in punten: hij mikt dan op de bull
        var enkel = 0
        for _ in 0..<2000 {
            let p = CricketBot(niveau: 10).pijl(stand: dicht, ik: 1, rng: &rng)
            if p.doel == 25 && p.keer == 1 { enkel += 1 }
        }
        XCTAssertGreaterThan(enkel, 60, "buitenste bull op niveau 10: \(enkel) van 2000")
    }

    func testHeleLegBotTegenBotEindigt() throws {
        for niveau in [1, 10] {
            let m = try meting(niveau: niveau, potjes: 50, zaad: 3)
            XCTAssertLessThan(m.maxPijlen, 300, "niveau \(niveau)")
        }
    }

    func testMiktOpTwintigAlsDieOpenIs() {
        let stand = CricketSpel(CricketInstellingen(spelers: ["A", "B"])).stand
        XCTAssertEqual(CricketBot.doel(stand: stand, ik: 1), 20)
    }

    func testAchterMetTwintigDichtScoortOpTwintig() {
        var stand = CricketSpel(CricketInstellingen(spelers: ["A", "B"])).stand
        stand.marks[1][20] = 3
        stand.punten = [40, 0]
        XCTAssertEqual(CricketBot.doel(stand: stand, ik: 1), 20)
        // Voor in punten: eerst zijn eigen open getal, 19.
        stand.punten = [0, 40]
        XCTAssertEqual(CricketBot.doel(stand: stand, ik: 1), 19)
        // Achter, maar de ander heeft 20 ook dicht: niet scoren, dus 19.
        stand.punten = [40, 0]
        stand.marks[0][20] = 3
        XCTAssertEqual(CricketBot.doel(stand: stand, ik: 1), 19)
    }

    func testOudeJSONZonderDartbotOpent() throws {
        let json = #"{"instellingen":{"spelers":["Jan","Piet"],"legs":1,"beginner":0},"pijlen":[]}"#
        let spel = try JSONDecoder().decode(CricketSpel.self, from: Data(json.utf8))
        XCTAssertNil(spel.instellingen.dartbot)
    }

    func testDartbotMetDrieSpelersWordtGeweigerd() {
        let i = CricketInstellingen(spelers: ["A", "B", "C"], dartbot: 5)
        let data = try? JSONEncoder().encode(["instellingen": AnyEncodable(i), "pijlen": AnyEncodable([CricketPijl]())])
        XCTAssertNotNil(data)
        XCTAssertThrowsError(try JSONDecoder().decode(CricketSpel.self, from: data ?? Data()))
        let slecht = CricketInstellingen(spelers: ["A", "B"], dartbot: 11)
        let d2 = try? JSONEncoder().encode(["instellingen": AnyEncodable(slecht), "pijlen": AnyEncodable([CricketPijl]())])
        XCTAssertThrowsError(try JSONDecoder().decode(CricketSpel.self, from: d2 ?? Data()))
    }
}

private struct AnyEncodable: Encodable {
    private let doe: (Encoder) throws -> Void
    init<T: Encodable>(_ w: T) { doe = w.encode }
    func encode(to encoder: Encoder) throws { try doe(encoder) }
}
