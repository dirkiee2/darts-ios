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
    /// Alleen bij Uitgooi-training: `UitgooiBereik.rawValue`. Records gelden per bereik.
    var bereik: String? = nil

    init(datum: Date = .now, naam: String, soort: String, score: Int, bereik: String? = nil) {
        self.datum = datum
        self.naam = naam
        self.soort = soort
        self.score = score
        self.bereik = bereik
    }

    /// De bewaarde oefeningen van deze naam in dit spel (bij Uitgooi-training: in dit bereik).
    static func rijen(_ soort: OefenSoort, naam: String, bereik: UitgooiBereik? = nil,
                      in lijst: [OefenUitslag]) -> [OefenUitslag] {
        let k = Statistiek.sleutel(naam)
        return lijst.filter {
            $0.soort == soort.rawValue && Statistiek.sleutel($0.naam) == k
                && (soort != .uitgooi || $0.bereik == bereik?.rawValue)
        }
    }

    /// Beste score van deze naam in dit spel; `nil` als hij het nog niet speelde. Rond de klok: de laagste.
    static func beste(_ soort: OefenSoort, naam: String, bereik: UitgooiBereik? = nil,
                      in lijst: [OefenUitslag]) -> Int? {
        let scores = rijen(soort, naam: naam, bereik: bereik, in: lijst).map(\.score)
        return soort.hogerIsBeter ? scores.max() : scores.min()
    }

    /// Het bereik waarin deze naam Uitgooi-training het laatst speelde.
    static func laatsteBereik(naam: String, in lijst: [OefenUitslag]) -> UitgooiBereik? {
        let k = Statistiek.sleutel(naam)
        return lijst.filter { $0.soort == OefenSoort.uitgooi.rawValue && Statistiek.sleutel($0.naam) == k }
            .sorted { $0.datum > $1.datum }
            .lazy.compactMap { $0.bereik.flatMap(UitgooiBereik.init(rawValue:)) }.first
    }

    /// Is `score` strikt beter dan het beste tot nu toe? Zonder eerdere score is er niets te verbeteren.
    static func verbetert(_ soort: OefenSoort, score: Int, beste: Int?) -> Bool {
        guard let beste else { return false }
        return soort.hogerIsBeter ? score > beste : score < beste
    }
}
