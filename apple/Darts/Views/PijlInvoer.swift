import SwiftUI

/// X01 per pijl. De buitenste en binnenste bull hebben elk een eigen waarde.
struct PijlInvoer: View {
    @Environment(SpelModel.self) private var model
    let spel: Spel

    private let keuzes = ["Enkel", "Dubbel", "Treble"]

    var body: some View {
        VStack(spacing: 5) {
            tussenstand
            HStack(spacing: 4) {
                ForEach(1...3, id: \.self) { keer in
                    soort(keer)
                }
            }
            .background(Color.kaart, in: RoundedRectangle(cornerRadius: KaartHoek.binnen))
            ForEach(0..<4, id: \.self) { rij in
                HStack(spacing: 6) {
                    ForEach(1...5, id: \.self) { kolom in
                        let vak = rij * 5 + kolom
                        knop(vak, keer: model.keer, titel: voorvoegsel + String(vak),
                             label: "\(keuzes[model.keer - 1]) \(vak)")
                    }
                }
            }
            HStack(spacing: 6) {
                knop(25, keer: 1, titel: "25", label: "Buitenste bull, 25 punten")
                knop(25, keer: 2, titel: "Bull 50", label: "Bull, 50 punten")
                knop(0, keer: 1, titel: "Mis", label: "Mis")
            }
        }
        .disabled(model.botDenkt)
        .opacity(model.botDenkt ? 0.4 : 1)
        .sensoryFeedback(.selection, trigger: spel.worpen)
    }

    private var voorvoegsel: String {
        model.keer == 3 ? "T" : (model.keer == 2 ? "D" : "")
    }

    private var tussenstand: some View {
        let worpen = spel.worpen
        return HStack(spacing: 6) {
            ForEach(0..<3, id: \.self) { i in
                Text(i < worpen.count ? worpen[i].tekst : "–")
                    .foregroundStyle(i < worpen.count ? Color.primary : Color.secondary)
                    .frame(maxWidth: .infinity, minHeight: 32)
                    .background(Color.vlak, in: RoundedRectangle(cornerRadius: 9))
                    .overlay {
                        if i == worpen.count && !model.botDenkt {
                            RoundedRectangle(cornerRadius: 9).strokeBorder(Color.accentColor, lineWidth: 2)
                        }
                    }
                    .accessibilityLabel("Pijl \(i + 1), \(i < worpen.count ? worpen[i].tekst : "nog niet gegooid")")
            }
            Text("Totaal \(spel.beurtTotaal)")
                .padding(.leading, 6)
                .accessibilityIdentifier("pijlTotaal")
        }
        .font(.headline).monospacedDigit()
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        .lineLimit(1).minimumScaleFactor(0.7)
    }

    private func soort(_ keer: Int) -> some View {
        let gekozen = model.keer == keer
        let naam = keuzes[keer - 1]
        return Button {
            model.keer = keer
        } label: {
            Text(naam)
                .font(.headline).lineLimit(1).minimumScaleFactor(0.7)
                .foregroundStyle(gekozen ? Color(UIColor.systemBackground) : Color.primary)
                .frame(maxWidth: .infinity, minHeight: 44, maxHeight: 44)
                .background(gekozen ? Color.accentColor : Color.clear,
                            in: RoundedRectangle(cornerRadius: KaartHoek.binnen))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("pijlKeer-\(naam)")
        .accessibilityAddTraits(gekozen ? .isSelected : [])
    }

    private func knop(_ vak: Int, keer: Int, titel: String, label: String) -> some View {
        Button {
            model.gooiPijl(vak, keer: keer)
        } label: {
            Text(titel)
                .font(.system(size: vak == 25 ? 23 : 26, weight: .bold, design: .rounded))
                .lineLimit(1).minimumScaleFactor(0.65)
                .foregroundStyle(vak == 25 ? Color.accentColor : Color.primary)
                .frame(maxWidth: .infinity, minHeight: 44, maxHeight: .infinity)
                .background(vak == 0 ? Color.vlak : Color.kaart,
                            in: RoundedRectangle(cornerRadius: KaartHoek.binnen))
        }
        .buttonStyle(DrukStijl())
        .accessibilityLabel(label)
        .accessibilityIdentifier(vak == 25 && keer == 2 ? "pijl-Bull" : "pijl-\(vak)")
    }
}
