import SwiftUI

/// Het krijtbord: per speler een kolom met punten en marks, de getallen 20 tot 15 en de bull in het midden.
/// Wie aan de beurt is heeft de accentrand en de ▶, zoals op de X01-kaart. Een getal dat iedereen
/// gesloten heeft is gedimd en doorgestreept.
struct CricketBord: View {
    let spel: CricketSpel
    let stand: CricketStand
    @Environment(\.accessibilityReduceMotion) private var minderBeweging

    private static let labelBreedte: CGFloat = 54

    private enum Kolom: Hashable {
        case label
        case speler(Int)
    }

    private var aantal: Int { spel.instellingen.spelers.count }
    private var compact: Bool { aantal > 2 }
    private var metLegs: Bool { spel.instellingen.legs > 1 }

    /// Bij 2 en 4 spelers staan de getallen in het midden, bij 3 links.
    private var kolommen: [Kolom] {
        let spelers: [Kolom] = (0..<aantal).map { Kolom.speler($0) }
        var lijst: [Kolom] = []
        if aantal == 3 {
            lijst.append(.label)
            lijst.append(contentsOf: spelers)
            return lijst
        }
        let helft = aantal / 2
        lijst.append(contentsOf: spelers[..<helft])
        lijst.append(.label)
        lijst.append(contentsOf: spelers[helft...])
        return lijst
    }

    var body: some View {
        HStack(alignment: .top, spacing: 6) {
            ForEach(kolommen, id: \.self) { kolom in
                switch kolom {
                case .label: labelKolom
                case .speler(let i): spelerKolom(i)
                }
            }
        }
        .padding(8)
        .background(Color.kaart, in: RoundedRectangle(cornerRadius: KaartHoek.buiten, style: .continuous))
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
    }

    // MARK: Stand per getal

    private func marks(_ speler: Int, _ doel: Int) -> Int {
        stand.marks[speler][doel] ?? 0
    }

    /// Heeft iedereen dit getal gesloten? Dan telt het niet meer.
    private func iedereenDicht(_ doel: Int) -> Bool {
        (0..<aantal).allSatisfy { marks($0, doel) >= 3 }
    }

    /// Mag deze speler hier punten scoren: hij heeft het gesloten en een ander nog niet.
    private func scoort(_ speler: Int, _ doel: Int) -> Bool {
        marks(speler, doel) >= 3 && !iedereenDicht(doel)
    }

    private func doelNaam(_ doel: Int) -> String {
        doel == 25 ? "Bull" : "\(doel)"
    }

    // MARK: Kolommen

    private var labelKolom: some View {
        VStack(spacing: 0) {
            labelKop
            ForEach(CricketSpel.doelen, id: \.self) { doel in
                // Net zo rekbaar als de vakjes, ook als het bord krap is: anders verschuiven de rijen.
                Color.clear
                    .overlay { rijLabel(doel) }
                    .frame(maxHeight: .infinity)
                    .overlay(alignment: .bottom) { scheiding(doel) }
            }
        }
        .frame(width: Self.labelBreedte)
        .frame(maxHeight: .infinity)
    }

    /// Dezelfde kop als bij de spelers, zodat "punten" naast de punten staat en de getallen naast de vakjes.
    private var labelKop: some View {
        CricketKopVorm(compact: compact, legsTekst: metLegs ? " " : nil) {
            EmptyView()
        } midden: {
            Text("punten")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .accessibilityHidden(true)
    }

    private func rijLabel(_ doel: Int) -> some View {
        Text(doelNaam(doel))
            .font(.system(size: doel == 25 ? 19 : 28, weight: .bold, design: .rounded))
            .strikethrough(iedereenDicht(doel))
            .foregroundStyle(.primary)
            .opacity(iedereenDicht(doel) ? 0.3 : 1)
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            .frame(maxWidth: .infinity)
    }

    @ViewBuilder private func scheiding(_ doel: Int) -> some View {
        if doel != CricketSpel.doelen.last {
            Rectangle().fill(Color.lijn.opacity(0.6)).frame(height: 0.5)
        }
    }

    private func spelerKolom(_ i: Int) -> some View {
        let aan = i == stand.aanBeurt && stand.winnaar == nil
        let vorm = RoundedRectangle(cornerRadius: KaartHoek.binnen, style: .continuous)
        return VStack(spacing: 0) {
            CricketKop(naam: spel.instellingen.spelers[i], punten: stand.punten[i], legs: stand.legs[i],
                       metLegs: metLegs, aanBeurt: aan, compact: compact)
            ForEach(CricketSpel.doelen, id: \.self) { doel in
                CricketCel(marks: marks(i, doel), scoort: scoort(i, doel), dicht: iedereenDicht(doel),
                           omschrijving: "\(spel.instellingen.spelers[i]), \(doelNaam(doel)): \(marks(i, doel)) van 3")
                    .frame(maxHeight: .infinity)
                    .overlay(alignment: .bottom) { scheiding(doel) }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(aan ? Color.accentColor.opacity(0.12) : Color.clear, in: vorm)
        .overlay { vorm.strokeBorder(Color.accentColor, lineWidth: aan ? 3 : 0) }
        .animation(minderBeweging ? nil : .easeInOut(duration: 0.2), value: aan)
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(aan ? .isSelected : [])
    }
}

/// De vaste opbouw van de kop van elke kolom (ook die met de getallen): naamregel, midden en eventueel legs.
/// De naamregel is altijd even hoog, ook als een lange naam kleiner wordt.
struct CricketKopVorm<Naam: View, Midden: View>: View {
    let compact: Bool
    /// Nil als er om één leg gespeeld wordt.
    let legsTekst: String?
    @ViewBuilder let naam: Naam
    @ViewBuilder let midden: Midden

    var body: some View {
        VStack(spacing: 2) {
            ZStack {
                Text(" ")
                    .font(Self.naamFont(compact))
                    .accessibilityHidden(true)
                naam
            }
            midden
                .frame(height: compact ? 40 : 54)
            if let legsTekst {
                Text(legsTekst)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        }
        .padding(.top, 8)
        .padding(.bottom, 4)
        .padding(.horizontal, 4)
        .frame(maxWidth: .infinity)
    }

    static func naamFont(_ compact: Bool) -> Font {
        compact ? .subheadline.weight(.semibold) : .headline
    }
}

/// Bovenaan een kolom: naam met een ▶ voor wie aan de beurt is, de punten groot en bij meerdere legs de gewonnen legs.
struct CricketKop: View {
    let naam: String
    let punten: Int
    let legs: Int
    let metLegs: Bool
    let aanBeurt: Bool
    let compact: Bool
    @Environment(\.accessibilityReduceMotion) private var minderBeweging

    var body: some View {
        CricketKopVorm(compact: compact, legsTekst: metLegs ? "Legs \(legs)" : nil) {
            naamRegel
        } midden: {
            puntenTekst
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(naam), \(punten) punten" + (metLegs ? ", \(legs) legs" : ""))
    }

    private var naamRegel: some View {
        HStack(spacing: 5) {
            Image(systemName: "play.fill")
                .font(.system(size: 10, weight: .bold))
                .foregroundStyle(aanBeurt ? Color.accentColor : Color.clear)
                .frame(width: 10, height: 10)
                .accessibilityHidden(true)
            Text(naam)
                .font(CricketKopVorm<EmptyView, EmptyView>.naamFont(compact))
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                // Alleen krimpen als de naam te breed is, niet omdat het bord in de hoogte krap zit.
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var puntenTekst: some View {
        Text("\(punten)")
            .font(.system(size: compact ? 34 : 46, weight: .bold, design: .rounded))
            .monospacedDigit()
            .lineLimit(1)
            .minimumScaleFactor(0.5)
            .contentTransition(minderBeweging ? .opacity : .numericText(value: Double(punten)))
            .animation(minderBeweging ? nil : .snappy, value: punten)
    }
}

/// Eén vakje van het bord: het teken voor 0 tot 3 marks.
struct CricketCel: View {
    let marks: Int
    let scoort: Bool
    let dicht: Bool
    let omschrijving: String
    @Environment(\.accessibilityReduceMotion) private var minderBeweging

    var body: some View {
        GeometryReader { g in
            let maat = min(g.size.height * 0.72, g.size.width * 0.6, 44)
            MarkTeken(marks: marks)
                .foregroundStyle(scoort ? Color.accentColor : Color.primary)
                .frame(width: maat, height: maat)
                .position(x: g.size.width / 2, y: g.size.height / 2)
        }
        .opacity(dicht ? 0.3 : 1)
        .animation(minderBeweging ? nil : .snappy, value: marks)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(omschrijving)
    }
}

/// Zoals op een krijtbord: 1 = streep, 2 = kruis, 3 = kruis in een rondje (gesloten).
struct MarkTeken: View {
    let marks: Int

    var body: some View {
        GeometryReader { g in
            let dikte = max(3, g.size.width * 0.14)
            ZStack {
                if marks >= 3 {
                    Circle().strokeBorder(style: stijl(dikte))
                }
                if marks == 1 {
                    Streep().stroke(style: stijl(dikte)).padding(dikte / 2)
                } else if marks == 2 {
                    Kruis().stroke(style: stijl(dikte)).padding(dikte / 2)
                } else if marks >= 3 {
                    Kruis().stroke(style: stijl(dikte)).padding(g.size.width * 0.2)
                }
            }
        }
    }

    private func stijl(_ dikte: CGFloat) -> StrokeStyle {
        StrokeStyle(lineWidth: dikte, lineCap: .round, lineJoin: .round)
    }
}

private struct Streep: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: r.minX, y: r.maxY))
        p.addLine(to: CGPoint(x: r.maxX, y: r.minY))
        return p
    }
}

private struct Kruis: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: r.minX, y: r.maxY))
        p.addLine(to: CGPoint(x: r.maxX, y: r.minY))
        p.move(to: CGPoint(x: r.minX, y: r.minY))
        p.addLine(to: CGPoint(x: r.maxX, y: r.maxY))
        return p
    }
}
