import SwiftUI

struct InvoerKeuze: View {
    @Environment(SpelModel.self) private var model
    @State private var wisselNaar: ScoreInvoer?
    @State private var vraagWissel = false

    var body: some View {
        menu
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
        .disabled(model.botDenkt)
        .confirmationDialog("Invoer wisselen?", isPresented: $vraagWissel, titleVisibility: .visible) {
            Button("Invoer wissen en wisselen", role: .destructive) {
                if let wisselNaar { model.zetScoreInvoer(wisselNaar, wisInvoer: true) }
            }
            .accessibilityIdentifier("wisselInvoer")
            Button("Annuleer", role: .cancel) {}
        } message: {
            Text("Alleen de invoer van deze beurt wordt gewist. De vorige beurten blijven staan.")
        }
    }

    private var knopTitel: String {
        switch model.scoreInvoer {
        case .totaal: return "Totaal"
        case .perPijl: return "Per pijl"
        case .finish: return "Bij finish"
        }
    }

    private var knopSymbool: String {
        switch model.scoreInvoer {
        case .totaal: return "number"
        case .perPijl: return "target"
        case .finish: return "flag.checkered"
        }
    }

    private var menu: some View {
        Menu {
            ForEach(ScoreInvoer.allCases, id: \.self) { keuze in
                Button {
                    kiesInvoer(keuze)
                } label: {
                    if keuze == model.scoreInvoer {
                        Label(keuze.titel, systemImage: "checkmark")
                    } else {
                        Text(keuze.titel)
                    }
                }
            }
        } label: {
            HStack(spacing: 4) {
                Image(systemName: knopSymbool)
                Text(knopTitel)
                Image(systemName: "chevron.down").font(.caption2.bold())
            }
            .font(.subheadline.weight(.medium))
            .foregroundStyle(Color.accentColor)
            .padding(.horizontal, 10)
            .frame(minHeight: 44)
            .background(Color.vlak, in: Capsule())
            .contentShape(Capsule())
        }
        .fixedSize()
        .accessibilityLabel("Invoer")
        .accessibilityValue(knopTitel)
        .accessibilityIdentifier("kiesInvoer")
    }

    private func kiesInvoer(_ keuze: ScoreInvoer) {
        guard keuze != model.scoreInvoer else { return }
        if model.heeftInvoer {
            wisselNaar = keuze
            vraagWissel = true
        } else {
            model.zetScoreInvoer(keuze)
        }
    }
}
