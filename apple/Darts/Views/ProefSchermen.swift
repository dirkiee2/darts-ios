import SwiftUI
import SwiftData

// Alleen voor tests en schermafbeeldingen (`-dartsScherm …`); de echte app gebruikt dit niet.

/// Alleen voor de schermafbeeldingen `-dartsScherm uitslag-cricket` en `uitslag`: het detail van de
/// nieuwste Cricket-uitslag, of van de nieuwste X01-uitslag.
struct ProefUitslag: View {
    let cricket: Bool
    @Query(sort: \Uitslag.datum, order: .reverse) private var uitslagen: [Uitslag]

    var body: some View {
        if let u = uitslagen.first(where: { $0.isCricket == cricket }) {
            UitslagBestemming(item: .potje(u))
        } else {
            Color.clear
        }
    }
}
