import SwiftUI

extension View {
    /// "Bewaren lukte niet". Op een eindscherm aan het blad zelf hangen, anders zit de melding eronder.
    func bewaarMislukt(_ toon: Binding<Bool>) -> some View {
        alert("Bewaren lukte niet", isPresented: toon) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("Je uitslag is nog niet bewaard. Maak wat ruimte vrij op je iPhone en probeer het opnieuw.")
        }
    }
}

/// Kaart op het beginscherm als de opslag niet open ging.
struct GeenOpslagKaart: View {
    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(Color.orange)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                Text("Bewaren werkt nu niet").font(.headline)
                Text("Je kunt gewoon spelen, maar uitslagen worden niet onthouden. Sluit de app en open hem opnieuw.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .kaartStijl()
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("geenOpslag")
    }
}

/// Kaart op het beginscherm zolang een uitslag nog wacht om bewaard te worden.
struct WachtendeUitslagKaart: View {
    let opnieuw: () -> Void

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(Color.orange)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 8) {
                Text("Een uitslag is nog niet bewaard").font(.headline)
                Text("Maak wat ruimte vrij op je iPhone en laat Darts open staan.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                Button("Probeer opnieuw", action: opnieuw)
                    .buttonStyle(.bordered)
                    .buttonBorderShape(.capsule)
                    .accessibilityIdentifier("opnieuwBewaren")
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .kaartStijl()
    }
}
