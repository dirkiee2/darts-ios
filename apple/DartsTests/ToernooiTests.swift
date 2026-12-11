import XCTest
@testable import Darts

final class ToernooiTests: XCTestCase {
    private func toernooi(_ n: Int, na: NaPoule? = nil, poule: Int = 3, knockout: Int = 5) -> Toernooi {
        let namen = ["Jan", "Piet", "Klaas", "Mark", "Kees", "Wim", "Henk", "Bert"]
        return Toernooi(spelers: Array(namen.prefix(n)), startScore: 501, pouleBestOf: poule,
                        naPoule: na ?? Toernooi.standaardNaPoule(n), knockoutBestOf: knockout)
    }

    // MARK: Helpers

    /// Gooit één leg uit voor `wie` (180, 180, 141); de ander gooit 0.
    private func leg(_ spel: inout Spel, voor wie: Int) {
        let nu = spel.stand.legNummer
        while spel.stand.legNummer == nu {
            let s = spel.stand
            let score = s.aanBeurt == wie ? min(180, s.rest[wie]) : 0
            try! spel.gooi(score)
        }
    }

    /// Speelt wedstrijd `id` echt uit via `instellingen`. `legs` = (legs winnaar, legs verliezer).
    private func speel(_ t: inout Toernooi, _ id: Int, winnaar: Int, legs: (Int, Int), beginner: Int? = nil) {
        let w = t.wedstrijden[id]
        var spel = Spel(t.instellingen(id, beginner: beginner ?? w.a!))
        let winIndex = winnaar == w.a ? 0 : 1
        for _ in 0..<legs.1 { leg(&spel, voor: 1 - winIndex) }
        for _ in 0..<legs.0 { leg(&spel, voor: winIndex) }
        t.verwerk(id, spel)
    }

    private func pouleId(_ t: Toernooi, _ x: Int, _ y: Int) -> Int {
        t.wedstrijden.first { $0.fase == .poule && Set([$0.a!, $0.b!]) == Set([x, y]) }!.id
    }

    private func speelPaar(_ t: inout Toernooi, _ x: Int, _ y: Int, winnaar: Int,
                           legs: (Int, Int) = (2, 0), beginner: Int? = nil) {
        speel(&t, pouleId(t, x, y), winnaar: winnaar, legs: legs, beginner: beginner)
    }

    /// Lagere index wint altijd met 2-0.
    private func speelPouleLaagWint(_ t: inout Toernooi) {
        for w in t.wedstrijden where w.fase == .poule {
            speel(&t, w.id, winnaar: min(w.a!, w.b!), legs: (2, 0))
        }
    }

    private func volgorde(_ t: Toernooi) -> [Int] { t.stand.map(\.speler) }

    // MARK: Poulevolgorde

    func testPouleVolgordeAllePaarEenKeer() {
        for n in 3...8 {
            let v = Toernooi.pouleVolgorde(n)
            XCTAssertEqual(v.count, n * (n - 1) / 2, "aantal bij \(n)")
            let paren = Set(v.map { Set([$0.0, $0.1]) })
            XCTAssertEqual(paren.count, v.count, "dubbel paar bij \(n)")
            XCTAssertTrue(v.allSatisfy { $0.0 != $0.1 && $0.0 < n && $0.1 < n && $0.0 >= 0 })
        }
    }

    func testPouleVolgordeNooitTweeAchterElkaar() {
        for n in 5...8 {
            let v = Toernooi.pouleVolgorde(n)
            for i in 1..<v.count {
                let vorige = Set([v[i - 1].0, v[i - 1].1])
                let nu = Set([v[i].0, v[i].1])
                XCTAssertTrue(vorige.isDisjoint(with: nu), "bij \(n) spelers, wedstrijd \(i)")
            }
        }
    }

    func testPouleVolgordeVierSpelersNooitDrieAchterElkaar() {
        // Met 4 spelers is achter elkaar spelen niet te vermijden; drie keer wel.
        let v = Toernooi.pouleVolgorde(4)
        for speler in 0..<4 {
            let speelt = v.map { $0.0 == speler || $0.1 == speler }
            for i in 2..<speelt.count {
                XCTAssertFalse(speelt[i] && speelt[i - 1] && speelt[i - 2], "speler \(speler)")
            }
        }
    }

    func testPouleVolgordeIsVast() {
        let a = Toernooi.pouleVolgorde(6).map { [$0.0, $0.1] }
        let b = Toernooi.pouleVolgorde(6).map { [$0.0, $0.1] }
        XCTAssertEqual(a, b)
    }

    func testWedstrijdenBijInit() {
        XCTAssertEqual(toernooi(4).wedstrijden.map(\.fase), Array(repeating: .poule, count: 6) + [.finale])
        XCTAssertEqual(toernooi(6).wedstrijden.suffix(3).map(\.fase), [.halveFinale, .halveFinale, .finale])
        XCTAssertEqual(toernooi(4, na: .niets).wedstrijden.count, 6)
        XCTAssertEqual(toernooi(6).wedstrijden.map(\.id), Array(0..<18))
        XCTAssertNil(toernooi(4).wedstrijden.last?.a)
    }

    func testStandaardNaPoule() {
        XCTAssertEqual(Toernooi.standaardNaPoule(3), .finale)
        XCTAssertEqual(Toernooi.standaardNaPoule(4), .finale)
        for n in 5...8 { XCTAssertEqual(Toernooi.standaardNaPoule(n), .halveFinales) }
    }

    // MARK: Stand

    func testStandOpGewonnen() {
        var t = toernooi(3, na: .niets)
        XCTAssertEqual(t.stand.count, 3)
        XCTAssertTrue(t.stand.allSatisfy { $0.gespeeld == 0 })
        speelPaar(&t, 0, 1, winnaar: 0)
        speelPaar(&t, 0, 2, winnaar: 0)
        speelPaar(&t, 1, 2, winnaar: 1)
        XCTAssertEqual(volgorde(t), [0, 1, 2])
        let eerste = t.stand[0]
        XCTAssertEqual(eerste.gespeeld, 2)
        XCTAssertEqual(eerste.gewonnen, 2)
        XCTAssertEqual(eerste.legsVoor, 4)
        XCTAssertEqual(eerste.legsTegen, 0)
        XCTAssertEqual(eerste.saldo, 4)
        XCTAssertEqual(eerste.gemiddelde, 167.0, accuracy: 0.001)
        XCTAssertEqual(t.stand[2].gemiddelde, 0, accuracy: 0.001)
    }

    func testStandTeltAlleenPoule() {
        var t = toernooi(4)
        speelPouleLaagWint(&t)
        speel(&t, 6, winnaar: 1, legs: (3, 0))
        XCTAssertEqual(t.stand.map(\.gespeeld), [3, 3, 3, 3])
        XCTAssertEqual(volgorde(t), [0, 1, 2, 3])
    }

    func testGelijkOnderlingGaatVoor() {
        // A (0) en B (1) hebben 2 winst; B won van A, A heeft het beste saldo.
        var t = toernooi(4, na: .niets)
        speelPaar(&t, 1, 0, winnaar: 1, legs: (2, 1))
        speelPaar(&t, 0, 2, winnaar: 0)
        speelPaar(&t, 0, 3, winnaar: 0)
        speelPaar(&t, 1, 3, winnaar: 1, legs: (2, 1))
        speelPaar(&t, 2, 1, winnaar: 2)
        speelPaar(&t, 3, 2, winnaar: 3)
        XCTAssertGreaterThan(t.stand.first { $0.speler == 0 }!.saldo, t.stand.first { $0.speler == 1 }!.saldo)
        XCTAssertEqual(volgorde(t), [1, 0, 3, 2])
    }

    func testDrieGelijkCirkelDanSaldo() {
        // A>B 2-0, B>C 2-1, C>A 2-1: allen 1 winst. Saldo: A +1, C 0, B -1.
        var t = toernooi(3, na: .niets)
        speelPaar(&t, 0, 1, winnaar: 0, legs: (2, 0))
        speelPaar(&t, 1, 2, winnaar: 1, legs: (2, 1))
        speelPaar(&t, 2, 0, winnaar: 2, legs: (2, 1))
        XCTAssertEqual(volgorde(t), [0, 2, 1])
    }

    func testDrieGelijkMiniCompetitie() {
        // A B C D E = 0...4. A, B, C hebben allemaal 2 winst, D heeft er 3, E 1.
        // Onderling: C wint van A en B, A wint van B: C, A, B.
        var t = toernooi(5, na: .niets)
        speelPaar(&t, 2, 0, winnaar: 2)
        speelPaar(&t, 2, 1, winnaar: 2)
        speelPaar(&t, 0, 1, winnaar: 0)
        speelPaar(&t, 3, 2, winnaar: 3)
        speelPaar(&t, 4, 2, winnaar: 4)
        speelPaar(&t, 0, 4, winnaar: 0)
        speelPaar(&t, 3, 0, winnaar: 3)
        speelPaar(&t, 1, 3, winnaar: 1)
        speelPaar(&t, 1, 4, winnaar: 1)
        speelPaar(&t, 3, 4, winnaar: 3)
        XCTAssertEqual(t.stand.map(\.gewonnen), [3, 2, 2, 2, 1])
        XCTAssertEqual(volgorde(t), [3, 2, 0, 1, 4])
    }

    func testVierGelijkRecursiefOnderling() {
        // 6 spelers (0...5). 0, 1, 2 en 3 hebben elk 3 winst. Alleen onder elkaar: 0 en 1 winnen 2,
        // 3 en 2 winnen 1. Dat splitst de vier in {0, 1} en {3, 2}; daarna beslist per paar
        // alleen het onderlinge potje: 1 won van 0 (0 heeft het beste saldo), 3 won van 2.
        var t = toernooi(6, na: .niets)
        let uitslagen: [(Int, Int, Int)] = [  // winnaar, verliezer, legs verliezer
            (1, 0, 1), (0, 3, 0), (0, 2, 0), (1, 3, 1), (2, 1, 1), (3, 2, 1),
            (4, 0, 1), (4, 1, 1), (3, 4, 1), (2, 4, 1), (0, 5, 0), (1, 5, 1),
            (3, 5, 1), (2, 5, 1), (5, 4, 1),
        ]
        for (w, v, l) in uitslagen { speelPaar(&t, w, v, winnaar: w, legs: (2, l)) }
        let gewonnen = (0..<6).map { s in t.stand.first { $0.speler == s }!.gewonnen }
        XCTAssertEqual(gewonnen, [3, 3, 3, 3, 2, 1])
        let saldo0 = t.stand.first { $0.speler == 0 }!.saldo
        let saldo1 = t.stand.first { $0.speler == 1 }!.saldo
        XCTAssertGreaterThan(saldo0, saldo1)
        XCTAssertEqual(volgorde(t), [1, 0, 3, 2, 4, 5])
    }

    /// Cirkel 0>1, 1>2, 2>0 en allen winnen van speler 3, zo dat saldo gelijk is (+2) en legs voor niet.
    private func cirkelMetGelijkSaldo(beginner: [Int: Int] = [:]) -> Toernooi {
        var t = toernooi(4, na: .niets, poule: 5)
        let uitslagen: [(Int, Int, Int)] = [  // winnaar, verliezer, legs verliezer
            (0, 1, 2), (1, 2, 2), (2, 0, 1), (0, 3, 0), (1, 3, 1), (2, 3, 2),
        ]
        for (w, v, l) in uitslagen {
            speelPaar(&t, w, v, winnaar: w, legs: (3, l), beginner: beginner[pouleId(t, w, v)])
        }
        return t
    }

    func testGelijkeWinstEnSaldoDanLegsVoor() {
        let t = cirkelMetGelijkSaldo()
        let regels = t.stand
        XCTAssertEqual(regels.prefix(3).map(\.gewonnen), [2, 2, 2])
        XCTAssertEqual(Set(regels.prefix(3).map(\.saldo)), [2])
        let voor = (0..<3).map { s in regels.first { $0.speler == s }!.legsVoor }
        XCTAssertEqual(voor, [7, 8, 8])
        // 0 heeft de minste legs voor: onder 1 en 2 (die staan op gemiddelde, zie de volgende test).
        XCTAssertEqual(Set(volgorde(t).prefix(2)), [1, 2])
        XCTAssertEqual(volgorde(t).suffix(2), [0, 3])
    }

    func testGelijkeLegsVoorDanGemiddelde() {
        // 1 en 2 hebben gelijk saldo en gelijk aantal legs voor; alleen het gemiddelde verschilt.
        // De beginner bepaalt hoeveel pijlen een verliezer gooit, dus het gemiddelde van 2 wordt hoger.
        let leeg = toernooi(4, na: .niets, poule: 5)
        let t = cirkelMetGelijkSaldo(beginner: [pouleId(leeg, 0, 1): 0, pouleId(leeg, 1, 2): 1])
        let een = t.stand.first { $0.speler == 1 }!
        let twee = t.stand.first { $0.speler == 2 }!
        XCTAssertEqual(een.legsVoor, twee.legsVoor)
        XCTAssertEqual(een.saldo, twee.saldo)
        XCTAssertGreaterThan(twee.gemiddelde, een.gemiddelde)
        XCTAssertEqual(volgorde(t), [2, 1, 0, 3])
    }

    func testPouleVolgordeIsEerlijk() {
        // Na elk deel van het programma verschilt het aantal gespeelde potjes per speler hooguit 2 (bij 6 spelers is 2 haalbaar
        // en het minimum dat voorkomt; bij 7 en 8 is het 1) en niemand is vroeg klaar.
        for n in 6...8 {
            var gespeeld = Array(repeating: 0, count: n)
            for paar in Toernooi.pouleVolgorde(n) {
                gespeeld[paar.0] += 1
                gespeeld[paar.1] += 1
                XCTAssertLessThanOrEqual(gespeeld.max()! - gespeeld.min()!, 2, "bij \(n) spelers")
            }
            let v = Toernooi.pouleVolgorde(n)
            let laatsteKeer = (0..<n).map { s in v.lastIndex { $0.0 == s || $0.1 == s }! }
            // Niemand is klaar terwijl de rest nog lang doorspeelt: iedereen speelt nog in de laatste 4.
            XCTAssertGreaterThanOrEqual(laatsteKeer.min()!, v.count - 4, "bij \(n) spelers")
        }
    }

    // MARK: Knock-out

    func testHalveFinales1Tegen4En2Tegen3() {
        var t = toernooi(6)
        XCTAssertFalse(t.pouleKlaar)
        speelPouleLaagWint(&t)
        XCTAssertTrue(t.pouleKlaar)
        XCTAssertEqual(t.aantalDoor, 4)
        let hf = t.wedstrijden.filter { $0.fase == .halveFinale }
        XCTAssertEqual(hf.map { [$0.a!, $0.b!] }, [[0, 3], [1, 2]])
        XCTAssertNil(t.wedstrijden.last?.a)
        XCTAssertEqual(t.volgende?.id, hf[0].id)
    }

    func testFinaleTop2() {
        var t = toernooi(4)
        XCTAssertEqual(t.aantalDoor, 2)
        speelPouleLaagWint(&t)
        let finale = t.wedstrijden.last!
        XCTAssertEqual(finale.fase, .finale)
        XCTAssertEqual(finale.a, 0)
        XCTAssertEqual(finale.b, 1)
        XCTAssertNil(t.winnaar)
        XCTAssertFalse(t.klaar)
    }

    func testNietsGeenKnockout() {
        var t = toernooi(4, na: .niets)
        XCTAssertEqual(t.aantalDoor, 0)
        XCTAssertNil(t.winnaar)
        speelPouleLaagWint(&t)
        XCTAssertTrue(t.pouleKlaar)
        XCTAssertNil(t.volgende)
        XCTAssertEqual(t.winnaar, 0)
        XCTAssertTrue(t.klaar)
    }

    func testFinaleNaHalveFinales() {
        var t = toernooi(6)
        speelPouleLaagWint(&t)
        speel(&t, 15, winnaar: 3, legs: (3, 1))
        XCTAssertNil(t.wedstrijden[17].a)
        XCTAssertNil(t.wedstrijden[17].b)
        XCTAssertEqual(t.volgende?.id, 16)
        speel(&t, 16, winnaar: 1, legs: (3, 0))
        XCTAssertEqual(t.wedstrijden[15].winnaar, 3)
        XCTAssertEqual(t.wedstrijden[17].a, 3)
        XCTAssertEqual(t.wedstrijden[17].b, 1)
        XCTAssertEqual(t.volgende?.id, 17)
        XCTAssertFalse(t.klaar)
        speel(&t, 17, winnaar: 1, legs: (3, 2))
        XCTAssertEqual(t.winnaar, 1)
        XCTAssertTrue(t.klaar)
        XCTAssertNil(t.volgende)
    }

    func testOngespeeldeWedstrijdHeeftGeenWinnaar() {
        let t = toernooi(4)
        XCTAssertNil(t.wedstrijden[0].winnaar)
    }

    // MARK: Instellingen

    func testInstellingenBestOf() {
        var t = toernooi(6)
        let w = t.wedstrijden[0]
        let i = t.instellingen(0, beginner: w.a!)
        XCTAssertEqual(i.legsPerSet, 2)
        XCTAssertEqual(i.sets, 1)
        XCTAssertEqual(i.beginner, 0)
        XCTAssertEqual(i.spelers, [t.spelers[w.a!], t.spelers[w.b!]])
        XCTAssertEqual(i.startScore, 501)
        XCTAssertEqual(t.instellingen(0, beginner: w.b!).beginner, 1)
        speelPouleLaagWint(&t)
        XCTAssertEqual(t.instellingen(15, beginner: 0).legsPerSet, 3)
        let hf = t.wedstrijden[15]
        XCTAssertEqual(t.instellingen(15, beginner: hf.b!).beginner, 1)
        XCTAssertEqual(t.instellingen(15, beginner: hf.b!).spelers, [t.spelers[hf.a!], t.spelers[hf.b!]])
    }

    // MARK: Aanpassen

    func testKanAanpassen() {
        var t = toernooi(6)
        XCTAssertFalse(t.kanAanpassen(0))
        XCTAssertNil(t.heropen(0))
        speelPouleLaagWint(&t)
        XCTAssertTrue(t.kanAanpassen(0))
        speel(&t, 15, winnaar: 0, legs: (3, 0))
        XCTAssertFalse(t.kanAanpassen(0))
        XCTAssertNil(t.heropen(0))
        XCTAssertNotNil(t.wedstrijden[0].spel)
        XCTAssertTrue(t.kanAanpassen(15))
        speel(&t, 16, winnaar: 1, legs: (3, 0))
        speel(&t, 17, winnaar: 0, legs: (3, 0))
        XCTAssertFalse(t.kanAanpassen(15))
        XCTAssertTrue(t.kanAanpassen(17))
        XCTAssertFalse(t.kanAanpassen(99))
    }

    func testHeropenPouleMaaktKnockoutLeeg() {
        var t = toernooi(4)
        speelPouleLaagWint(&t)
        XCTAssertEqual(t.wedstrijden[6].a, 0)
        let oud = t.wedstrijden[0].spel
        let terug = t.heropen(0)
        XCTAssertEqual(terug, oud)
        XCTAssertNil(t.wedstrijden[0].spel)
        XCTAssertNil(t.wedstrijden[6].a)
        XCTAssertNil(t.wedstrijden[6].b)
        XCTAssertFalse(t.pouleKlaar)
        XCTAssertEqual(t.volgende?.id, 0)
        t.verwerk(0, terug!)
        XCTAssertEqual(t.wedstrijden[6].a, 0)
        XCTAssertEqual(t.wedstrijden[6].b, 1)
    }

    func testHeropenHalveFinaleMaaktFinaleLeeg() {
        var t = toernooi(6)
        speelPouleLaagWint(&t)
        speel(&t, 15, winnaar: 0, legs: (3, 0))
        speel(&t, 16, winnaar: 1, legs: (3, 0))
        XCTAssertEqual(t.wedstrijden[17].a, 0)
        XCTAssertNotNil(t.heropen(15))
        XCTAssertNil(t.wedstrijden[17].a)
        XCTAssertNil(t.wedstrijden[17].b)
        XCTAssertEqual(t.wedstrijden[15].a, 0)
        speel(&t, 15, winnaar: 3, legs: (3, 1))
        XCTAssertEqual(t.wedstrijden[17].a, 3)
        XCTAssertEqual(t.wedstrijden[17].b, 1)
    }

    // MARK: Opslag

    func testCodableRondgang() throws {
        var t = toernooi(4)
        speelPouleLaagWint(&t)
        let data = try JSONEncoder().encode(t)
        let terug = try JSONDecoder().decode(Toernooi.self, from: data)
        XCTAssertEqual(terug, t)
        XCTAssertEqual(terug.stand, t.stand)
    }
}
