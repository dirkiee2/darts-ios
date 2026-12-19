import Foundation
import SwiftData

/// De leider bewaart elk gespeeld potje van het toernooi als `Uitslag`, ook die van andere borden,
/// zodat de statistieken kloppen. `Uitslag.bewaarToernooipotje` vervangt een eerdere rij van dezelfde wedstrijd,
/// dus vaker aanroepen kan geen kwaad; de bewaarder onthoudt wat hij al bewaard heeft om niet steeds te schrijven.
/// Gebruik de echte toestand van het toernooi, niet de getoonde kopie met de oude uitslag van een heropend potje:
/// die oude rij blijft staan tot de nieuwe uitslag binnen is.
@MainActor
final class BordenUitslagBewaarder {
    private var toernooiID: UUID?
    private var bewaard: [Int: Spel] = [:]

    func bewaar(_ t: Toernooi, in context: ModelContext) {
        if toernooiID != t.id {
            toernooiID = t.id
            bewaard = [:]
        }
        for w in t.wedstrijden {
            guard let spel = w.spel, bewaard[w.id] != spel else { continue }
            Uitslag.bewaarToernooipotje(spel, toernooi: t.id, wedstrijd: w.id, in: context)
            bewaard[w.id] = spel
        }
    }
}
