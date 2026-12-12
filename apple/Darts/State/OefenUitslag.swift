import Foundation
import SwiftData

/// Een afgemaakte oefening, bewaard op het toestel.
@Model
final class OefenUitslag {
    var datum: Date
    var naam: String
    /// `OefenSoort.rawValue`.
    var soort: String
    var score: Int

    init(datum: Date = .now, naam: String, soort: String, score: Int) {
        self.datum = datum
        self.naam = naam
        self.soort = soort
        self.score = score
    }

    /// Beste score van deze naam in dit spel; `nil` als hij het nog niet speelde. Rond de klok: de laagste.
    static func beste(_ soort: OefenSoort, naam: String, in lijst: [OefenUitslag]) -> Int? {
        let k = Statistiek.sleutel(naam)
        let scores = lijst.filter { $0.soort == soort.rawValue && Statistiek.sleutel($0.naam) == k }.map(\.score)
        return soort.hogerIsBeter ? scores.max() : scores.min()
    }

    /// Is `score` strikt beter dan het beste tot nu toe? Zonder eerdere score is er niets te verbeteren.
    static func verbetert(_ soort: OefenSoort, score: Int, beste: Int?) -> Bool {
        guard let beste else { return false }
        return soort.hogerIsBeter ? score > beste : score < beste
    }
}
