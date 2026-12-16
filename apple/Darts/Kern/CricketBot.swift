import Foundation

/// Rekenkern van Dartbot in Cricket: kiest per pijl een doel en raakt of mist volgens zijn niveau.
/// Hergebruikt de kansen van de X01-Dartbot (`Dartbot.Kansen`), zodat het niveau overal hetzelfde betekent.
struct CricketBot: Sendable {
    let niveau: Int

    init(niveau: Int) { self.niveau = min(max(niveau, 1), 10) }

    /// Cricket is moeilijker dan het lijkt: elke pijl telt maar als hij een Cricket-getal raakt en de bot mikt op een treble.
    /// Daarom raakt hij hier minder vaak dan in X01 (vaste factoren op de X01-kansen, zodat het niveau meeloopt).
    static let trebleFactor = 0.5
    static let enkelFactor = 0.4
    /// De dubbele bull is op niveau 10 zo moeilijk als een treble (anders is hij makkelijker dan T20).
    static let bullFactor = 0.5

    /// Schatting van de marks per ronde bij dit niveau (lineair door de gemeten waarden, zie `CricketBotTests`).
    static func verwachtMarks(_ niveau: Int) -> Double {
        let n = Double(min(max(niveau, 1), 10))
        return marksNiveau1 + (marksNiveau10 - marksNiveau1) * (n - 1) / 9
    }
    static let marksNiveau1 = 1.09
    static let marksNiveau10 = 3.44

    /// Eén pijl voor speler `ik`: `doel` is 15…20 of 25 (nil = mis), `keer` 1…3 (bij mis 0).
    func pijl(stand: CricketStand, ik: Int, rng: inout some RandomNumberGenerator) -> (doel: Int?, keer: Int) {
        let kansen = Dartbot.Kansen(niveau: niveau).verzwakt(enkel: Self.enkelFactor, treble: Self.trebleFactor, bull: Self.bullFactor)
        let mik = Self.doel(stand: stand, ik: ik)
        if mik == 25 { return Self.gooiBull(kansen: kansen, rng: &rng) }
        return Self.gooiGetal(mik, kansen: kansen, rng: &rng)
    }

    /// Het getal waarop hij mikt (15…20 of 25).
    static func doel(stand: CricketStand, ik: Int) -> Int {
        let anderen = stand.marks.indices.filter { $0 != ik }
        let achter = stand.punten[ik] <= (anderen.map { stand.punten[$0] }.max() ?? 0)
        func dicht(_ s: Int, _ d: Int) -> Bool { (stand.marks[s][d] ?? 0) >= 3 }
        let open = CricketSpel.doelen.filter { !dicht(ik, $0) }
        // Scoren: een getal dat hij dicht heeft en waar een ander nog open voor staat.
        let scoor = CricketSpel.doelen.first { d in dicht(ik, d) && anderen.contains { !dicht($0, d) } }
        if achter, let d = scoor { return d }
        if let d = open.first { return d }
        return scoor ?? CricketSpel.doelen[0]
    }

    /// Mikken op de treble van `getal`.
    private static func gooiGetal(_ getal: Int, kansen: Dartbot.Kansen, rng: inout some RandomNumberGenerator) -> (doel: Int?, keer: Int) {
        if Double.random(in: 0..<1, using: &rng) < kansen.treble { return (getal, 3) }
        if Double.random(in: 0..<1, using: &rng) < kansen.enkel { return (getal, 1) }
        if Double.random(in: 0..<1, using: &rng) < kansen.ernaast { return (nil, 0) }
        // Een buurgetal op het bord; telt alleen als dat een Cricket-getal is.
        let plek = Dartbot.bord.firstIndex(of: getal) ?? 0
        let sprong = Int.random(in: -kansen.spreiding...kansen.spreiding, using: &rng)
        let buur = Dartbot.bord[(plek + sprong + Dartbot.bord.count) % Dartbot.bord.count]
        if CricketSpel.doelen.contains(buur) { return (buur, 1) }
        return (nil, 0)
    }

    /// Mikken op de bull: bull telt dubbel, de buitenste ring (25) enkel.
    private static func gooiBull(kansen: Dartbot.Kansen, rng: inout some RandomNumberGenerator) -> (doel: Int?, keer: Int) {
        if Double.random(in: 0..<1, using: &rng) < kansen.bull { return (25, 2) }
        if Double.random(in: 0..<1, using: &rng) < max(0.05, (kansen.enkel - kansen.bull) / 2) { return (25, 1) }
        return (nil, 0)
    }
}
