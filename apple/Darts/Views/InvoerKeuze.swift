import SwiftUI

struct InvoerKeuze: View {
    @Environment(SpelModel.self) private var model
    @State private var wisselNaar: ScoreInvoer?
    @State private var vraagWissel = false

    var body: some View {
        HStack(spacing: 6) {
            menu
            Toggle("Per pijl", isOn: schakelaar)
                .labelsHidden()
                .accessibilityLabel(model.scoreInvoer == .finish ? "Per pijl bij een finish" : "Per pijl")
                .accessibilityIdentifier("perPijl")
        }
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
        .fixedSize()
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

    private var schakelaar: Binding<Bool> {
        Binding(get: { model.scoreInvoer != .totaal }, set: { aan in
            kiesInvoer(aan ? .perPijl : .totaal)
        })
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
                Text(model.scoreInvoer == .finish ? "Bij finish" : "Per pijl")
                Image(systemName: "chevron.down").font(.caption2.bold())
            }
            .font(.subheadline.weight(.medium))
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .accessibilityLabel("Invoer kiezen")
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
