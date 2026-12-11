import SwiftUI
import UIKit

// Vormgeving zoals de Poule-app: gegroepeerde systeemachtergrond met effen kaarten
// (ronde hoeken zonder rand of schaduw). Glas alleen voor wat erboven zweeft.

enum KaartHoek {
    static let buiten: CGFloat = 26
    static let binnen: CGFloat = 14
    static let klein: CGFloat = 10
}

extension Color {
    /// Kaart: zoals een groep in Instellingen.
    static let kaart = Color(UIColor.secondarySystemGroupedBackground)
    /// Rustig vlak binnen een kaart.
    static let vlak = Color(UIColor.tertiarySystemFill)
    static let lijn = Color(UIColor.separator)
}

extension View {
    func kaartStijl(_ ruimte: CGFloat = 16) -> some View {
        padding(ruimte)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.kaart, in: RoundedRectangle(cornerRadius: KaartHoek.buiten, style: .continuous))
    }

    func dartsAchtergrond() -> some View {
        background(Color(UIColor.systemGroupedBackground).ignoresSafeArea())
    }
}

/// Kopje boven een groep, als gewone zin.
struct Bovenkop: View {
    let tekst: String
    init(_ tekst: String) { self.tekst = tekst }
    var body: some View {
        Text(tekst).font(.title3.weight(.semibold))
    }
}

/// Subtiele drukfeedback voor tikbare vlakken.
struct DrukStijl: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .opacity(configuration.isPressed ? 0.6 : 1)
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

enum Opmaak {
    static func gemiddelde(_ g: Double) -> String {
        g.formatted(.number.precision(.fractionLength(1)))
    }

    static func legsEnSets(legs: Int, sets: Int, metSets: Bool) -> String {
        metSets ? "Sets \(sets) · Legs \(legs)" : "Legs \(legs)"
    }
}

/// Een rij in het overzicht van cijfers.
struct CijferRij: Identifiable {
    let label: String
    let waarden: [String]
    var id: String { label }

    static func rijen(gemiddeldes: [Double], legs: [Int], hoogste: [Int], tachtig: [Int], uit: [Int]) -> [CijferRij] {
        [
            CijferRij(label: "Gemiddelde", waarden: gemiddeldes.map(Opmaak.gemiddelde)),
            CijferRij(label: "Legs gewonnen", waarden: legs.map(String.init)),
            CijferRij(label: "Hoogste beurt", waarden: hoogste.map(String.init)),
            CijferRij(label: "180's", waarden: tachtig.map(String.init)),
            CijferRij(label: "Hoogste uitgooi", waarden: uit.map { $0 == 0 ? "–" : String($0) }),
        ]
    }
}

/// Kaart met cijfers per speler (naast elkaar).
struct CijferKaart: View {
    let namen: [String]
    let rijen: [CijferRij]

    var body: some View {
        let smal = namen.count > 2
        Grid(alignment: .leading, horizontalSpacing: smal ? 8 : 12, verticalSpacing: 10) {
            if namen.count > 1 {
                GridRow {
                    Color.clear.gridCellUnsizedAxes([.horizontal, .vertical])
                    ForEach(namen.indices, id: \.self) { i in
                        Text(namen[i]).font(.subheadline.weight(.semibold)).lineLimit(1)
                            .minimumScaleFactor(0.7)
                            .gridColumnAlignment(.trailing)
                    }
                }
                Divider()
            }
            ForEach(rijen) { rij in
                GridRow {
                    Text(rij.label).foregroundStyle(.secondary)
                        .font(smal ? .subheadline : .body)
                        .lineLimit(1).minimumScaleFactor(0.8)
                    ForEach(rij.waarden.indices, id: \.self) { i in
                        Text(rij.waarden[i]).monospacedDigit().fontWeight(.semibold)
                            .gridColumnAlignment(.trailing)
                    }
                }
            }
        }
        .kaartStijl()
    }
}
