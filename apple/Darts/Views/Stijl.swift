import SwiftUI
import UIKit

// Vormgeving zoals de Poule-app: gegroepeerde systeemachtergrond met effen kaarten
// (ronde hoeken zonder rand of schaduw). Glas alleen voor wat erboven zweeft.

enum KaartHoek {
    static let buiten: CGFloat = 26
    static let binnen: CGFloat = 14
    static let klein: CGFloat = 10
}

extension Color {
    static let goud = Color(red: 0.92, green: 0.64, blue: 0.09)
    /// Gevulde groene knop met witte tekst: in de donkere stand dieper dan de accentkleur (contrast ≥ 4,5 : 1).
    static let knopGroen = Color("KnopGroen")
    /// Kaart: zoals een groep in Instellingen.
    static let kaart = Color(UIColor.secondarySystemGroupedBackground)
    /// Rustig vlak binnen een kaart.
    static let vlak = Color(UIColor.tertiarySystemFill)
    static let lijn = Color(UIColor.separator)
}

extension View {
    func kaartStijl(_ ruimte: CGFloat = 16) -> some View {
        padding(ruimte)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.kaart, in: RoundedRectangle(cornerRadius: KaartHoek.buiten, style: .continuous))
    }

    func dartsAchtergrond() -> some View {
        background(Color(UIColor.systemGroupedBackground).ignoresSafeArea())
    }
}

/// Kopje boven een groep, als gewone zin.
struct Bovenkop: View {
    let tekst: String
    init(_ tekst: String) { self.tekst = tekst }
    var body: some View {
        Text(tekst).font(.title3.weight(.semibold))
    }
}

/// Subtiele drukfeedback voor tikbare vlakken.
struct DrukStijl: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .opacity(configuration.isPressed ? 0.6 : 1)
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

enum Opmaak {
    /// De app is alleen Nederlands: getallen en datums altijd in het Nederlands, wat de regio van de telefoon ook is.
    static let nl = Locale(identifier: "nl_NL")

    /// Eén cijfer achter de komma: "100,2".
    static func decimaal(_ g: Double) -> String {
        g.formatted(.number.precision(.fractionLength(1)).locale(nl))
    }

    static func gemiddelde(_ g: Double) -> String {
        decimaal(g)
    }

    /// "30 nov 2026 00:53" (24 uur, met voorloopnul).
    static func datumTijd(_ d: Date) -> String {
        let stijl = Date.FormatStyle(locale: nl).day().month(.abbreviated).year()
            .hour(.twoDigits(amPM: .omitted)).minute(.twoDigits)
        return d.formatted(stijl)
    }

    /// "14:03" (24 uur).
    static func tijd(_ d: Date) -> String {
        d.formatted(Date.FormatStyle(locale: nl).hour(.twoDigits(amPM: .omitted)).minute(.twoDigits))
    }

    /// "20-12-2026", voor de naam van het back-upbestand.
    static func bestandsdatum(_ d: Date) -> String {
        let f = DateFormatter()
        f.locale = nl
        f.dateFormat = "dd-MM-yyyy"
        return f.string(from: d)
    }

    /// "30 nov 2026".
    static func datum(_ d: Date) -> String {
        d.formatted(Date.FormatStyle(date: .abbreviated, time: .omitted, locale: nl))
    }

    /// "9 pijlen"; "–" als er geen leg gewonnen is.
    static func besteLeg(_ pijlen: Int) -> String {
        pijlen > 0 ? "\(pijlen) pijlen" : "–"
    }

    /// "38%" voor smalle kolommen; "–" zonder kansen.
    static func uitgooiKort(kansen: Int, benut: Int) -> String {
        guard kansen > 0 else { return "–" }
        return "\((benut * 200 + kansen) / (2 * kansen))%"
    }

    /// "3 van 8 (38%)", half omhoog afgerond; "–" zonder kansen.
    static func uitgooi(kansen: Int, benut: Int) -> String {
        guard kansen > 0 else { return "–" }
        let procent = (benut * 200 + kansen) / (2 * kansen)
        return "\(benut) van \(kansen) (\(procent)%)"
    }

    /// Score van een oefening; bij Rond de klok is dat het aantal pijlen.
    static func oefenScore(_ soort: OefenSoort, _ score: Int) -> String {
        switch soort {
        case .rondDeKlok: return "\(score) pijlen"
        case .uitgooi: return "\(score) van 10"
        default: return "\(score)"
        }
    }

    /// Marks per ronde met een komma: "2,4".
    static func marks(_ m: Double) -> String {
        decimaal(m)
    }

    /// Eén Cricket-pijl kort: "T20", "D16", "19", "Bull", "D-Bull" of "mis".
    static func cricketPijl(_ p: CricketPijl) -> String {
        guard let doel = p.doel else { return "mis" }
        if doel == 25 { return p.keer == 2 ? "D-Bull" : "Bull" }
        let voor = p.keer == 3 ? "T" : (p.keer == 2 ? "D" : "")
        return "\(voor)\(doel)"
    }

    static func legsEnSets(legs: Int, sets: Int, metSets: Bool) -> String {
        metSets ? "Sets \(sets) · Legs \(legs)" : "Legs \(legs)"
    }
}

/// Een rij in het overzicht van cijfers.
struct CijferRij: Identifiable {
    let label: String
    let waarden: [String]
    /// Kortere tekst voor 3–4 spelers, waar de kolommen smal zijn.
    var kortLabel: String? = nil
    var kortWaarden: [String]? = nil
    var id: String { label }

    /// Cijfers van een Cricket-potje: marks per ronde en gewonnen legs, per speler.
    static func cricket(marks: [Double], legs: [Int], aantal n: Int) -> [CijferRij] {
        [
            CijferRij(label: "Marks per ronde", waarden: per(marks, n, Opmaak.marks), kortLabel: "Marks/ronde"),
            CijferRij(label: "Legs gewonnen", waarden: per(legs, n) { String($0) }, kortLabel: "Legs"),
        ]
    }

    static func rijen(uitslag u: Uitslag) -> [CijferRij] {
        if u.isCricket { return cricket(marks: u.marksPerRonde, legs: u.legs, aantal: u.namen.count) }
        let n = u.namen.count
        return samenstellen(
            gemiddeldes: u.gemiddeldes, eerste: u.eersteNegen, legs: u.legs,
            honderd: u.honderdPlus, veertig: u.honderdVeertigPlus, tachtig: u.honderdTachtigs,
            hoogste: u.hoogste, uit: u.hoogsteUitgooi, beste: u.besteLeg,
            kansen: u.uitgooiKansen, benut: u.uitgooiBenut, aantal: n)
    }

    static func rijen(spel: Spel) -> [CijferRij] {
        let r = 0..<spel.aantal
        let kansen = r.map { spel.uitgooiKansen($0) }
        return samenstellen(
            gemiddeldes: r.map { spel.gemiddelde($0) }, eerste: r.map { spel.eersteNegen($0) },
            legs: spel.stand.legsTotaal,
            honderd: r.map { spel.aantalTussen($0, 100...139) },
            veertig: r.map { spel.aantalTussen($0, 140...179) },
            tachtig: r.map { spel.honderdTachtigs($0) }, hoogste: r.map { spel.hoogste($0) },
            uit: r.map { spel.hoogsteUitgooi($0) }, beste: r.map { spel.besteLeg($0) ?? 0 },
            kansen: kansen.map(\.kansen), benut: kansen.map(\.benut), aantal: spel.aantal)
    }

    /// Een lijst met één waarde per speler; ontbreekt hij (oude uitslag), dan "–".
    private static func per<T>(_ lijst: [T], _ aantal: Int, _ tekst: (T) -> String) -> [String] {
        (0..<aantal).map { $0 < lijst.count ? tekst(lijst[$0]) : "–" }
    }

    private static func samenstellen(
        gemiddeldes: [Double], eerste: [Double], legs: [Int], honderd: [Int], veertig: [Int],
        tachtig: [Int], hoogste: [Int], uit: [Int], beste: [Int], kansen: [Int], benut: [Int], aantal n: Int
    ) -> [CijferRij] {
        let getal: (Int) -> String = { String($0) }
        let uitgooi = (0..<n).map { i -> String in
            guard i < kansen.count, i < benut.count else { return "–" }
            return Opmaak.uitgooi(kansen: kansen[i], benut: benut[i])
        }
        let kort = (0..<n).map { i -> String in
            guard i < kansen.count, i < benut.count else { return "–" }
            return Opmaak.uitgooiKort(kansen: kansen[i], benut: benut[i])
        }
        return [
            CijferRij(label: "Gemiddelde", waarden: per(gemiddeldes, n, Opmaak.gemiddelde)),
            CijferRij(label: "Eerste 9", waarden: per(eerste, n, Opmaak.gemiddelde)),
            CijferRij(label: "Legs gewonnen", waarden: per(legs, n, getal), kortLabel: "Legs"),
            CijferRij(label: "100+", waarden: per(honderd, n, getal)),
            CijferRij(label: "140+", waarden: per(veertig, n, getal)),
            CijferRij(label: "180's", waarden: per(tachtig, n, getal)),
            CijferRij(label: "Hoogste beurt", waarden: per(hoogste, n, getal), kortLabel: "Hoogste beurt"),
            CijferRij(label: "Hoogste uitgooi", waarden: per(uit, n) { $0 == 0 ? "–" : String($0) }, kortLabel: "Hoogste uit"),
            CijferRij(label: "Beste leg", waarden: per(beste, n, Opmaak.besteLeg)),
            CijferRij(label: "Uitgooi", waarden: uitgooi, kortWaarden: kort),
        ]
    }
}

/// Kaart met cijfers per speler (naast elkaar).
struct CijferKaart: View {
    let namen: [String]
    let rijen: [CijferRij]

    var body: some View {
        let smal = namen.count > 2
        Grid(alignment: .leading, horizontalSpacing: smal ? 8 : 12, verticalSpacing: 10) {
            if namen.count > 1 {
                GridRow {
                    Color.clear.gridCellUnsizedAxes([.horizontal, .vertical])
                    ForEach(namen.indices, id: \.self) { i in
                        Text(namen[i]).font(.subheadline.weight(.semibold)).lineLimit(1)
                            .minimumScaleFactor(0.7)
                            .gridColumnAlignment(.trailing)
                    }
                }
                Divider()
            }
            ForEach(rijen) { rij in
                GridRow {
                    Text(smal ? (rij.kortLabel ?? rij.label) : rij.label).foregroundStyle(.secondary)
                        .font(smal ? .subheadline : .body)
                        .lineLimit(1).minimumScaleFactor(0.8)
                    let waarden = smal ? (rij.kortWaarden ?? rij.waarden) : rij.waarden
                    ForEach(waarden.indices, id: \.self) { i in
                        Text(waarden[i]).monospacedDigit().fontWeight(.semibold)
                            .lineLimit(1).minimumScaleFactor(0.7)
                            .gridColumnAlignment(.trailing)
                    }
                }
            }
        }
        .kaartStijl()
    }
}

extension UitgooiBereik {
    var titel: String {
        switch self {
        case .laag: return "2 – 40"
        case .midden: return "41 – 100"
        case .hoog: return "101 – 170"
        }
    }
}
