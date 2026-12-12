import SwiftUI
import SwiftData

// Alleen voor tests en schermafbeeldingen (`-dartsScherm …`); de echte app gebruikt dit niet.

/// Alleen voor de schermafbeelding `-dartsScherm uitslag-cricket`: het detail van de nieuwste Cricket-uitslag.
struct ProefCricketUitslag: View {
    @Query(sort: \Uitslag.datum, order: .reverse) private var uitslagen: [Uitslag]

    var body: some View {
        if let u = uitslagen.first(where: \.isCricket) {
            UitslagDetail(uitslag: u)
        } else {
            Color.clear
        }
    }
}
