import SwiftUI

/// Na het laatste pijltje: winnaar, stand en cijfers, en verder met een revanche of klaar.
struct EindeScherm: View {
    let spel: Spel
    let revanche: () -> Void
    let klaar: () -> Void
    let terug: () -> Void

    var body: some View {
        let stand = spel.stand
        let namen = spel.instellingen.spelers
        let r = 0..<spel.aantal
        ScrollView {
            VStack(spacing: 20) {
                Image(systemName: "trophy.fill")
                    .font(.system(size: 56))
                    .foregroundStyle(Color(UIColor.systemYellow))
                    .padding(.top, 24)
                if let w = stand.winnaar {
                    Text(spel.aantal > 1 ? "\(namen[w]) wint!" : "Uitgegooid!")
                        .font(.largeTitle.bold())
                        .multilineTextAlignment(.center)
                        .accessibilityIdentifier("winnaar")
                }
                if spel.aantal > 1 {
                    Text(standTekst(stand))
                        .font(.title3)
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                }
                CijferKaart(namen: namen, rijen: CijferRij.rijen(
                    gemiddeldes: r.map { spel.gemiddelde($0) },
                    legs: stand.legsTotaal,
                    hoogste: r.map { spel.hoogste($0) },
                    tachtig: r.map { spel.honderdTachtigs($0) },
                    uit: r.map { spel.hoogsteUitgooi($0) }))

                VStack(spacing: 12) {
                    Button(action: revanche) {
                        Text("Revanche").font(.headline).frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .accessibilityIdentifier("revanche")
                    Button(action: klaar) {
                        Text("Klaar").font(.headline).frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)
                    .accessibilityIdentifier("klaar")
                }
                .buttonBorderShape(.capsule)
                .controlSize(.large)

                Button("Laatste beurt terugdraaien", action: terug)
                    .font(.footnote)
            }
            .padding()
        }
        .dartsAchtergrond()
    }

    private func standTekst(_ stand: Stand) -> String {
        let getallen = spel.instellingen.sets > 1 ? stand.sets : stand.legsTotaal
        let soort = spel.instellingen.sets > 1 ? "sets" : "legs"
        return getallen.map(String.init).joined(separator: " – ") + " in " + soort
    }
}
