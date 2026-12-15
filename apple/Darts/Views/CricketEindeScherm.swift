import SwiftUI

/// Na de laatste pijl van een Cricket-potje: winnaar, stand en marks per ronde, en verder met een revanche of klaar.
struct CricketEindeScherm: View {
    let spel: CricketSpel
    let revanche: () -> Void
    let klaar: () -> Void
    let terug: () -> Void

    var body: some View {
        let stand = spel.stand
        let namen = spel.instellingen.spelers
        let tabel = rijen(stand)
        ScrollView {
            VStack(spacing: 20) {
                Prijs()
                    .padding(.top, 24)
                if stand.winnaar != nil {
                    Text(titel(stand))
                        .font(.largeTitle.bold())
                        .multilineTextAlignment(.center)
                        .accessibilityIdentifier("winnaar")
                }
                Text(standTekst(stand))
                    .font(.title3)
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
                CijferKaart(namen: namen, rijen: tabel)
                knoppen
                DeelKnop(plaatje: deelPlaatje(stand, tabel))
                Button("Laatste pijl terugdraaien", action: terug)
                    .font(.footnote)
            }
            .padding()
        }
        .dartsAchtergrond()
    }

    private func titel(_ stand: CricketStand) -> String {
        guard let w = stand.winnaar else { return "Uitslag" }
        return "\(spel.instellingen.spelers[w]) wint!"
    }

    private func deelPlaatje(_ stand: CricketStand, _ rijen: [CijferRij]) -> DeelPotje {
        DeelPotje(titel: titel(stand), stand: standTekst(stand), namen: spel.instellingen.spelers, rijen: rijen)
    }

    private func rijen(_ stand: CricketStand) -> [CijferRij] {
        let n = spel.instellingen.spelers.count
        return CijferRij.cricket(marks: (0..<n).map { spel.marksPerRonde($0) }, legs: stand.legs, aantal: n)
    }

    private var knoppen: some View {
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

    private func standTekst(_ stand: CricketStand) -> String {
        stand.legs.map(String.init).joined(separator: " – ") + " in legs"
    }
}
