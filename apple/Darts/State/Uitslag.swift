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
    // Cijfers van latere versies; oude uitslagen hebben ze niet (lege lijst, dan "–").
    var eersteNegen: [Double] = []
    var honderdPlus: [Int] = []
    var honderdVeertigPlus: [Int] = []
    var besteLeg: [Int] = [] // 0 = geen gewonnen leg
    var uitgooiKansen: [Int] = []
    var uitgooiBenut: [Int] = []
    // Hoort dit potje bij een toernooi? Oude uitslagen hebben dit niet (nil).
    var toernooiID: UUID? = nil
    var toernooiWedstrijd: Int? = nil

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
    static func van(_ spel: Spel, toernooi: UUID? = nil, wedstrijd: Int? = nil,
                    datum: Date = .now) -> Uitslag? {
        let stand = spel.stand
        guard let winnaar = stand.winnaar else { return nil }
        let r = 0..<spel.aantal
        let u = Uitslag(datum: datum, namen: spel.instellingen.spelers, winnaar: winnaar,
                  sets: stand.sets, legs: stand.legsTotaal,
                  gemiddeldes: r.map { spel.gemiddelde($0) },
                  hoogste: r.map { spel.hoogste($0) },
                  honderdTachtigs: r.map { spel.honderdTachtigs($0) },
                  hoogsteUitgooi: r.map { spel.hoogsteUitgooi($0) },
                  setsNodig: spel.instellingen.sets, legsPerSet: spel.instellingen.legsPerSet,
                  startScore: spel.instellingen.startScore, doubleIn: spel.instellingen.doubleIn)
        u.eersteNegen = r.map { spel.eersteNegen($0) }
        u.honderdPlus = r.map { spel.aantalTussen($0, 100...139) }
        u.honderdVeertigPlus = r.map { spel.aantalTussen($0, 140...179) }
        u.besteLeg = r.map { spel.besteLeg($0) ?? 0 }
        let kansen = r.map { spel.uitgooiKansen($0) }
        u.uitgooiKansen = kansen.map(\.kansen)
        u.uitgooiBenut = kansen.map(\.benut)
        u.toernooiID = toernooi
        u.toernooiWedstrijd = wedstrijd
        return u
    }

    /// "2–1" in sets, of in legs als er alleen legs gespeeld zijn.
    var standTekst: String {
        let getallen = setsNodig > 1 ? sets : legs
        return getallen.map(String.init).joined(separator: "–")
    }
}
