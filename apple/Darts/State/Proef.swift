import Foundation
import SwiftData

/// Voorbeeldgegevens voor tests en schermafbeeldingen: `-dartsProef leeg|twee|een|vier|einde|eindevier|toernooi|toernooiklaar`.
/// Gebruikt een eigen opslag, zodat echte gegevens nooit geraakt worden.
enum Proef {
    static var modus: String? { UserDefaults.standard.string(forKey: "dartsProef") }

    @MainActor
    static func opslag() -> UserDefaults {
        let naam = "darts.proef"
        let d = UserDefaults(suiteName: naam)!
        d.removePersistentDomain(forName: naam)
        let legs = UserDefaults.standard.integer(forKey: "dartsLegs")
        if legs > 0 { d.set(legs, forKey: "darts.legsPerSet") }
        if UserDefaults.standard.string(forKey: "dartsScherm")?.hasPrefix("oefen") == true {
            Voorkeuren(opslag: d).onthoud(["Piet", "Jan"])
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

    /// Een paar oefeningen van Jan, zodat "beste" en de kaart in de statistieken iets laten zien.
    static func oefenUitslagen() -> [OefenUitslag] {
        let rijen: [(OefenSoort, Int)] = [
            (.bobs27, 312), (.bobs27, 187), (.bobs27, 405), (.rondDeKlok, 71), (.rondDeKlok, 58),
            (.uitgooi, 6), (.uitgooi, 4), (.shanghai, 143), (.shanghai, 212), (.halveIt, 96), (.halveIt, 78),
        ]
        return rijen.enumerated().map { i, rij in
            OefenUitslag(datum: Date(timeIntervalSince1970: 1_796_000_000 - Double(i + 1) * 43_200),
                         naam: "Jan", soort: rij.0.rawValue, score: rij.1)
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
