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
        let rijen = CijferRij.rijen(spel: spel)
        NavigationStack {
            inhoud(stand, namen, rijen)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar(toernooi ? .hidden : .automatic, for: .navigationBar)
                .toolbar {
                    if !toernooi {
                        ToolbarItem(placement: .topBarTrailing) {
                            DeelKnop(plaatje: deelPlaatje(stand, rijen))
                        }
                    }
                }
        }
    }

    private func inhoud(_ stand: Stand, _ namen: [String], _ rijen: [CijferRij]) -> some View {
        ScrollView {
            VStack(spacing: 16) {
                Prijs()
                    .padding(.top, 4)
                if stand.winnaar != nil {
                    Text(titel(stand))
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
                Text(spelvormTekst)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .accessibilityIdentifier("eindeSpelvorm")
                CijferKaart(namen: namen, rijen: rijen)

                knoppen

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
            .tint(Color.knopGroen)
            .buttonBorderShape(.capsule)
            .controlSize(.large)
            .accessibilityIdentifier("terugNaarToernooi")
        } else {
            VStack(spacing: 12) {
                Button(action: revanche) {
                    Text("Revanche").font(.headline).frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .tint(Color.knopGroen)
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

    private var spelvormTekst: String {
        let i = spel.instellingen
        return Spelvorm.x01(startScore: i.startScore, doubleIn: i.doubleIn, sets: i.sets, legsPerSet: i.legsPerSet)
    }

    private func titel(_ stand: Stand) -> String {
        guard let w = stand.winnaar else { return "Uitslag" }
        if spel.aantal > 1 { return "\(spel.instellingen.spelers[w]) wint!" }
        return "Uitgegooid!"
    }

    private func deelPlaatje(_ stand: Stand, _ rijen: [CijferRij]) -> DeelPotje {
        let onderkop: String? = spel.aantal > 1 ? standTekst(stand) : nil
        return DeelPotje(titel: titel(stand), stand: onderkop, namen: spel.instellingen.spelers, rijen: rijen)
    }

    private func standTekst(_ stand: Stand) -> String {
        let getallen = spel.instellingen.sets > 1 ? stand.sets : stand.legsTotaal
        let soort = spel.instellingen.sets > 1 ? "sets" : "legs"
        return getallen.map(String.init).joined(separator: " – ") + " in " + soort
    }
}
