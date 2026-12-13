import Foundation

/// Cijfers van één speler over alle bewaarde potjes.
struct SpelerStatistiek {
    var naam: String
    var potjes: Int
    var gewonnen: Int
    /// Gemiddelde van de potjesgemiddeldes.
    var gemiddelde: Double
    var besteGemiddelde: Double
    var eersteNegen: Double
    var uitgooiPercentage: Double?
    var honderdTachtigs: Int
    var hoogsteUitgooi: Int
    var besteLeg: Int?
    /// Laatste 30 potjes, oud naar nieuw.
    var verloop: [(datum: Date, gemiddelde: Double)]

    /// Vergelijk alleen twee volledige, niet-overlappende reeksen.
    var vormverschil: Double? {
        guard verloop.count >= 20 else { return nil }
        let laatste = verloop.suffix(10).reduce(0.0) { $0 + $1.gemiddelde }
        let vorige = verloop.dropLast(10).suffix(10).reduce(0.0) { $0 + $1.gemiddelde }
        return (laatste - vorige) / 10
    }
}

/// De Cricket-regel van één speler.
struct CricketStatistiek: Equatable {
    var potjes: Int
    var gewonnen: Int
    /// Beste marks per ronde in één potje.
    var besteMarks: Double
}

enum Statistiek {
    /// Hoeveel potjes in de grafiek.
    static let verloopMax = 30

    /// Hoofdletters en spaties aan het eind tellen niet.
    static func sleutel(_ naam: String) -> String {
        naam.trimmingCharacters(in: .whitespaces).lowercased()
    }

    /// Telt deze speler in dit potje mee? Alleen Dartbot (speler 2 in een potje met een bot) telt niet mee.
    static func telt(_ u: Uitslag, _ i: Int) -> Bool { !(u.bot != nil && i == 1) }

    /// Alle namen, de spelling van de nieuwste uitslag, meeste potjes eerst.
    static func namen(_ uitslagen: [Uitslag]) -> [String] {
        var aantal: [String: Int] = [:]
        var nieuwste: [String: (datum: Date, naam: String)] = [:]
        for u in uitslagen {
            for (i, naam) in u.namen.enumerated() where telt(u, i) {
                let k = sleutel(naam)
                guard !k.isEmpty else { continue }
                aantal[k, default: 0] += 1
                if nieuwste[k].map({ u.datum >= $0.datum }) ?? true {
                    nieuwste[k] = (u.datum, naam.trimmingCharacters(in: .whitespaces))
                }
            }
        }
        return aantal.keys
            .sorted { (aantal[$0]!, $1) > (aantal[$1]!, $0) }
            .compactMap { nieuwste[$0]?.naam }
    }

    /// Als `namen`, aangevuld met namen die alleen bij oefeningen voorkomen (nieuwste eerst, achteraan).
    static func namen(_ uitslagen: [Uitslag], oefenen: [OefenUitslag]) -> [String] {
        var lijst = namen(uitslagen)
        var bekend = Set(lijst.map(sleutel))
        for o in oefenen.sorted(by: { $0.datum > $1.datum }) {
            let k = sleutel(o.naam)
            guard !k.isEmpty, bekend.insert(k).inserted else { continue }
            lijst.append(o.naam.trimmingCharacters(in: .whitespaces))
        }
        return lijst
    }

    /// Per spel dat deze speler oefende: beste score en aantal keer gespeeld (in de volgorde van de spellen).
    /// Uitgooi-training staat per bereik apart.
    static func oefenen(_ naam: String, _ lijst: [OefenUitslag])
        -> [(soort: OefenSoort, bereik: UitgooiBereik?, beste: Int, aantal: Int)] {
        var uit: [(soort: OefenSoort, bereik: UitgooiBereik?, beste: Int, aantal: Int)] = []
        for soort in OefenSoort.allCases {
            let bereiken: [UitgooiBereik?] = soort == .uitgooi ? UitgooiBereik.allCases.map { $0 } : [nil]
            for bereik in bereiken {
                guard let beste = OefenUitslag.beste(soort, naam: naam, bereik: bereik, in: lijst) else { continue }
                let aantal = OefenUitslag.rijen(soort, naam: naam, bereik: bereik, in: lijst).count
                uit.append((soort, bereik, beste, aantal))
            }
        }
        return uit
    }

    /// Eén speler in één potje: de plek in de lijsten, of `nil` als hij niet meedeed.
    private static func plek(_ k: String, in u: Uitslag) -> Int? {
        u.namen.indices.first { sleutel(u.namen[$0]) == k && telt(u, $0) }
    }

    /// Waarde op plek `i`; ontbreekt hij (oude uitslag of ongelijke lijsten), dan `nil`.
    private static func waarde<T>(_ lijst: [T], _ i: Int) -> T? {
        i >= 0 && i < lijst.count ? lijst[i] : nil
    }

    private static func gemiddeld(_ lijst: [Double]) -> Double {
        lijst.isEmpty ? 0 : lijst.reduce(0, +) / Double(lijst.count)
    }

    /// Cricket-potjes van deze speler; `nil` als hij er geen speelde.
    static func cricket(_ naam: String, _ uitslagen: [Uitslag]) -> CricketStatistiek? {
        let k = sleutel(naam)
        let potjes = uitslagen.filter(\.isCricket).compactMap { u in plek(k, in: u).map { (u, $0) } }
        guard !potjes.isEmpty else { return nil }
        let marks = potjes.compactMap { waarde($0.0.marksPerRonde, $0.1) }
        return CricketStatistiek(potjes: potjes.count,
                                 gewonnen: potjes.filter { $0.0.winnaar == $0.1 }.count,
                                 besteMarks: marks.max() ?? 0)
    }

    static func speler(_ naam: String, _ uitslagen: [Uitslag]) -> SpelerStatistiek {
        let k = sleutel(naam)
        let potjes = uitslagen.filter { $0.soort == "x01" }
            .compactMap { u in plek(k, in: u).map { (u, $0) } }
            .sorted { $0.0.datum < $1.0.datum }

        // Een potje met één speler telt als gespeeld en als gewonnen (het potje is uitgespeeld).
        let gewonnen = potjes.filter { $0.0.winnaar == $0.1 }.count
        let gemiddeldes = potjes.compactMap { waarde($0.0.gemiddeldes, $0.1) }
        let eerste = potjes.compactMap { waarde($0.0.eersteNegen, $0.1) }
        let kansen = potjes.compactMap { p -> (kansen: Int, benut: Int)? in
            guard let a = waarde(p.0.uitgooiKansen, p.1), let b = waarde(p.0.uitgooiBenut, p.1) else { return nil }
            return (a, b)
        }
        let totaalKansen = kansen.reduce(0) { $0 + $1.kansen }
        let totaalBenut = kansen.reduce(0) { $0 + $1.benut }
        let verloop = potjes.suffix(verloopMax).compactMap { p -> (datum: Date, gemiddelde: Double)? in
            waarde(p.0.gemiddeldes, p.1).map { (p.0.datum, $0) }
        }
        // Alleen 501: een 301-leg is korter en zou het record voorgoed misleidend maken.
        let legs = potjes.filter { $0.0.startScore == 501 }
            .compactMap { waarde($0.0.besteLeg, $0.1) }.filter { $0 > 0 }
        let naamTekst = potjes.last.flatMap { waarde($0.0.namen, $0.1) }?
            .trimmingCharacters(in: .whitespaces) ?? naam

        return SpelerStatistiek(
            naam: naamTekst,
            potjes: potjes.count,
            gewonnen: gewonnen,
            gemiddelde: gemiddeld(gemiddeldes),
            besteGemiddelde: gemiddeldes.max() ?? 0,
            eersteNegen: gemiddeld(eerste),
            uitgooiPercentage: totaalKansen > 0 ? Double(totaalBenut) / Double(totaalKansen) * 100 : nil,
            honderdTachtigs: potjes.compactMap { waarde($0.0.honderdTachtigs, $0.1) }.reduce(0, +),
            hoogsteUitgooi: potjes.compactMap { waarde($0.0.hoogsteUitgooi, $0.1) }.max() ?? 0,
            besteLeg: legs.min(),
            verloop: verloop)
    }
}
