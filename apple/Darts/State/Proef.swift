import Foundation
import SwiftData

/// Voorbeeldgegevens voor tests en schermafbeeldingen: `-dartsProef leeg|opnieuw|twee|een|vier|doublein|einde|eindevier|cricket-bot|cricket-bot-denkt|toernooi|toernooiklaar`.
/// Met `-dartsScherm over` of `privacy` (het scherm Over Darts) is `leeg` genoeg.
/// Gebruikt een eigen opslag, zodat echte gegevens nooit geraakt worden.
enum Proef {
    static var modus: String? { UserDefaults.standard.string(forKey: "dartsProef") }

    @MainActor
    static func opslag() -> UserDefaults {
        let naam = "darts.proef"
        let d = UserDefaults(suiteName: naam)!
        d.removePersistentDomain(forName: naam)
        // Ook de losse opslag van Back-up en iCloud (verwijderlijst, toestel), zodat die niet over testrondes ophoopt.
        UserDefaults(suiteName: "darts.proef.gegevens")?.removePersistentDomain(forName: "darts.proef.gegevens")
        let legs = UserDefaults.standard.integer(forKey: "dartsLegs")
        if legs > 0 { d.set(legs, forKey: "darts.legsPerSet") }
        if UserDefaults.standard.string(forKey: "dartsScherm")?.hasPrefix("oefen") == true {
            Voorkeuren(opslag: d).onthoud(["Jan", "Piet"])
        }
        if legs > 0 { d.set(legs, forKey: "darts.cricketLegs") }
        if UserDefaults.standard.string(forKey: "dartsScherm") == "nieuw-cricket" {
            let v = Voorkeuren(opslag: d)
            v.onthoud(["Jan", "Piet"])
            v.laatsteIsCricket = true
            v.cricketLegs = 3
        }
        if UserDefaults.standard.string(forKey: "dartsScherm") == "nieuw-cricket-bot" {
            let v = Voorkeuren(opslag: d)
            v.onthoud(["Jan"])
            v.laatsteIsCricket = true
            v.cricketSpelers = 1
            v.cricketLegs = 3
        }
        if UserDefaults.standard.string(forKey: "dartsScherm") == "nieuw-bot" {
            let v = Voorkeuren(opslag: d)
            v.onthoud(["Jan"])
            v.aantalSpelers = 1
            v.dartbotAan = true
        }
        if UserDefaults.standard.string(forKey: "dartsScherm") == "nieuw-vier" {
            let v = Voorkeuren(opslag: d)
            v.onthoud(["Jan", "Piet", "Klaas", "Kees"])
            v.aantalSpelers = 4
            v.doubleIn = true
        }
        if modus == "opnieuw" {
            Voorkeuren(opslag: d).bewaarLaatste(
                Instellingen(spelers: ["Jan", "Piet"], legsPerSet: 2, sets: 1, beginner: 0))
        }
        if modus?.hasPrefix("toernooi") == true {
            Voorkeuren(opslag: d).onthoud(["Jan", "Piet", "Klaas", "Mark", "Kees", "Bartholomeus"])
        }
        return d
    }

    static func spel(_ modus: String) -> Spel? {
        switch modus {
        case "twee":
            var s = Spel(Instellingen(spelers: ["Jan", "Piet"], legsPerSet: 3, sets: 2, beginner: 0))
            speel(&s, [100, 60, 140, 45, 180, 85, 81, // Jan gooit 81 uit
                       60, 100, 140, 85, 41, 140, 100, 96])
            return s
        case "een":
            var s = Spel(Instellingen(spelers: ["Jan"], legsPerSet: 3, sets: 1))
            speel(&s, [100, 85, 140, 60])
            return s
        case "vier":
            var s = Spel(Instellingen(spelers: ["Jan", "Bartholomeus", "Klaas", "Mark"], legsPerSet: 3, sets: 1, beginner: 0))
            speel(&s, [100, 60, 180, 45, 85, 140, 140, 81, 60, 41, 141, 100, 100, 85]) // Klaas gooit
            return s
        case "bot": // Jan aan de beurt; Dartbot gooide net T20 · 20 · 5 (zie `botBeurt`)
            var s = Spel(Instellingen(spelers: ["Jan", "Dartbot"], legsPerSet: 3, sets: 1, beginner: 0, dartbot: 5))
            speel(&s, [100, 85, 60, 85])
            return s
        case "bot-uitgooi": // Jan staat op 141 (uitgooi-tip); Dartbot gooide net T20 · 20 · 5
            var s = Spel(Instellingen(spelers: ["Jan", "Dartbot"], legsPerSet: 3, sets: 1, beginner: 0, dartbot: 5))
            speel(&s, [180, 85, 180, 85])
            return s
        case "bot-denkt": // Dartbot is aan de beurt en denkt (de wachttijd is hier een uur)
            var s = Spel(Instellingen(spelers: ["Jan", "Dartbot"], legsPerSet: 3, sets: 1, beginner: 0, dartbot: 5))
            speel(&s, [100, 85, 60])
            return s
        case "doublein": // Piet is aan de beurt en nog niet "in"
            var s = Spel(Instellingen(spelers: ["Jan", "Piet"], legsPerSet: 3, sets: 1, doubleIn: true))
            speel(&s, [40, 0, 100])
            return s
        case "einde":
            var s = Spel(Instellingen(spelers: ["Jan", "Piet"], legsPerSet: 1, sets: 1))
            speel(&s, [180, 100, 180, 60, 141])
            return s
        case "eindevier":
            var s = Spel(Instellingen(spelers: ["Jan", "Bartholomeus", "Klaas", "Mark"], legsPerSet: 1, sets: 1, startScore: 301))
            speel(&s, [100, 140, 60, 45, 80, 100, 100, 41, 121]) // Jan gooit 121 uit
            return s
        default:
            return nil
        }
    }

    /// `bot` en `bot-denkt` kijken niet naar de klok: Dartbot wacht een uur, zodat de schermafbeelding niet verandert.
    static func isBotModus(_ modus: String) -> Bool { modus == "cricket-bot-denkt" || modus == "bot" || modus == "bot-denkt" || modus == "bot-uitgooi" }

    /// De pijlen die bij de proefstand `bot` op de kaart van Dartbot staan (samen 85).
    static let botBeurt = ["T20", "20", "5"]

    // MARK: Cricket

    /// Eén pijl voor het voorbeeld: doel (nil = mis) en keer.
    typealias Dart = (doel: Int?, keer: Int)

    /// `cricket`: Jan en Piet halverwege (Jan won de eerste leg), `cricket-vier`: vier spelers, `cricket-einde`: een afgelopen potje.
    static func cricket(_ modus: String) -> CricketSpel? {
        switch modus {
        case "cricket": return cricketTwee()
        case "cricket-drie": return cricketDrie()
        case "cricket-vier": return cricketVier()
        case "cricket-einde": return cricketEinde()
        case "cricket-bot": return cricketBot()
        case "cricket-bot-denkt": return cricketBotDenkt()
        default: return nil
        }
    }

    /// Jan wint de eerste leg; in de tweede leg begint Piet en staat Jan midden in zijn beurt.
    private static func cricketTwee() -> CricketSpel {
        var s = CricketSpel(CricketInstellingen(spelers: ["Jan", "Piet"], legs: 3, beginner: 0))
        cricketLeg(&s, wint: 0, tegen: [(nil, 0)])
        let beurten: [[Dart]] = [
            [(20, 3), (19, 2), (18, 1)], [(20, 1), (20, 2), (19, 1)], // Piet, Jan
            [(19, 3), (18, 1), (18, 1)], [(17, 2), (17, 1), (17, 3)],
            [(17, 2), (16, 1), (16, 2)], [(15, 1)],
        ]
        speelCricket(&s, beurten)
        return s
    }

    /// Jan tegen Dartbot (niveau 5), halverwege een leg: Jan heeft 20, 19 en 18 open gegooid, Dartbot heeft er ook wat
    /// van geraakt en Jan is weer aan de beurt.
    private static func cricketBot() -> CricketSpel {
        var s = CricketSpel(CricketInstellingen(spelers: ["Jan", "Dartbot"], legs: 3, beginner: 0, dartbot: 5))
        let beurten: [[Dart]] = [
            [(20, 3), (19, 2), (18, 1)], [(20, 1), (20, 1), (19, 1)], // Jan, Dartbot
            [(19, 1), (18, 2), (17, 3)], [(20, 1), (18, 1), (nil, 0)],
        ]
        speelCricket(&s, beurten)
        return s
    }

    /// Dartbot is aan de beurt, heeft één pijl gegooid en wacht (de wachttijd is hier een uur).
    private static func cricketBotDenkt() -> CricketSpel {
        var s = CricketSpel(CricketInstellingen(spelers: ["Jan", "Dartbot"], legs: 3, beginner: 0, dartbot: 5))
        let beurten: [[Dart]] = [
            [(20, 3), (19, 2), (18, 1)], [(20, 1), (20, 1), (19, 1)], // Jan, Dartbot
            [(19, 1), (18, 2), (17, 3)], [(20, 1)],
        ]
        speelCricket(&s, beurten)
        return s
    }

    /// Drie spelers, één leg.
    private static func cricketDrie() -> CricketSpel {
        var s = CricketSpel(CricketInstellingen(spelers: ["Jan", "Piet", "Klaas"], legs: 1, beginner: 0))
        let beurten: [[Dart]] = [
            [(20, 3), (19, 1), (19, 1)], [(20, 2), (18, 2), (17, 1)], [(19, 3), (20, 1), (nil, 0)],
            [(18, 3), (19, 2), (17, 1)], [(16, 1)],
        ]
        speelCricket(&s, beurten)
        return s
    }

    /// Vier spelers, een lange naam, in de eerste leg van twee.
    private static func cricketVier() -> CricketSpel {
        var s = CricketSpel(CricketInstellingen(spelers: ["Jan", "Bartholomeus", "Klaas", "Kees"], legs: 2, beginner: 0))
        let beurten: [[Dart]] = [
            [(20, 3), (19, 1), (19, 1)], [(20, 1), (20, 1), (20, 1)],
            [(20, 2), (18, 1), (17, 1)], [(19, 3), (19, 1), (18, 1)],
            [(20, 1), (19, 2), (18, 1)], [(16, 2), (15, 1), (nil, 0)],
            [(18, 3), (17, 1), (17, 1)], [(15, 2), (15, 1), (19, 1)],
            [(17, 3), (16, 1), (nil, 0)], [(20, 1)],
        ]
        speelCricket(&s, beurten)
        return s
    }

    /// Jan wint met 2–1 van Piet.
    private static func cricketEinde() -> CricketSpel {
        var s = CricketSpel(CricketInstellingen(spelers: ["Jan", "Piet"], legs: 2, beginner: 0))
        cricketLeg(&s, wint: 0, tegen: [(20, 1), (nil, 0), (19, 1)])
        cricketLeg(&s, wint: 1, tegen: [(20, 1), (19, 1), (nil, 0)])
        cricketLeg(&s, wint: 0, tegen: [(nil, 0), (20, 1), (18, 1), (nil, 0)])
        return s
    }

    /// `killer`: zes spelers midden in een potje, `killer-einde`: Klaas heeft gewonnen.
    static func killer(_ modus: String) -> KillerSpel? {
        switch modus {
        case "killer": return killerMidden()
        case "killer-einde": return killerEinde()
        default: return nil
        }
    }

    private static func killerInstellingen() -> KillerInstellingen {
        KillerInstellingen(spelers: ["Jan", "Piet", "Klaas", "Kees", "Mark", "Wim"],
                           nummers: [20, 3, 11, 7, 16, 9], levens: 3, beginner: 0)
    }

    /// Gooit de pijlen achter elkaar; `nil` is mis.
    private static func speelKiller(_ s: inout KillerSpel, _ pijlen: [Int?]) {
        for p in pijlen { s.gooi(p) }
    }

    /// Gooit `beurten` volle beurten mis.
    private static func killerMis(_ s: inout KillerSpel, _ beurten: Int) {
        for _ in 0..<(3 * beurten) { s.gooi(nil) }
    }

    /// Jan en Klaas zijn killer, Piet heeft nog 1 leven, Kees is uit; Mark is aan de beurt bij pijl 2.
    private static func killerMidden() -> KillerSpel {
        var s = KillerSpel(killerInstellingen())
        speelKiller(&s, [0, nil, nil])  // Jan wordt killer
        killerMis(&s, 1)                // Piet
        speelKiller(&s, [2, nil, nil])  // Klaas wordt killer
        killerMis(&s, 3)                // Kees, Mark, Wim
        speelKiller(&s, [3, 3, 3])      // Jan maakt Kees uit
        killerMis(&s, 1)                // Piet
        speelKiller(&s, [1, 1, nil])    // Klaas: Piet houdt 1 leven over
        killerMis(&s, 5)                // Mark, Wim, Jan, Piet, Klaas
        speelKiller(&s, [nil])          // Mark gooit zijn eerste pijl
        return s
    }

    /// Klaas wordt killer en maakt daarna de anderen één voor één uit.
    private static func killerEinde() -> KillerSpel {
        var s = KillerSpel(killerInstellingen())
        killerMis(&s, 2)                // Jan, Piet
        speelKiller(&s, [2, nil, nil])  // Klaas wordt killer
        killerMis(&s, 5)                // Kees, Mark, Wim, Jan, Piet
        speelKiller(&s, [0, 0, 0])      // Klaas: Jan uit
        killerMis(&s, 4)                // Kees, Mark, Wim, Piet
        speelKiller(&s, [1, 1, 1])      // Klaas: Piet uit
        killerMis(&s, 3)                // Kees, Mark, Wim
        speelKiller(&s, [3, 3, 3])      // Klaas: Kees uit
        killerMis(&s, 2)                // Mark, Wim
        speelKiller(&s, [4, 4, 4])      // Klaas: Mark uit
        killerMis(&s, 1)                // Wim
        speelKiller(&s, [5, 5, 5])      // Klaas: Wim uit, Klaas wint
        return s
    }

    /// Elke rij is één beurt van de speler die aan de beurt is; wat ontbreekt tot drie pijlen wordt niet gegooid.
    private static func speelCricket(_ s: inout CricketSpel, _ beurten: [[Dart]]) {
        for (i, beurt) in beurten.enumerated() {
            for d in beurt { _ = try? s.gooi(doel: d.doel, keer: d.keer) }
            // Een volle beurt is klaar; een kortere wordt aangevuld met missers, behalve de laatste (die blijft open).
            let laatste = i == beurten.count - 1
            if !laatste { for _ in beurt.count..<3 { _ = try? s.gooi(doel: nil, keer: 0) } }
        }
    }

    /// Speelt één leg uit: `w` sluit 20 tot 15 met treble en daarna de bull, de ander gooit de pijlen uit `tegen` (steeds opnieuw).
    private static func cricketLeg(_ s: inout CricketSpel, wint w: Int, tegen: [Dart]) {
        let eigen: [Dart] = [(20, 3), (19, 3), (18, 3), (17, 3), (16, 3), (15, 3), (25, 2), (25, 1)]
        let legs = s.stand.legs[w]
        var e = 0
        var t = 0
        while s.stand.winnaar == nil && s.stand.legs[w] == legs && e + t < 400 {
            let d: Dart
            if s.stand.aanBeurt == w {
                d = eigen[min(e, eigen.count - 1)]
                e += 1
            } else {
                d = tegen[t % tegen.count]
                t += 1
            }
            _ = try? s.gooi(doel: d.doel, keer: d.keer)
        }
    }

    /// Drie afgelopen Cricket-potjes voor in de lijst en de statistieken (nieuwste eerst).
    static func cricketUitslagen() -> [Uitslag] {
        var a = CricketSpel(CricketInstellingen(spelers: ["Jan", "Piet"], legs: 2, beginner: 0))
        cricketLeg(&a, wint: 0, tegen: [(20, 1), (nil, 0), (19, 1)])
        cricketLeg(&a, wint: 1, tegen: [(20, 1), (19, 1), (nil, 0)])
        cricketLeg(&a, wint: 0, tegen: [(nil, 0), (20, 1), (18, 1), (nil, 0)])
        var b = CricketSpel(CricketInstellingen(spelers: ["Jan", "Klaas", "Kees"], legs: 1, beginner: 1))
        cricketLeg(&b, wint: 1, tegen: [(nil, 0), (19, 1), (nil, 0)])
        var c = CricketSpel(CricketInstellingen(spelers: ["Jan", "Piet"], legs: 1, beginner: 0))
        cricketLeg(&c, wint: 1, tegen: [(20, 1), (nil, 0), (nil, 0)])
        var lijst: [Uitslag] = []
        for (i, s) in [a, b, c].enumerated() {
            let dag = 43_200 + Double(i) * 86_400 * 2
            if let u = Uitslag.van(s, datum: Date(timeIntervalSince1970: 1_796_000_000 - dag)) { lijst.append(u) }
        }
        return lijst
    }

    static func speel(_ s: inout Spel, _ scores: [Int]) {
        for score in scores { _ = try? s.gooi(score) }
    }

    /// Een paar afgelopen potjes.
    static func uitslagen() -> [Uitslag] {
        var lijst: [Uitslag] = []
        var a = Spel(Instellingen(spelers: ["Jan", "Piet"], legsPerSet: 1, sets: 1))
        speel(&a, [180, 100, 180, 60, 141])
        var b = Spel(Instellingen(spelers: ["Jan", "Piet"], legsPerSet: 2, sets: 1, beginner: 1))
        for _ in 0..<3 { speel(&b, [140, 60, 140, 100, 180, 85, 41]) } // wie begint wint: Piet 2-1
        var c = Spel(Instellingen(spelers: ["Jan"], legsPerSet: 1, sets: 1))
        speel(&c, [140, 100, 85, 96, 80])
        var d = Spel(Instellingen(spelers: ["Jan", "Bartholomeus", "Klaas", "Mark"], legsPerSet: 1, sets: 1, startScore: 301))
        speel(&d, [180, 100, 60, 45, 121])
        for (i, s) in [a, b, c, d].enumerated() {
            if let u = Uitslag.van(s, datum: Date(timeIntervalSince1970: 1_796_000_000 - Double(i) * 86_400)) {
                lijst.append(u)
            }
        }
        lijst += extraPotjes(vanaf: lijst.count)
        return lijst
    }

    /// Vijf oudere potjes van Jan (over meerdere dagen), zodat de grafiek iets laat zien.
    private static func extraPotjes(vanaf start: Int) -> [Uitslag] {
        let reeksen: [[Int]] = [
            [60, 45, 41, 60, 55, 81, 45, 26, 30, 28, 30], [45, 60, 26, 41, 55, 60, 30, 45, 60, 79],
            [85, 60, 45, 41, 60, 81, 45, 30, 54], [60, 41, 55, 45, 100, 26, 60, 45, 69],
            [41, 60, 45, 81, 26, 60, 55, 45, 30, 26, 32],
        ]
        var lijst: [Uitslag] = []
        for (i, scores) in reeksen.enumerated() {
            var s = Spel(Instellingen(spelers: ["Jan"], legsPerSet: 1, sets: 1))
            speel(&s, scores)
            let dag = Double(start + i * 3 + 3) * 86_400
            if let u = Uitslag.van(s, datum: Date(timeIntervalSince1970: 1_796_000_000 - dag)) {
                lijst.append(u)
            }
        }
        return lijst
    }

    // MARK: Oefenen

    /// Oefeningen van Jan (alle spellen) en van Wim (alleen oefenen), zodat "beste" en de statistiekenkaart iets laten zien.
    static func oefenUitslagen() -> [OefenUitslag] {
        let rijen: [(String, OefenSoort, Int, UitgooiBereik?)] = [
            ("Jan", .bobs27, 312, nil), ("Jan", .bobs27, 187, nil), ("Jan", .bobs27, 405, nil),
            ("Jan", .rondDeKlok, 71, nil), ("Jan", .rondDeKlok, 58, nil),
            ("Jan", .uitgooi, 6, .midden), ("Jan", .uitgooi, 4, .midden), ("Jan", .uitgooi, 8, .laag),
            ("Jan", .shanghai, 143, nil), ("Jan", .shanghai, 212, nil),
            ("Jan", .halveIt, 96, nil), ("Jan", .halveIt, 78, nil),
            ("Wim", .bobs27, 180, nil), ("Wim", .bobs27, 240, nil), ("Wim", .rondDeKlok, 72, nil),
            ("Wim", .uitgooi, 7, .laag), ("Wim", .uitgooi, 3, .hoog),
        ]
        return rijen.enumerated().map { i, rij in
            OefenUitslag(datum: Date(timeIntervalSince1970: 1_796_000_000 - Double(i + 1) * 43_200),
                         naam: rij.0, soort: rij.1.rawValue, score: rij.2, bereik: rij.3?.rawValue)
        }
    }

    /// `-dartsScherm oefen-…`: een oefening met al een paar rondes gespeeld, of (einde, eerste) al af.
    static func oefenRoute(_ route: String) -> (soort: OefenSoort, spel: OefenSpel, naam: String)? {
        switch route {
        case "oefen-bobs27": return (.bobs27, oefenSpel(.bobs27), "Jan")
        case "oefen-shanghai": return (.shanghai, oefenSpel(.shanghai), "Jan")
        case "oefen-halveit": return (.halveIt, oefenSpel(.halveIt), "Jan")
        case "oefen-klok": return (.rondDeKlok, oefenSpel(.rondDeKlok), "Jan")
        case "oefen-uitgooi": return (.uitgooi, oefenSpel(.uitgooi), "Jan")
        case "oefen-klokbijna": // één raak van het einde: 21 pijlen is een record voor Jan (beste 58)
            var s = RondDeKlok()
            for _ in 0..<20 { s.pijl(raak: true) }
            return (.rondDeKlok, .rondDeKlok(s), "Jan")
        case "oefen-einde": // Shanghai met alleen treble: 252, meer dan Jans beste 212
            var s = Shanghai()
            for _ in 0..<21 { s.pijl(3) }
            return (.shanghai, .shanghai(s), "Jan")
        case "oefen-eerste": // Piet oefende nog nooit
            var s = RondDeKlok()
            for raak in [false, false, true, false] + Array(repeating: true, count: 20) { s.pijl(raak: raak) }
            return (.rondDeKlok, .rondDeKlok(s), "Piet")
        default: return nil
        }
    }

    /// `oefen-bobs27`, `oefen-shanghai`, `oefen-halveit`: een oefening met al een paar rondes gespeeld.
    static func oefenSpel(_ soort: OefenSoort) -> OefenSpel {
        switch soort {
        case .bobs27:
            var s = Bobs27()
            for raak in [1, 0, 2, 1, 1] { s.ronde(raak: raak) }
            return .bobs27(s)
        case .shanghai:
            var s = Shanghai()
            for keer in [1, 2, 3, 0, 1, 0, 2, 3] { s.pijl(keer) }
            return .shanghai(s)
        case .halveIt:
            var s = HalveIt()
            for punten in [20, 0, 24] { try? s.ronde(punten: punten) }
            return .halveIt(s)
        case .rondDeKlok:
            var s = RondDeKlok()
            for raak in [false, true, true, false, true] { s.pijl(raak: raak) }
            return .rondDeKlok(s)
        case .uitgooi:
            var s = UitgooiTraining(bereik: .midden, zaad: 7)
            for gelukt in [true, false, true] { s.opgave(gelukt: gelukt) }
            return .uitgooi(s)
        }
    }

    // MARK: Toernooi

    static let toernooiSpelers = ["Jan", "Piet", "Klaas", "Mark", "Kees", "Bartholomeus"]

    /// `toernooi`: 6 spelers, 9 van de 15 poulepotjes gespeeld. `toernooiklaar`: een uitgespeeld toernooi.
    static func toernooi(_ modus: String) -> Toernooi? {
        guard modus == "toernooi" || modus == "toernooiklaar" else { return nil }
        var t = nieuwToernooi()
        let aantalPoule = t.wedstrijden.filter { $0.fase == .poule }.count
        let tePlaatsen = modus == "toernooi" ? 9 : aantalPoule
        for id in 0..<tePlaatsen { speelWedstrijd(&t, id) }
        if modus == "toernooiklaar" {
            for id in aantalPoule..<t.wedstrijden.count { speelWedstrijd(&t, id) }
        }
        return t
    }

    private static func nieuwToernooi() -> Toernooi {
        Toernooi(spelers: toernooiSpelers, startScore: 501, pouleBestOf: 3,
                 naPoule: .halveFinales, knockoutBestOf: 5)
    }

    /// Een afgelopen toernooi voor in de lijst met uitslagen.
    static func toernooiUitslag(datum: Date) -> ToernooiUitslag? {
        guard let t = toernooi("toernooiklaar") else { return nil }
        return ToernooiUitslag.van(t, datum: datum)
    }

    /// Speelt één wedstrijd uit met echte beurten. Wie hoger op de lijst staat wint meestal; elke vierde wedstrijd is een verrassing.
    private static func speelWedstrijd(_ t: inout Toernooi, _ id: Int) {
        guard let a = t.wedstrijden[id].a, let b = t.wedstrijden[id].b else { return }
        let verrassing = id % 4 == 3
        let winnaar = (a < b) != verrassing ? 0 : 1
        var spel = Spel(t.instellingen(id, beginner: a))
        let nodig = spel.instellingen.legsPerSet
        let verliezerLegs = id % 2 == 0 ? 0 : nodig - 1
        var beurt = 0
        while spel.stand.winnaar == nil && beurt < 200 {
            let stand = spel.stand
            let leg = stand.legsTotaal.reduce(0, +)
            let legWinnaar = leg < verliezerLegs ? 1 - winnaar : winnaar
            let score = stand.aanBeurt == legWinnaar
                ? winnendeScore(rest: stand.rest[legWinnaar], voorkeur: voorkeurScore(id, beurt))
                : [41, 45, 60, 26, 55][(id + beurt) % 5]
            _ = try? spel.gooi(score)
            beurt += 1
        }
        t.verwerk(id, spel)
    }

    /// Meestal een gewone beurt; een 180 komt maar af en toe voor.
    private static func voorkeurScore(_ id: Int, _ beurt: Int) -> Int {
        if (id * 5 + beurt) % 37 == 0 { return 180 }
        return [140, 100, 120, 81, 85][(id + beurt) % 5]
    }

    /// Een score die de speler dichter bij de uitgooi brengt of hem laat uitgooien.
    private static func winnendeScore(rest: Int, voorkeur: Int) -> Int {
        if rest <= 170, Uitgooi.kanUitgooien(rest) { return rest }
        for c in [voorkeur, 140, 100, 120, 81, 60, 45, 41, 26] where c < rest && Spel.mogelijk(c) {
            let over = rest - c
            if over > 170 || Uitgooi.kanUitgooien(over) { return c }
        }
        return 26
    }
}

// MARK: Toernooi op meerdere borden

/// Een hele "tweede telefoon" voor de proefstanden van het toernooi op meerdere borden, zonder netwerk:
/// alles loopt over een `NepNet` in het geheugen. Houdt het net en de nagebootste telefoons in leven
/// (de kanalen verwijzen alleen zwak naar het net).
/// `-dartsProef borden`: leider met twee telefoons. `borden-deelnemer`: deelnemer, verbinding kwijt.
/// `-dartsScherm meedoen`: een leider adverteert "Jan, Piet, Klaas, Kees · 501"; `meedoen-leeg`: niemand.
@MainActor
final class BordenProef {
    /// Het model van de telefoon waarop de app "draait".
    let model: BordenModel
    /// Een potje dat de getoonde telefoon zelf speelt (alleen bij `borden-deelnemer`).
    private(set) var eigenPotje: (spel: Spel, wedstrijd: Int)?

    private let net: NepNet
    private var anderen: [(model: BordenModel, toernooi: ToernooiModel)] = []
    private let doos: KanaalDoos

    /// Het laatste deelnemerskanaal dat het getoonde model gemaakt heeft, om de verbinding te kunnen knippen.
    @MainActor
    private final class KanaalDoos {
        var kanaal: DeelnemerKanaal?
    }

    init(modus: String, scherm: String?, opslag: UserDefaults, toernooi: ToernooiModel) {
        let net = NepNet()
        let doos = KanaalDoos()
        self.net = net
        self.doos = doos
        model = BordenModel(opslag: opslag, toernooi: toernooi,
                            maakLeider: { net.leider() },
                            maakDeelnemer: { let k = net.deelnemer(); doos.kanaal = k; return k })
        switch modus {
        case "borden": leiderMetAnderBord()
        case "borden-deelnemer": deelnemerKwijt()
        default: if scherm == "meedoen" { adverteer() }
        }
    }

    static let spelers = ["Jan", "Piet", "Klaas", "Kees"]

    private static func toernooi() -> Toernooi {
        Toernooi(spelers: spelers, startScore: 501, pouleBestOf: 3, naPoule: .finale, knockoutBestOf: 5)
    }

    /// Een andere nagebootste telefoon met een eigen opslag.
    private func telefoon(_ naam: String) -> (model: BordenModel, toernooi: ToernooiModel) {
        let opslag = UserDefaults(suiteName: naam)!
        opslag.removePersistentDomain(forName: naam)
        let toernooi = ToernooiModel(opslag: opslag)
        let net = self.net
        let m = BordenModel(opslag: opslag, toernooi: toernooi,
                            maakLeider: { net.leider() }, maakDeelnemer: { net.deelnemer() })
        anderen.append((m, toernooi))
        return (m, toernooi)
    }

    /// Het eerste potje van het programma, met een paar beurten gespeeld: Jan wint de eerste leg, in de tweede staat Jan op 261.
    private func eerstePotje(_ t: Toernooi) -> (spel: Spel, wedstrijd: Int) {
        let a = t.wedstrijden[0].a ?? 0
        var spel = Spel(t.instellingen(0, beginner: a))
        Proef.speel(&spel, [180, 100, 180, 60, 141, 100, 140, 60, 100])
        return (spel, 0)
    }

    private func leiderMetAnderBord() {
        let t = BordenProef.toernooi()
        model.begin(t)
        let (tel, _) = telefoon("darts.proef.telefoon2")
        tel.zoek()
        guard let g = tel.gevonden.first else { return }
        tel.meedoen(g)
        let potje = eerstePotje(t)
        tel.vraagStart(potje.wedstrijd) { _ in }
        tel.tussenstand(potje.wedstrijd, potje.spel)
    }

    private func deelnemerKwijt() {
        let t = BordenProef.toernooi()
        let (leider, _) = telefoon("darts.proef.leider")
        leider.begin(t)
        model.zoek()
        guard let g = model.gevonden.first else { return }
        model.meedoen(g)
        let potje = eerstePotje(t)
        model.vraagStart(potje.wedstrijd) { _ in }
        model.tussenstand(potje.wedstrijd, potje.spel)
        eigenPotje = potje
        if let k = doos.kanaal { net.knip(k) }
    }

    private func adverteer() {
        let (leider, _) = telefoon("darts.proef.leider")
        leider.begin(BordenProef.toernooi())
    }
}
