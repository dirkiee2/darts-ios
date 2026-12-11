import SwiftUI

struct StartTegel: Identifiable {
    let titel: String
    let symbool: String
    let id: String
    let actie: () -> Void
}

/// Rij van gelijke kaarten onder "Nieuw potje": symbool boven, titel eronder.
struct StartTegels: View {
    let tegels: [StartTegel]

    var body: some View {
        HStack(spacing: 12) {
            ForEach(tegels) { tegel in
                Button(action: tegel.actie) {
                    VStack(spacing: 8) {
                        Image(systemName: tegel.symbool)
                            .font(.title2)
                            .frame(height: 30)
                            .foregroundStyle(Color.accentColor)
                        Text(tegel.titel)
                            .font(.subheadline.weight(.medium))
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    }
                    .frame(maxWidth: .infinity)
                    .kaartStijl()
                    .contentShape(Rectangle())
                }
                .buttonStyle(DrukStijl())
                .tint(.primary)
                .accessibilityIdentifier(tegel.id)
            }
        }
    }
}
