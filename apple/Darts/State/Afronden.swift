import Foundation
import SwiftData

/// Een potje dat al een winnaar heeft maar nog niet bewaard is (bijvoorbeeld omdat de app op het eindscherm
/// werd afgesloten) mag niet verdwijnen als er een ander potje begint. Normaal wordt een potje bewaard vlak
/// voordat het sluit; daarom staat een afgerond potje dat nog openstaat altijd nog niet in de opslag.
enum Afronden {
    /// Bewaart het open X01- en Cricket-potje als het afgelopen is. Een toernooipotje komt weer in het toernooi,
    /// precies zoals "Terug naar het toernooi". Een potje dat nog bezig is blijft staan (een lopend potje van het toernooi
    /// op meerdere borden wordt wel vrijgegeven: de aanroepers vervangen het).
    @MainActor
    static func bewaarAfgerondPotje(x01: SpelModel, cricket: CricketModel, toernooi: ToernooiModel,
                                    context: ModelContext, borden: BordenModel? = nil) {
        if let spel = x01.spel, spel.stand.winnaar != nil {
            bewaarX01(spel, wedstrijd: x01.toernooiWedstrijd, toernooi: toernooi, context: context, borden: borden)
        } else if let borden, borden.rol != .geen, let wedstrijd = x01.toernooiWedstrijd {
            // Een lopend potje van het toernooi op meerdere borden wordt vervangen: geef het vrij.
            borden.stopPotje(wedstrijd)
        }
        if let spel = cricket.spel, let u = Uitslag.van(spel) {
            Bewaren.voer(context, bijFout: .wachten) { context.insert(u) }
        }
    }

    @MainActor
    private static func bewaarX01(_ spel: Spel, wedstrijd: Int?, toernooi: ToernooiModel, context: ModelContext,
                                  borden: BordenModel?) {
        if let wedstrijd, let borden, borden.rol == .deelnemer {
            // Een meedoende telefoon bewaart zelf niets; de leider bewaart de uitslag.
            borden.potjeKlaar(wedstrijd, spel)
        } else if let wedstrijd, let t = toernooi.toernooi {
            Uitslag.bewaarToernooipotje(spel, toernooi: t.id, wedstrijd: wedstrijd, in: context)
            toernooi.verwerk(wedstrijd, spel)
            if let borden, borden.rol == .leider { borden.potjeKlaar(wedstrijd, spel) }
        } else if wedstrijd != nil {
            // Het toernooi is weg (bijvoorbeeld door de leider gestopt): de leider heeft de uitslag, hier niets bewaren.
        } else if let u = Uitslag.van(spel) {
            Bewaren.voer(context, bijFout: .wachten) { context.insert(u) }
        }
    }
}
