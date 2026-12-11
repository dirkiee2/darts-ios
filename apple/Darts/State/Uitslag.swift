import Foundation
import SwiftData

/// Een afgelopen potje, bewaard op het toestel.
@Model
final class Uitslag {
    var datum: Date
    var namen: [String]
    var winnaar: Int
    var sets: [Int]
    var legs: [Int]
    var gemiddeldes: [Double]
    var hoogste: [Int]
    var honderdTachtigs: [Int]
    var hoogsteUitgooi: [Int]
    var setsNodig: Int
    var legsPerSet: Int
    // Standaardwaarden, zodat uitslagen van vóór 301/701 en double-in gewoon blijven laden.
    var startScore: Int = 501
    var doubleIn: Bool = false

    init(datum: Date, namen: [String], winnaar: Int, sets: [Int], legs: [Int], gemiddeldes: [Double],
         hoogste: [Int], honderdTachtigs: [Int], hoogsteUitgooi: [Int], setsNodig: Int, legsPerSet: Int,
         startScore: Int = 501, doubleIn: Bool = false) {
        self.datum = datum
        self.namen = namen
        self.winnaar = winnaar
        self.sets = sets
        self.legs = legs
        self.gemiddeldes = gemiddeldes
        self.hoogste = hoogste
        self.honderdTachtigs = honderdTachtigs
        self.hoogsteUitgooi = hoogsteUitgooi
        self.setsNodig = setsNodig
        self.legsPerSet = legsPerSet
        self.startScore = startScore
        self.doubleIn = doubleIn
    }

    /// Uitslag van een gewonnen potje; `nil` als het nog niet klaar is.
    static func van(_ spel: Spel, datum: Date = .now) -> Uitslag? {
        let stand = spel.stand
        guard let winnaar = stand.winnaar else { return nil }
        let r = 0..<spel.aantal
        return Uitslag(datum: datum, namen: spel.instellingen.spelers, winnaar: winnaar,
                  sets: stand.sets, legs: stand.legsTotaal,
                  gemiddeldes: r.map { spel.gemiddelde($0) },
                  hoogste: r.map { spel.hoogste($0) },
                  honderdTachtigs: r.map { spel.honderdTachtigs($0) },
                  hoogsteUitgooi: r.map { spel.hoogsteUitgooi($0) },
                  setsNodig: spel.instellingen.sets, legsPerSet: spel.instellingen.legsPerSet,
                  startScore: spel.instellingen.startScore, doubleIn: spel.instellingen.doubleIn)
    }

    /// "2–1" in sets, of in legs als er alleen legs gespeeld zijn.
    var standTekst: String {
        let getallen = setsNodig > 1 ? sets : legs
        return getallen.map(String.init).joined(separator: "–")
    }
}
