import SwiftUI

/// Na afloop: je score, je beste en, als het zo is, een nieuw record. Bewaren gebeurt pas bij
/// "Nog een keer" of "Klaar"; met "Laatste … terugdraaien" ga je terug en wordt niets bewaard.
struct OefenEindeScherm: View {
    let einde: OefenEinde
    let opnieuw: () -> Void
    let klaar: () -> Void
    let ongedaan: () -> Void

    var body: some View {
        VStack(spacing: 20) {
            Spacer(minLength: 8)
            VStack(spacing: 6) {
                Text(titel).font(.headline).foregroundStyle(.secondary)
                Text(Opmaak.oefenScore(einde.soort, einde.score))
                    .font(.system(size: 76, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                    .accessibilityIdentifier("oefenEindScore")
            }
            besteRegel
            Spacer(minLength: 8)
            VStack(spacing: 12) {
                Button(action: opnieuw) {
                    Text("Nog een keer").font(.headline).frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .tint(Color.knopGroen)
                .accessibilityIdentifier("nogEenKeer")
                Button(action: klaar) {
                    Text("Klaar").font(.headline).foregroundStyle(.primary).frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                .tint(Color(UIColor.systemGray))
                .accessibilityIdentifier("oefenKlaar")
                Button(einde.soort.terugdraaien, action: ongedaan)
                    .font(.subheadline)
                    .accessibilityIdentifier("oefenEindeOngedaan")
            }
            .buttonBorderShape(.capsule)
            .controlSize(.large)
        }
        .padding()
        .dartsAchtergrond()
        .presentationDetents([.medium, .large])
    }

    private var titel: String {
        einde.soort == .uitgooi ? "\(einde.soort.naam) · \(einde.bereik.titel)" : einde.soort.naam
    }

    @ViewBuilder private var besteRegel: some View {
        if einde.isRecord, let eerder = einde.eerder {
            VStack(spacing: 4) {
                HStack(spacing: 6) {
                    Image(systemName: "medal.fill").foregroundStyle(Color.goud).accessibilityHidden(true)
                    Text("Nieuw record!").foregroundStyle(Color.accentColor)
                        .accessibilityIdentifier("nieuwRecord")
                }
                .font(.title2.bold())
                Text("Vorige beste: \(Opmaak.oefenScore(einde.soort, eerder))")
                    .font(.subheadline).foregroundStyle(.secondary)
            }
        } else if let eerder = einde.eerder {
            Text("Beste: \(Opmaak.oefenScore(einde.soort, eerder))")
                .font(.title3.weight(.semibold))
        } else {
            Text("Je eerste score").font(.title3.weight(.semibold))
                .accessibilityIdentifier("eersteScore")
        }
    }
}
