import Foundation

/// Hoe een potje gespeeld wordt.
struct Instellingen: Codable, Equatable, Sendable {
    var spelers: [String]
    /// Legs nodig om een set te winnen (first to).
    var legsPerSet: Int = 3
    /// Sets nodig om het potje te winnen (first to). 1 = alleen legs.
    var sets: Int = 1
    /// Wie de eerste leg begint.
    var beginner: Int = 0
    var startScore: Int = 501
}

/// Eén beurt van drie pijlen.
struct Beurt: Codable, Equatable, Sendable {
    let speler: Int
    /// Punten die tellen (0 bij een bust).
    let score: Int
    let bust: Bool
    let pijlen: Int
    /// Met deze beurt is de leg uitgegooid.
    let uit: Bool
}

enum Invoerfout: Error, Equatable {
    case teHoog
    case onmogelijk
    case uitgooiOnmogelijk
    case potjeIsKlaar
}

enum Gebeurtenis: Equatable, Sendable {
    case beurt
    case bust
    case legGewonnen(Int)
    case setGewonnen(Int)
    case potjeGewonnen(Int)
}

/// De stand, afgeleid uit alle beurten.
struct Stand: Equatable, Sendable {
    var rest: [Int]
    var legs: [Int]
    var legsTotaal: [Int]
    var sets: [Int]
    var legNummer = 0
    var setNummer = 0
    var aanBeurt: Int
    var winnaar: Int?
    var legStart = 0
}

/// Een potje 501. De beurten zijn de bron; al het andere wordt eruit uitgerekend,
/// zodat ongedaan maken gewoon de laatste beurt weghaalt.
struct Spel: Codable, Equatable, Sendable {
    let instellingen: Instellingen
    private(set) var beurten: [Beurt] = []

    init(_ instellingen: Instellingen) {
        self.instellingen = instellingen
    }

    var aantal: Int { instellingen.spelers.count }

    var stand: Stand { Spel.bereken(instellingen, beurten) }

    static func bereken(_ i: Instellingen, _ beurten: [Beurt]) -> Stand {
        let n = i.spelers.count
        var s = Stand(rest: Array(repeating: i.startScore, count: n),
                      legs: Array(repeating: 0, count: n),
                      legsTotaal: Array(repeating: 0, count: n),
                      sets: Array(repeating: 0, count: n),
                      aanBeurt: i.beginner % max(n, 1))
        for (index, b) in beurten.enumerated() {
            if b.uit {
                s.legs[b.speler] += 1
                s.legsTotaal[b.speler] += 1
                s.legNummer += 1
                if s.legs[b.speler] >= i.legsPerSet {
                    s.sets[b.speler] += 1
                    s.setNummer += 1
                    s.legs = Array(repeating: 0, count: n)
                    if s.sets[b.speler] >= i.sets { s.winnaar = b.speler }
                }
                s.rest = Array(repeating: i.startScore, count: n)
                s.aanBeurt = (i.beginner + s.legNummer) % n
                s.legStart = index + 1
            } else {
                s.rest[b.speler] -= b.score
                s.aanBeurt = (b.speler + 1) % n
            }
        }
        return s
    }

    // MARK: Spelen

    static func mogelijk(_ score: Int) -> Bool {
        Uitgooi.mogelijkeTotalen.contains(score)
    }

    @discardableResult
    mutating func gooi(_ score: Int, pijlen: Int = 3) throws -> Gebeurtenis {
        let s = stand
        guard s.winnaar == nil else { throw Invoerfout.potjeIsKlaar }
        guard score <= 180 else { throw Invoerfout.teHoog }
        guard score >= 0, Spel.mogelijk(score) else { throw Invoerfout.onmogelijk }
        let wie = s.aanBeurt
        let rest = s.rest[wie]
        let na = rest - score
        if na == 0 {
            guard Uitgooi.kanUitgooien(rest) else { throw Invoerfout.uitgooiOnmogelijk }
            let minst = Uitgooi.minstePijlen(rest) ?? 3
            let p = min(3, max(minst, pijlen))
            beurten.append(Beurt(speler: wie, score: score, bust: false, pijlen: p, uit: true))
            let nieuw = stand
            if nieuw.winnaar != nil { return .potjeGewonnen(wie) }
            if nieuw.setNummer > s.setNummer { return .setGewonnen(wie) }
            return .legGewonnen(wie)
        }
        if na < 0 || na == 1 {
            beurten.append(Beurt(speler: wie, score: 0, bust: true, pijlen: 3, uit: false))
            return .bust
        }
        beurten.append(Beurt(speler: wie, score: score, bust: false, pijlen: 3, uit: false))
        return .beurt
    }

    mutating func ongedaan() {
        if !beurten.isEmpty { beurten.removeLast() }
    }

    // MARK: Cijfers

    /// 3-dart-gemiddelde over het hele potje.
    func gemiddelde(_ speler: Int) -> Double {
        let eigen = beurten.filter { $0.speler == speler }
        let pijlen = eigen.reduce(0) { $0 + $1.pijlen }
        guard pijlen > 0 else { return 0 }
        let punten = eigen.reduce(0) { $0 + $1.score }
        return Double(punten) / Double(pijlen) * 3
    }

    /// Laatste beurt van deze speler in de huidige leg.
    func laatste(_ speler: Int) -> Beurt? {
        let s = stand
        guard s.legStart < beurten.count else { return nil }
        return beurten[s.legStart...].last { $0.speler == speler }
    }

    func hoogste(_ speler: Int) -> Int {
        beurten.filter { $0.speler == speler }.map(\.score).max() ?? 0
    }

    func honderdTachtigs(_ speler: Int) -> Int {
        beurten.filter { $0.speler == speler && $0.score == 180 }.count
    }

    func hoogsteUitgooi(_ speler: Int) -> Int {
        beurten.filter { $0.speler == speler && $0.uit }.map(\.score).max() ?? 0
    }

    /// Hetzelfde potje opnieuw, de ander begint.
    func revanche() -> Spel {
        var i = instellingen
        i.beginner = (i.beginner + 1) % max(aantal, 1)
        return Spel(i)
    }
}
