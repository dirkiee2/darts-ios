import SwiftUI
import SwiftData
import Charts

struct StatistiekenScherm: View {
    @Query(sort: \Uitslag.datum) private var uitslagen: [Uitslag]
    @Query private var oefeningen: [OefenUitslag]
    @State private var gekozen: String?

    init(naam: String? = nil) { _gekozen = State(initialValue: naam) }

    var body: some View {
        let namen = Statistiek.namen(uitslagen, oefenen: oefeningen)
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
        let oefenen = Statistiek.oefenen(naam, oefeningen)
        let cricket = Statistiek.cricket(naam, uitslagen)
        return ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                kiezer(namen, naam: naam)
                if cijfers.potjes > 0 {
                    GrafiekKaart(cijfers: cijfers)
                    OverzichtKaart(cijfers: cijfers)
                } else if cricket == nil {
                    Text("Nog geen potjes gespeeld.").foregroundStyle(.secondary)
                }
                if let cricket { CricketKaart(cijfers: cricket) }
                if !oefenen.isEmpty { OefenKaart(rijen: oefenen) }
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
                .annotation(position: .top, alignment: .leading) {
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

/// De Cricket-regel: potjes, gewonnen en de beste marks per ronde.
private struct CricketKaart: View {
    let cijfers: CricketStatistiek

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Bovenkop("Cricket").padding(.bottom, 8)
            rij("Potjes", "\(cijfers.potjes) · \(cijfers.gewonnen) gewonnen", eerste: true)
            rij("Beste marks per ronde", Opmaak.marks(cijfers.besteMarks))
        }
        .kaartStijl()
        .accessibilityIdentifier("cricketKaart")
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

private struct OefenKaart: View {
    let rijen: [(soort: OefenSoort, bereik: UitgooiBereik?, beste: Int, aantal: Int)]

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Bovenkop("Oefenen").padding(.bottom, 8)
            ForEach(rijen.indices, id: \.self) { i in
                if i > 0 { Divider() }
                rij(rijen[i]).padding(.vertical, 9)
            }
        }
        .kaartStijl()
        .accessibilityIdentifier("oefenKaart")
    }

    private func rij(_ r: (soort: OefenSoort, bereik: UitgooiBereik?, beste: Int, aantal: Int)) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text(r.bereik.map { "\(r.soort.naam) · \($0.titel)" } ?? r.soort.naam)
                .lineLimit(1).minimumScaleFactor(0.7)
            Spacer(minLength: 8)
            VStack(alignment: .trailing, spacing: 1) {
                Text(Opmaak.oefenScore(r.soort, r.beste)).monospacedDigit().fontWeight(.semibold)
                Text("beste · \(r.aantal)× gespeeld").font(.caption).foregroundStyle(.secondary)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("oefenRij-\(r.soort.rawValue)\(r.bereik.map { "-" + $0.rawValue } ?? "")")
    }
}
