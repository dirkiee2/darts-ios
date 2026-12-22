import SwiftUI

/// Na de finale: de winnaar, de eindstand en een paar cijfers.
struct ToernooiEindeScherm: View {
    let toernooi: Toernooi
    let klaar: () -> Void
    /// Sluit dit scherm; het toernooi blijft staan, zodat een uitslag nog aangepast kan worden.
    let terug: () -> Void

    @State private var getoond = false

    var body: some View {
        let volgorde = ToernooiUitslag.van(toernooi)?.volgorde ?? toernooi.stand.map(\.speler)
        let punten = Hoogtepunten(toernooi)
        NavigationStack {
            inhoud(volgorde, punten)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Terug naar het toernooi", action: terug)
                            .accessibilityIdentifier("toernooiTerug")
                    }
                    ToolbarItem(placement: .topBarTrailing) {
                        DeelKnop(plaatje: DeelToernooi(
                            titel: "\(winnaar(volgorde)) wint het toernooi!", onderkop: onderkop,
                            namen: toernooi.spelers, volgorde: volgorde, punten: punten))
                    }
                }
        }
    }

    private func inhoud(_ volgorde: [Int], _ punten: Hoogtepunten) -> some View {
        ScrollView {
            VStack(spacing: 20) {
                Prijs(grootte: 64)
                    .padding(.top, 24)
                Text("\(winnaar(volgorde)) wint het toernooi!")
                    .font(.largeTitle.bold())
                    .multilineTextAlignment(.center)
                    .accessibilityIdentifier("toernooiWinnaar")
                Text(onderkop)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                EindstandKaart(namen: toernooi.spelers, volgorde: volgorde)
                HoogtepuntenKaart(punten: punten)
            }
            .padding()
        }
        .dartsAchtergrond()
        .safeAreaBar(edge: .bottom) {
            Button(action: klaar) {
                Text("Klaar").font(.headline).frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .tint(Color.knopGroen)
            .buttonBorderShape(.capsule)
            .controlSize(.large)
            .padding(.horizontal)
            .padding(.vertical, 8)
            .accessibilityIdentifier("toernooiKlaar")
        }
        .onAppear { getoond = true }
        .sensoryFeedback(.success, trigger: getoond)
    }

    private func winnaar(_ volgorde: [Int]) -> String {
        guard let eerste = volgorde.first, toernooi.spelers.indices.contains(eerste) else { return "" }
        return toernooi.spelers[eerste]
    }

    private var onderkop: String {
        let potjes = toernooi.wedstrijden.filter(\.gespeeld).count
        return "\(toernooi.spelers.count) spelers · \(potjes) potjes"
    }
}

/// Kaart met de eindstand: de winnaar bovenaan.
struct EindstandKaart: View {
    let namen: [String]
    let volgorde: [Int]
    var id: String = "toernooiEindstandKaart"

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Bovenkop("Eindstand")
            ForEach(Array(volgorde.enumerated()), id: \.offset) { i, speler in
                HStack(spacing: 12) {
                    Text("\(i + 1)")
                        .monospacedDigit()
                        .fontWeight(.semibold)
                        .foregroundStyle(i == 0 ? Color.accentColor : Color.secondary)
                        .frame(width: 24, alignment: .leading)
                    Text(namen.indices.contains(speler) ? namen[speler] : "")
                        .fontWeight(i == 0 ? .semibold : .regular)
                        .lineLimit(1)
                    Spacer(minLength: 8)
                    if i == 0 {
                        Image(systemName: "trophy.fill").foregroundStyle(Color.accentColor)
                    }
                }
            }
        }
        .kaartStijl()
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier(id)
    }
}

/// De drie cijfers van het toernooi.
struct Hoogtepunten {
    var gemiddelde: (naam: String, waarde: Double)?
    var honderdtachtigs: (naam: String, aantal: Int)?
    var uitgooi: (naam: String, score: Int)?

    init(_ t: Toernooi) {
        var gem: [Int: Double] = [:]
        var tachtig: [Int: Int] = [:]
        var uit: [Int: Int] = [:]
        for w in t.wedstrijden {
            guard let spel = w.spel, let a = w.a, let b = w.b else { continue }
            for (kant, speler) in [a, b].enumerated() {
                gem[speler] = max(gem[speler] ?? 0, spel.gemiddelde(kant))
                tachtig[speler, default: 0] += spel.honderdTachtigs(kant)
                uit[speler] = max(uit[speler] ?? 0, spel.hoogsteUitgooi(kant))
            }
        }
        func beste<T: Comparable>(_ lijst: [Int: T]) -> (speler: Int, waarde: T)? {
            var uitkomst: (speler: Int, waarde: T)?
            for (speler, waarde) in lijst.sorted(by: { $0.key < $1.key }) {
                if let u = uitkomst, u.waarde >= waarde { continue }
                uitkomst = (speler, waarde)
            }
            return uitkomst
        }
        func naam(_ i: Int) -> String { t.spelers.indices.contains(i) ? t.spelers[i] : "" }
        gemiddelde = beste(gem).map { (naam($0.speler), $0.waarde) }
        honderdtachtigs = beste(tachtig).map { (naam($0.speler), $0.waarde) }
        uitgooi = beste(uit).map { (naam($0.speler), $0.waarde) }
    }
}

struct HoogtepuntenKaart: View {
    let punten: Hoogtepunten

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Bovenkop("Hoogtepunten")
            rij("Hoogste gemiddelde in één potje",
                naam: punten.gemiddelde?.naam, waarde: punten.gemiddelde.map { Opmaak.gemiddelde($0.waarde) })
            rij("Meeste 180's",
                naam: (punten.honderdtachtigs?.aantal ?? 0) > 0 ? punten.honderdtachtigs?.naam : nil,
                waarde: "\(punten.honderdtachtigs?.aantal ?? 0)")
            rij("Hoogste uitgooi",
                naam: punten.uitgooi?.naam, waarde: punten.uitgooi.map { "\($0.score)" })
        }
        .kaartStijl()
    }

    private func rij(_ label: String, naam: String?, waarde: String?) -> some View {
        HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: 2) {
                Text(label).font(.subheadline).foregroundStyle(.secondary).lineLimit(2)
                Text(naam ?? "Niemand").font(.headline).lineLimit(1)
            }
            Spacer(minLength: 12)
            Text(waarde ?? "–")
                .font(.system(.title2, design: .rounded, weight: .bold))
                .monospacedDigit()
        }
        .accessibilityElement(children: .combine)
    }
}
