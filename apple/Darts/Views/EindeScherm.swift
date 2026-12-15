import SwiftUI

/// Na het laatste pijltje: winnaar, stand en cijfers, en verder met een revanche of klaar.
struct EindeScherm: View {
    let spel: Spel
    /// Een potje uit het toernooi: één knop terug naar het toernooi in plaats van Revanche en Klaar.
    var toernooi: Bool = false
    let revanche: () -> Void
    let klaar: () -> Void
    let terug: () -> Void
    var terugTekst = "Laatste beurt terugdraaien"
    var naarToernooi: () -> Void = {}

    var body: some View {
        let stand = spel.stand
        let namen = spel.instellingen.spelers
        ScrollView {
            VStack(spacing: 20) {
                Prijs()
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
                CijferKaart(namen: namen, rijen: CijferRij.rijen(spel: spel))

                knoppen
                if !toernooi {
                    DeelKnop(plaatje: DeelX01(
                        titel: stand.winnaar.map { spel.aantal > 1 ? "\(namen[$0]) wint!" : "Uitgegooid!" } ?? "Uitslag",
                        stand: spel.aantal > 1 ? standTekst(stand) : nil,
                        namen: namen, rijen: CijferRij.rijen(spel: spel)))
                }

                Button(terugTekst, action: terug)
                    .font(.footnote)
            }
            .padding()
        }
        .dartsAchtergrond()
    }

    @ViewBuilder private var knoppen: some View {
        if toernooi {
            Button(action: naarToernooi) {
                Text("Terug naar het toernooi").font(.headline).frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .buttonBorderShape(.capsule)
            .controlSize(.large)
            .accessibilityIdentifier("terugNaarToernooi")
        } else {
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
        }
    }

    private func standTekst(_ stand: Stand) -> String {
        let getallen = spel.instellingen.sets > 1 ? stand.sets : stand.legsTotaal
        let soort = spel.instellingen.sets > 1 ? "sets" : "legs"
        return getallen.map(String.init).joined(separator: " – ") + " in " + soort
    }
}
