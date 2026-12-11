import Foundation
import SwiftData

/// Voorbeeldgegevens voor tests en schermafbeeldingen: `-dartsProef leeg|twee|een|vier|einde|eindevier`.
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
}
