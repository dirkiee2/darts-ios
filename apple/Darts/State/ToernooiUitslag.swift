import Foundation
import SwiftData

/// Een afgelopen toernooi, bewaard op het toestel. De potjes zelf staan als `Uitslag` met hetzelfde `toernooiID`.
@Model
final class ToernooiUitslag {
    var id: UUID
    var datum: Date
    var namen: [String]
    /// Eindstand als speler-indexen: eerst de winnaar, dan de finalist, dan de rest.
    var volgorde: [Int]
    var startScore: Int
    // Standaardwaarden, zodat de opslag altijd laadt.
    var pouleBestOf: Int = 3
    var naPoule: String = "finale"
    var knockoutBestOf: Int = 5
    var aantalWedstrijden: Int = 0

    init(id: UUID, datum: Date, namen: [String], volgorde: [Int], startScore: Int,
         pouleBestOf: Int = 3, naPoule: String = "finale", knockoutBestOf: Int = 5,
         aantalWedstrijden: Int = 0) {
        self.id = id
        self.datum = datum
        self.namen = namen
        self.volgorde = volgorde
        self.startScore = startScore
        self.pouleBestOf = pouleBestOf
        self.naPoule = naPoule
        self.knockoutBestOf = knockoutBestOf
        self.aantalWedstrijden = aantalWedstrijden
    }

    /// Uitslag van een afgelopen toernooi; `nil` als het nog niet klaar is.
    static func van(_ t: Toernooi, datum: Date = .now) -> ToernooiUitslag? {
        guard t.klaar else { return nil }
        return ToernooiUitslag(id: t.id, datum: datum, namen: t.spelers, volgorde: eindstand(t),
                               startScore: t.startScore, pouleBestOf: t.pouleBestOf,
                               naPoule: t.naPoule.rawValue, knockoutBestOf: t.knockoutBestOf,
                               aantalWedstrijden: t.wedstrijden.count)
    }

    private static func eindstand(_ t: Toernooi) -> [Int] {
        let poule = t.stand.map(\.speler)
        guard t.naPoule != .niets, let finale = t.wedstrijden.last, let w = finale.winnaar,
              let a = finale.a, let b = finale.b else { return poule }
        var top = [w, w == a ? b : a]
        if t.naPoule == .halveFinales {
            let verliezers = t.wedstrijden.filter { $0.fase == .halveFinale }.compactMap(verliezer)
            top += poule.filter { verliezers.contains($0) }
        }
        return top + poule.filter { !top.contains($0) }
    }

    private static func verliezer(_ w: Wedstrijd) -> Int? {
        guard let a = w.a, let b = w.b, let wie = w.winnaar else { return nil }
        return wie == a ? b : a
    }
}
