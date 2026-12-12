import SwiftUI
import SwiftData

/// Na afloop: je score, je beste en, als het zo is, een nieuw record. De score wordt hier bewaard.
struct OefenEindeScherm: View {
    @Environment(SpelModel.self) private var spelModel
    @Environment(\.modelContext) private var context
    let model: OefenModel
    let opnieuw: () -> Void
    let klaar: () -> Void

    @State private var recordTik = 0

    var body: some View {
        VStack(spacing: 20) {
            Spacer(minLength: 8)
            VStack(spacing: 6) {
                Text(model.soort.naam).font(.headline).foregroundStyle(.secondary)
                Text(Opmaak.oefenScore(model.soort, model.score))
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
                .accessibilityIdentifier("nogEenKeer")
                Button(action: klaar) {
                    Text("Klaar").font(.headline).frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                .accessibilityIdentifier("oefenKlaar")
            }
            .buttonBorderShape(.capsule)
            .controlSize(.large)
        }
        .padding()
        .dartsAchtergrond()
        .presentationDetents([.medium])
        .sensoryFeedback(.success, trigger: recordTik)
        .onAppear(perform: bewaar)
    }

    @ViewBuilder private var besteRegel: some View {
        if model.isRecord {
            VStack(spacing: 4) {
                Text("Nieuw record!").font(.title2.bold()).foregroundStyle(Color.accentColor)
                    .accessibilityIdentifier("nieuwRecord")
                if let eerder = model.eerder {
                    Text("Vorige beste: \(Opmaak.oefenScore(model.soort, eerder))")
                        .font(.subheadline).foregroundStyle(.secondary)
                }
            }
        } else if let eerder = model.eerder {
            Text("Beste: \(Opmaak.oefenScore(model.soort, eerder))")
                .font(.title3.weight(.semibold))
        } else {
            Text("Je eerste score").font(.title3.weight(.semibold))
        }
    }

    /// Bewaart de score één keer; alleen dan hoort het feestje bij een record.
    private func bewaar() {
        guard model.bewaar(in: context), model.isRecord else { return }
        recordTik += 1
        spelModel.zeg("Nieuw record!")
    }
}
