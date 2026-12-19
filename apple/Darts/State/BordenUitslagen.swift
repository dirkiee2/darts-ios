import Foundation
import SwiftData
import Observation

/// De leider bewaart elk gespeeld potje van het toernooi als `Uitslag`, ook die van andere borden,
/// zodat de statistieken kloppen. `Uitslag.bewaarToernooipotje` vervangt een eerdere rij van dezelfde wedstrijd,
/// dus vaker aanroepen kan geen kwaad; de bewaarder onthoudt wat hij al bewaard heeft om niet steeds te schrijven.
/// Gebruik de echte toestand van het toernooi, niet de getoonde kopie met de oude uitslag van een heropend potje:
/// die oude rij blijft staan tot de nieuwe uitslag binnen is.
@MainActor @Observable
final class BordenUitslagBewaarder {
    @ObservationIgnored private var toernooiID: UUID?
    @ObservationIgnored private var bewaard: [Int: Spel] = [:]

    func bewaar(_ t: Toernooi, in context: ModelContext) {
        if toernooiID != t.id {
            toernooiID = t.id
            bewaard = [:]
            // Wat al bewaard is (eerdere sessie) niet opnieuw schrijven: dat zou de datum veranderen.
            let rijen = (try? context.fetch(FetchDescriptor<Uitslag>())) ?? []
            let gedaan = Set(rijen.filter { $0.toernooiID == t.id }.compactMap(\.toernooiWedstrijd))
            for w in t.wedstrijden where gedaan.contains(w.id) {
                if let spel = w.spel { bewaard[w.id] = spel }
            }
        }
        for w in t.wedstrijden {
            guard let spel = w.spel, bewaard[w.id] != spel else { continue }
            Uitslag.bewaarToernooipotje(spel, toernooi: t.id, wedstrijd: w.id, in: context)
            bewaard[w.id] = spel
        }
    }
}
