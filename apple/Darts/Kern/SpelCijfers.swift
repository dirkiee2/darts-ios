import Foundation

/// Extra cijfers per speler, allemaal uitgerekend uit de beurten.
extension Spel {
    /// Per beurt de toestand vóór die beurt (zelfde replay als `bereken`).
    static func verloop(_ i: Instellingen, _ beurten: [Beurt]) -> [(rest: Int, isIn: Bool, leg: Int)] {
        var uit: [(rest: Int, isIn: Bool, leg: Int)] = []
        uit.reserveCapacity(beurten.count)
        _ = speel(i, beurten) { index, s in
            let wie = beurten[index].speler
            uit.append((rest: s.rest[wie], isIn: s.isIn[wie], leg: s.legNummer))
        }
        return uit
    }

    /// 3-dart-gemiddelde over de eerste drie beurten van elke leg (een bust telt als 0).
    func eersteNegen(_ s: Int) -> Double {
        let v = Spel.verloop(instellingen, beurten)
        var perLeg: [Int: Int] = [:]
        var punten = 0
        var aantalBeurten = 0
        for (b, toestand) in zip(beurten, v) where b.speler == s {
            let gedaan = perLeg[toestand.leg, default: 0]
            guard gedaan < 3 else { continue }
            perLeg[toestand.leg] = gedaan + 1
            punten += b.score
            aantalBeurten += 1
        }
        guard aantalBeurten > 0 else { return 0 }
        return Double(punten) / Double(aantalBeurten)  // 3 pijlen per beurt: punten / (3 * beurten) * 3
    }

    /// Aantal beurten van deze speler met een score in `bereik`.
    func aantalTussen(_ s: Int, _ bereik: ClosedRange<Int>) -> Int {
        beurten.filter { $0.speler == s && bereik.contains($0.score) }.count
    }

    /// Minste pijlen waarmee deze speler een leg won.
    func besteLeg(_ s: Int) -> Int? {
        let v = Spel.verloop(instellingen, beurten)
        var pijlenPerLeg: [Int: Int] = [:]
        var gewonnen: [Int] = []
        for (b, toestand) in zip(beurten, v) where b.speler == s {
            pijlenPerLeg[toestand.leg, default: 0] += b.pijlen
            if b.uit { gewonnen.append(toestand.leg) }
        }
        return gewonnen.compactMap { pijlenPerLeg[$0] }.min()
    }

    /// Kansen: beurten die begonnen op een rest die in één beurt uit kan (bij double-in alleen
    /// als de speler al "in" is). Benut: de beurt waarmee de leg werd uitgegooid.
    func uitgooiKansen(_ s: Int) -> (kansen: Int, benut: Int) {
        let v = Spel.verloop(instellingen, beurten)
        var kansen = 0
        var benut = 0
        for (b, toestand) in zip(beurten, v) where b.speler == s {
            guard toestand.isIn, Uitgooi.kanUitgooien(toestand.rest) else { continue }
            kansen += 1
            if b.uit { benut += 1 }
        }
        return (kansen, benut)
    }
}
