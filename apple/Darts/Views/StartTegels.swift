import SwiftUI

struct StartTegel: Identifiable {
    let titel: String
    let symbool: String
    let id: String
    let actie: () -> Void
}

/// Raster van gelijke kaarten onder "Nieuw potje": twee per rij, symbool boven, titel eronder.
/// Bij grote tekst passen twee naast elkaar niet meer; dan staan ze onder elkaar.
struct StartTegels: View {
    let tegels: [StartTegel]
    @Environment(\.dynamicTypeSize) private var tekstgrootte

    var body: some View {
        if tekstgrootte >= .xxLarge {
            VStack(spacing: 12) {
                ForEach(tegels) { tegel in
                    knop(tegel) {
                        HStack(spacing: 14) {
                            symbool(tegel)
                            Text(tegel.titel).font(.headline).lineLimit(1)
                            Spacer(minLength: 0)
                        }
                    }
                }
            }
        } else {
            VStack(spacing: 12) {
                ForEach(rijen.indices, id: \.self) { r in
                    HStack(spacing: 12) {
                        ForEach(rijen[r]) { tegel in
                            knop(tegel) {
                                VStack(spacing: 8) {
                                    symbool(tegel)
                                    Text(tegel.titel)
                                        .font(.subheadline.weight(.medium))
                                        .lineLimit(1)
                                        .minimumScaleFactor(0.8)
                                }
                                .frame(maxWidth: .infinity)
                            }
                        }
                    }
                }
            }
        }
    }

    /// De tegels in rijen van twee.
    private var rijen: [[StartTegel]] {
        stride(from: 0, to: tegels.count, by: 2).map { Array(tegels[$0..<min($0 + 2, tegels.count)]) }
    }

    private func symbool(_ tegel: StartTegel) -> some View {
        Image(systemName: tegel.symbool)
            .font(.title2)
            .frame(width: 30, height: 30)
            .foregroundStyle(Color.accentColor)
    }

    private func knop<Inhoud: View>(_ tegel: StartTegel, @ViewBuilder inhoud: () -> Inhoud) -> some View {
        Button(action: tegel.actie) {
            inhoud()
                .kaartStijl(tekstgrootte >= .xxLarge ? 16 : 12)
                .contentShape(Rectangle())
        }
        .buttonStyle(DrukStijl())
        .tint(.primary)
        .accessibilityIdentifier(tegel.id)
    }
}
