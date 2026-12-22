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
                    Kerncijfers(cijfers: cijfers)
                    GrafiekKaart(cijfers: cijfers).id(naam)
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

private struct Kerncijfers: View {
    let cijfers: SpelerStatistiek
    @Environment(\.dynamicTypeSize) private var tekstgrootte

    var body: some View {
        let kolom = GridItem(.flexible(), spacing: 10, alignment: .top)
        LazyVGrid(columns: tekstgrootte.isAccessibilitySize ? [kolom] : [kolom, kolom], spacing: 10) {
            cijfer("Gemiddelde", Opmaak.gemiddelde(cijfers.gemiddelde), "chart.line.uptrend.xyaxis")
            cijfer("Uitgooi", cijfers.uitgooiPercentage.map { "\(Int($0.rounded()))%" } ?? "–", "target")
            cijfer("180's", "\(cijfers.honderdTachtigs)", "bolt.fill")
            cijfer("Hoogste uitgooi", cijfers.hoogsteUitgooi > 0 ? "\(cijfers.hoogsteUitgooi)" : "–", "flag.checkered")
        }
    }

    private func cijfer(_ naam: String, _ waarde: String, _ symbool: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 4) {
                Text(waarde).font(.system(.largeTitle, design: .rounded).bold()).monospacedDigit()
                Spacer(minLength: 0)
                Image(systemName: symbool).foregroundStyle(Color.accentColor)
                    .accessibilityHidden(true)
            }
            Text(naam).font(.subheadline).foregroundStyle(.secondary)
                .lineLimit(tekstgrootte.isAccessibilitySize ? 3 : 1).minimumScaleFactor(0.75)
        }
        .kaartStijl(14)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(naam)
        .accessibilityValue(waarde)
    }
}

private struct GrafiekKaart: View {
    let cijfers: SpelerStatistiek
    @State private var keuze: Int?

    private var selectie: Int? {
        guard let keuze, keuze > 0, keuze <= cijfers.verloop.count else { return nil }
        return keuze
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Bovenkop("Gemiddelde per potje")
            if cijfers.verloop.count < 2 {
                Text("Speel nog een potje, dan zie je hier hoe je gemiddelde verloopt.")
                    .foregroundStyle(.secondary)
            } else {
                if let verschil = cijfers.vormverschil {
                    vergelijking(verschil)
                }
                grafiek
                if let i = selectie {
                    let punt = cijfers.verloop[i - 1]
                    HStack {
                        Text(Opmaak.datumTijd(punt.datum))
                        Spacer()
                        Text(Opmaak.gemiddelde(punt.gemiddelde)).bold()
                    }
                    .font(.subheadline).monospacedDigit()
                    .accessibilityElement(children: .combine)
                    .accessibilityIdentifier("gekozenPotje")
                } else {
                    Text("Laatste \(cijfers.verloop.count) potjes · Tik op de lijn voor details")
                        .font(.subheadline).foregroundStyle(.secondary)
                }
            }
        }
        .kaartStijl()
    }

    private func vergelijking(_ verschil: Double) -> some View {
        let delta = (verschil * 10).rounded() / 10
        let pijl = delta == 0 ? "arrow.right" : (delta > 0 ? "arrow.up.right" : "arrow.down.right")
        let kleur = delta == 0 ? Color.secondary : (delta > 0 ? Color.accentColor : Color.red)
        let richting = delta == 0 ? "Gelijk" : Opmaak.decimaal(abs(delta)) + (delta > 0 ? " hoger" : " lager")
        return HStack {
            Label(richting, systemImage: pijl).fontWeight(.semibold).foregroundStyle(kleur)
            Text("Laatste 10 vergeleken met de 10 ervoor").foregroundStyle(.secondary)
        }
        .font(.footnote)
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
            if let i = selectie {
                RuleMark(x: .value("Potje", i))
                    .foregroundStyle(Color.secondary.opacity(0.5))
                PointMark(x: .value("Potje", i), y: .value("Gemiddelde", cijfers.verloop[i - 1].gemiddelde))
                    .symbolSize(110).foregroundStyle(Color.accentColor)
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
        .chartXSelection(value: $keuze)
        .chartGesture { proxy in
            SpatialTapGesture().onEnded { tik in
                proxy.selectXValue(at: tik.location.x)
            }
        }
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
            rij("Beste gemiddelde", Opmaak.gemiddelde(cijfers.besteGemiddelde))
            rij("Eerste 9", cijfers.eersteNegen > 0 ? Opmaak.gemiddelde(cijfers.eersteNegen) : "–")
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
