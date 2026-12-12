import Foundation
import SwiftData

/// Een potje dat al een winnaar heeft maar nog niet bewaard is (bijvoorbeeld omdat de app op het eindscherm
/// werd afgesloten) mag niet verdwijnen als er een ander potje begint. Normaal wordt een potje bewaard vlak
/// voordat het sluit; daarom staat een afgerond potje dat nog openstaat altijd nog niet in de opslag.
enum Afronden {
    /// Bewaart het open X01- en Cricket-potje als het afgelopen is. Een toernooipotje komt weer in het toernooi,
    /// precies zoals "Terug naar het toernooi". Doet niets voor een potje dat nog bezig is.
    @MainActor
    static func bewaarAfgerondPotje(x01: SpelModel, cricket: CricketModel, toernooi: ToernooiModel,
                                    context: ModelContext) {
        if let spel = x01.spel, spel.stand.winnaar != nil {
            bewaarX01(spel, wedstrijd: x01.toernooiWedstrijd, toernooi: toernooi, context: context)
        }
        if let spel = cricket.spel, let u = Uitslag.van(spel) {
            context.insert(u)
            try? context.save()
        }
    }

    @MainActor
    private static func bewaarX01(_ spel: Spel, wedstrijd: Int?, toernooi: ToernooiModel, context: ModelContext) {
        if let wedstrijd, let t = toernooi.toernooi {
            Uitslag.bewaarToernooipotje(spel, toernooi: t.id, wedstrijd: wedstrijd, in: context)
            toernooi.verwerk(wedstrijd, spel)
        } else if let u = Uitslag.van(spel) {
            context.insert(u)
            try? context.save()
        }
    }
}
