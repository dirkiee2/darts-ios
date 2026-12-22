import SwiftUI

/// Na het laatste leven: winnaar, de eindvolgorde, en verder met een revanche of klaar.
struct KillerEindeScherm: View {
    let spel: KillerSpel
    let revanche: () -> Void
    let klaar: () -> Void
    let terug: () -> Void

    var body: some View {
        let stand = spel.stand
        let namen = spel.instellingen.spelers
        let volgorde = stand.eindvolgorde
        NavigationStack {
            inhoud(stand, namen, volgorde)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .topBarTrailing) {
                        DeelKnop(plaatje: DeelKiller(titel: titel(stand), onderkop: onderkop, namen: namen, volgorde: volgorde))
                    }
                }
        }
    }

    private func inhoud(_ stand: KillerStand, _ namen: [String], _ volgorde: [Int]) -> some View {
        ScrollView {
            VStack(spacing: 16) {
                Prijs()
                    .padding(.top, 4)
                Text(titel(stand))
                    .font(.largeTitle.bold())
                    .multilineTextAlignment(.center)
                    .accessibilityIdentifier("winnaar")
                Text(onderkop)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .accessibilityIdentifier("eindeSpelvorm")
                EindstandKaart(namen: namen, volgorde: volgorde, id: "killerEindstandKaart")
                knoppen
                Button("Laatste pijl terugdraaien", action: terug)
                    .font(.footnote)
                    .accessibilityIdentifier("terug")
            }
            .padding()
        }
        .dartsAchtergrond()
    }

    private func titel(_ stand: KillerStand) -> String {
        guard let w = stand.winnaar else { return "Uitslag" }
        return "\(spel.instellingen.spelers[w]) wint!"
    }

    private var onderkop: String {
        "Killer · \(spel.instellingen.spelers.count) spelers"
    }

    private var knoppen: some View {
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

/// Plaatje van een afgelopen Killer-potje: de eindvolgorde.
struct DeelKiller: View {
    let titel: String
    let onderkop: String
    let namen: [String]
    let volgorde: [Int]

    var body: some View {
        DeelKader(titel: titel, onderkop: onderkop) {
            EindstandKaart(namen: namen, volgorde: volgorde, id: "killerEindstandKaart")
        }
    }
}
