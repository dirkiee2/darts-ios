import SwiftUI
import SwiftData
import Charts

struct StatistiekenScherm: View {
    @Query(sort: \Uitslag.datum) private var uitslagen: [Uitslag]
    @State private var gekozen: String?

    var body: some View {
        let namen = Statistiek.namen(uitslagen)
        Group {
            if namen.isEmpty {
                ContentUnavailableView("Nog geen statistieken", systemImage: "chart.line.uptrend.xyaxis",
                                       description: Text("Speel een potje uit, dan staat het hier."))
            } else {
                inhoud(namen)
            }
        }
        .dartsAchtergrond()
        .navigationTitle("Statistieken")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func inhoud(_ namen: [String]) -> some View {
        let naam = gekozen.flatMap { g in namen.first { Statistiek.sleutel($0) == Statistiek.sleutel(g) } } ?? namen[0]
        let cijfers = Statistiek.speler(naam, uitslagen)
        return ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                kiezer(namen, naam: naam)
                GrafiekKaart(cijfers: cijfers)
                OverzichtKaart(cijfers: cijfers)
            }
            .padding()
        }
    }

    private func kiezer(_ namen: [String], naam: String) -> some View {
        Menu {
            Picker("Speler", selection: Binding(get: { naam }, set: { gekozen = $0 })) {
                ForEach(namen, id: \.self) { Text($0).tag($0) }
            }
        } label: {
            HStack(spacing: 6) {
                Text(naam).font(.title2.bold()).lineLimit(1)
                Image(systemName: "chevron.down").font(.footnote.weight(.bold))
                    .foregroundStyle(Color.accentColor)
            }
            .foregroundStyle(.primary)
        }
        .accessibilityIdentifier("statistiekSpeler")
    }
}

private struct GrafiekKaart: View {
    let cijfers: SpelerStatistiek

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Bovenkop("Gemiddelde")
                if cijfers.verloop.count >= 2 {
                    Text(cijfers.verloop.count == 1 ? "Laatste potje" : "Laatste \(cijfers.verloop.count) potjes")
                        .font(.subheadline).foregroundStyle(Color.secondary)
                }
            }
            if cijfers.verloop.count < 2 {
                Text("Speel nog een potje, dan zie je hier hoe je gemiddelde verloopt.")
                    .foregroundStyle(.secondary)
            } else {
                grafiek
            }
        }
        .kaartStijl()
    }

    private var grafiek: some View {
        Chart {
            ForEach(Array(cijfers.verloop.enumerated()), id: \.offset) { i, punt in
                LineMark(x: .value("Potje", i + 1), y: .value("Gemiddelde", punt.gemiddelde))
                    .interpolationMethod(.monotone)
                    .foregroundStyle(.tint)
                PointMark(x: .value("Potje", i + 1), y: .value("Gemiddelde", punt.gemiddelde))
                    .symbolSize(24)
                    .foregroundStyle(.tint)
            }
            RuleMark(y: .value("Totaal", cijfers.gemiddelde))
                .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))
                .foregroundStyle(Color.secondary)
                .annotation(position: .top, alignment: .trailing) {
                    Text("gem. \(Opmaak.gemiddelde(cijfers.gemiddelde))")
                        .font(.caption2).foregroundStyle(Color.secondary)
                }
        }
        .chartXAxis(.hidden)
        .chartYScale(domain: .automatic(includesZero: false))
        .chartYAxis {
            AxisMarks(position: .leading, values: .automatic(desiredCount: 4)) { _ in
                AxisGridLine().foregroundStyle(Color.lijn.opacity(0.4))
                AxisValueLabel().foregroundStyle(Color.secondary)
            }
        }
        .frame(height: 180)
        .accessibilityIdentifier("statistiekGrafiek")
    }
}

private struct OverzichtKaart: View {
    let cijfers: SpelerStatistiek

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Bovenkop("Overzicht").padding(.bottom, 8)
            rij("Potjes", "\(cijfers.potjes) · \(cijfers.gewonnen) gewonnen", eerste: true)
            rij("Gemiddelde", Opmaak.gemiddelde(cijfers.gemiddelde))
            rij("Beste gemiddelde", Opmaak.gemiddelde(cijfers.besteGemiddelde))
            rij("Eerste 9", cijfers.eersteNegen > 0 ? Opmaak.gemiddelde(cijfers.eersteNegen) : "–")
            rij("Uitgooi", cijfers.uitgooiPercentage.map { "\(Int($0.rounded()))%" } ?? "–")
            rij("180's", "\(cijfers.honderdTachtigs)")
            rij("Hoogste uitgooi", cijfers.hoogsteUitgooi > 0 ? "\(cijfers.hoogsteUitgooi)" : "–")
            rij("Beste leg", cijfers.besteLeg.map { Opmaak.besteLeg($0) } ?? "–")
        }
        .kaartStijl()
    }

    private func rij(_ label: String, _ waarde: String, eerste: Bool = false) -> some View {
        VStack(spacing: 0) {
            if !eerste { Divider() }
            LabeledContent(label) {
                Text(waarde).monospacedDigit().fontWeight(.semibold).foregroundStyle(.primary)
            }
            .padding(.vertical, 11)
        }
    }
}
