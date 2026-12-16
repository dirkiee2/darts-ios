import Foundation

/// Eén beurt van de bot: de pijlen tot en met de laatste die hij gooide.
struct BotBeurt: Equatable, Sendable {
    /// Bijvoorbeeld "T20", "5", "D16", "Bull", "25" of "0" (naast het bord).
    let pijlen: [String]
    /// Punten van deze beurt; 0 bij een bust.
    let score: Int
    let uit: Bool
    let bust: Bool
}

/// Rekenkern van de dartbot (niveau 1...10): kiest per pijl een doel en raakt of mist volgens zijn niveau.
struct Dartbot: Sendable {
    let niveau: Int

    init(niveau: Int) { self.niveau = min(max(niveau, 1), 10) }

    /// Het gemiddelde (per 3 pijlen) dat het venster belooft: 1 → 20, 5 → 56, 10 → 100.
    static func verwachtGemiddelde(_ niveau: Int) -> Int {
        Int((20 + Double(niveau - 1) * 80 / 9).rounded())
    }

    /// De getallen in de volgorde waarin ze op het bord staan.
    static let bord = [20, 1, 18, 4, 13, 6, 10, 15, 2, 17, 3, 19, 7, 16, 8, 11, 14, 9, 12, 5]

    /// Kansen per niveau. `t` loopt van 0 (niveau 1) tot 1 (niveau 10); alles loopt er lineair mee op.
    /// Treble, dubbel en bull zijn moeilijker dan een enkel; lage niveaus missen dubbels vaker.
    struct Kansen {
        let enkel: Double
        let treble: Double
        let dubbel: Double
        let bull: Double
        /// Kans dat een misser helemaal naast het bord valt.
        let ernaast: Double
        /// Hoeveel plekken langs het bord een misser maximaal opschuift.
        let spreiding: Int

        /// Zelfde kansen met een eigen kans op enkel, treble en bull (voor Cricket).
        func verzwakt(enkel e: Double, treble t: Double, bull b: Double) -> Kansen {
            Kansen(enkel: enkel * e, treble: treble * t, dubbel: dubbel, bull: bull * b, ernaast: ernaast, spreiding: spreiding)
        }

        private init(enkel: Double, treble: Double, dubbel: Double, bull: Double, ernaast: Double, spreiding: Int) {
            self.enkel = enkel
            self.treble = treble
            self.dubbel = dubbel
            self.bull = bull
            self.ernaast = ernaast
            self.spreiding = spreiding
        }

        init(niveau: Int) {
            let t = Double(niveau - 1) / 9
            enkel = 0.50 + 0.47 * t
            treble = 0.03 + 0.52 * t
            dubbel = 0.08 + 0.50 * t
            bull = 0.03 + 0.37 * t
            ernaast = 0.24 * (1 - t) + 0.02
            spreiding = niveau <= 3 ? 4 : (niveau <= 6 ? 3 : 2)
        }
    }

    func beurt(rest: Int, rng: inout some RandomNumberGenerator) -> BotBeurt {
        let kansen = Kansen(niveau: niveau)
        var over = rest
        var pijlen: [String] = []
        var totaal = 0
        for _ in 0..<3 {
            let doel = Self.doel(rest: over)
            let (tekst, waarde, isDubbel) = Self.gooi(doel: doel, kansen: kansen, rng: &rng)
            pijlen.append(tekst)
            let nieuw = over - waarde
            if nieuw < 0 || nieuw == 1 || (nieuw == 0 && !isDubbel) {
                return BotBeurt(pijlen: pijlen, score: 0, uit: false, bust: true)
            }
            totaal += waarde
            over = nieuw
            if over == 0 { return BotBeurt(pijlen: pijlen, score: totaal, uit: true, bust: false) }
        }
        return BotBeurt(pijlen: pijlen, score: totaal, uit: false, bust: false)
    }

    /// Het doel voor de volgende pijl, als tekst zoals in `Uitgooi`.
    private static func doel(rest: Int) -> String {
        // Is er een route, dan gaat de eerste pijl daarvan voor (ook als er te weinig pijlen voor zijn).
        if rest <= 170, let route = Uitgooi.route(rest), let eerste = route.first { return eerste }
        // Geen route en laag: een enkel dat een even rest van hooguit 40 overlaat.
        if rest <= 60 {
            for n in stride(from: 20, through: 1, by: -1) where rest - n >= 2 && rest - n <= 40 && (rest - n) % 2 == 0 {
                return "\(n)"
            }
            return "1"
        }
        return "T20"
    }

    /// Gooit één pijl op `doel`; geeft tekst, punten en of het een dubbel (of bull) is.
    private static func gooi(doel: String, kansen: Kansen, rng: inout some RandomNumberGenerator) -> (String, Int, Bool) {
        let isBull = doel == "Bull"
        let isMidden = doel == "25"
        let ring = isBull || isMidden ? "B" : String(doel.prefix(1))
        let getal = Int(doel.dropFirst(ring == "T" || ring == "D" ? 1 : 0)) ?? 0
        var kans = kansen.enkel
        if ring == "T" { kans = kansen.treble }
        if ring == "D" { kans = kansen.dubbel }
        if isBull { kans = kansen.bull }
        if isMidden { kans = kansen.bull + (kansen.enkel - kansen.bull) / 2 }
        if Double.random(in: 0..<1, using: &rng) < kans {
            if isBull { return ("Bull", 50, true) }
            if isMidden { return ("25", 25, false) }
            return (doel, ring == "T" ? 3 * getal : (ring == "D" ? 2 * getal : getal), ring == "D")
        }
        return mis(getal: isBull || isMidden ? nil : getal, kansen: kansen, rng: &rng)
    }

    /// Een misser: een enkel van hetzelfde of een buurgetal, soms helemaal naast het bord.
    private static func mis(getal: Int?, kansen: Kansen, rng: inout some RandomNumberGenerator) -> (String, Int, Bool) {
        if Double.random(in: 0..<1, using: &rng) < kansen.ernaast { return ("0", 0, false) }
        let plek = bord.firstIndex(of: getal ?? 20) ?? 0
        let sprong = getal == nil ? Int.random(in: 0..<bord.count, using: &rng) : Int.random(in: -kansen.spreiding...kansen.spreiding, using: &rng)
        let nieuw = bord[(plek + sprong + bord.count) % bord.count]
        if getal == nil && sprong % 5 == 0 { return ("25", 25, false) }
        return ("\(nieuw)", nieuw, false)
    }
}
