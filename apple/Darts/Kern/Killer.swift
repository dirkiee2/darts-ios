import Foundation

/// Instellingen van een Killer-potje. Buiten het bereik (2…8 spelers, elk een eigen getal 1…20,
/// 1…5 levens, beginner bestaat) is een programmeerfout: `KillerSpel.init` stopt dan met `precondition`.
struct KillerInstellingen: Codable, Equatable, Sendable {
    var spelers: [String]
    /// Per speler het eigen getal (1…20, allemaal verschillend).
    var nummers: [Int]
    var levens: Int = 3
    var beginner: Int = 0

    /// Loot `aantal` verschillende getallen 1…20.
    static func loting<G: RandomNumberGenerator>(aantal: Int, rng: inout G) -> [Int] {
        precondition((0...20).contains(aantal), "Killer: hooguit 20 getallen te loten")
        return Array(Array(1...20).shuffled(using: &rng).prefix(aantal))
    }
}

/// Wat de laatste pijl deed.
enum KillerGebeurtenis: Equatable, Sendable {
    case killer(Int)
    case levenKwijt(Int)
    case uit(Int)
    case gewonnen(Int)
    case niets
}

struct KillerStand: Equatable, Sendable {
    var levens: [Int]
    var killer: [Bool]
    var aanBeurt: Int
    /// Hoeveelste pijl van de beurt (0…2). Na de winst op de derde pijl staat hij op 3.
    var pijlInBeurt: Int
    /// Wie het eerst uit ging, eerst.
    var uitVolgorde: [Int]
    var winnaar: Int?
    /// Pijlen van de lopende beurt (index van de geraakte speler, nil is mis).
    var beurt: [Int?]
    var laatste: KillerGebeurtenis?

    /// Winnaar eerst, dan wie het laatst uit ging, enzovoort. Leeg zolang er geen winnaar is.
    var eindvolgorde: [Int] {
        guard let w = winnaar else { return [] }
        return [w] + uitVolgorde.reversed()
    }
}

struct KillerSpel: Codable, Equatable, Sendable {
    let instellingen: KillerInstellingen
    /// De bron van alles: `stand` speelt deze pijlen opnieuw af. Index van de speler wiens dubbel
    /// geraakt is; nil is mis.
    private(set) var pijlen: [Int?] = []

    init(_ i: KillerInstellingen) {
        precondition(Self.geldig(i), "Killer: 2 tot 8 spelers met eigen getal 1 tot 20, 1 tot 5 levens, beginner bestaat")
        instellingen = i
    }

    private static func geldig(_ i: KillerInstellingen) -> Bool {
        (2...8).contains(i.spelers.count)
            && i.nummers.count == i.spelers.count
            && Set(i.nummers).count == i.nummers.count
            && i.nummers.allSatisfy { (1...20).contains($0) }
            && (1...5).contains(i.levens)
            && i.spelers.indices.contains(i.beginner)
    }

    private enum CodingKeys: String, CodingKey { case instellingen, pijlen }

    /// Opgeslagen gegevens kunnen kapot zijn: dan een fout gooien in plaats van crashen.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let i = try c.decode(KillerInstellingen.self, forKey: .instellingen)
        let p = try c.decode([Int?].self, forKey: .pijlen)
        func fout(_ tekst: String) -> DecodingError {
            .dataCorrupted(.init(codingPath: c.codingPath, debugDescription: tekst))
        }
        guard Self.geldig(i) else { throw fout("Ongeldige Killer-instellingen") }
        guard p.allSatisfy({ Self.geldig($0, spelers: i.spelers.count) }) else { throw fout("Ongeldige pijl") }
        var spel = KillerSpel(i)
        for pijl in p {
            guard spel.stand.winnaar == nil else { throw fout("Pijl na de winst") }
            spel.pijlen.append(pijl)
        }
        self = spel
    }

    private static func geldig(_ doel: Int?, spelers: Int) -> Bool {
        guard let d = doel else { return true }
        return (0..<spelers).contains(d)
    }

    private var aantal: Int { instellingen.spelers.count }

    /// De stand, afgeleid uit alle pijlen.
    var stand: KillerStand {
        var s = KillerStand(levens: Array(repeating: instellingen.levens, count: aantal),
                            killer: Array(repeating: false, count: aantal),
                            aanBeurt: instellingen.beginner, pijlInBeurt: 0,
                            uitVolgorde: [], winnaar: nil, beurt: [], laatste: nil)
        for p in pijlen where s.winnaar == nil { pasToe(p, op: &s) }
        return s
    }

    private func pasToe(_ doel: Int?, op s: inout KillerStand) {
        let w = s.aanBeurt
        var gebeurtenis = KillerGebeurtenis.niets
        if let d = doel {
            if d == w {
                if s.killer[w] {
                    gebeurtenis = verliesLeven(w, &s)
                } else {
                    s.killer[w] = true
                    gebeurtenis = .killer(w)
                }
            } else if s.killer[w], s.levens[d] > 0 {
                gebeurtenis = verliesLeven(d, &s)
            }
        }
        s.beurt.append(doel)
        s.pijlInBeurt += 1
        s.laatste = gebeurtenis
        let over = s.levens.indices.filter { s.levens[$0] > 0 }
        if over.count == 1 {
            s.winnaar = over[0]
            s.laatste = .gewonnen(over[0])
        } else if s.pijlInBeurt == 3 || s.levens[w] == 0 {
            s.aanBeurt = volgende(na: w, levens: s.levens)
            s.pijlInBeurt = 0
            s.beurt = []
        }
    }

    private func verliesLeven(_ i: Int, _ s: inout KillerStand) -> KillerGebeurtenis {
        s.levens[i] -= 1
        guard s.levens[i] == 0 else { return .levenKwijt(i) }
        s.uitVolgorde.append(i)
        return .uit(i)
    }

    private func volgende(na i: Int, levens: [Int]) -> Int {
        var n = (i + 1) % aantal
        while levens[n] == 0 { n = (n + 1) % aantal }
        return n
    }

    /// Eén pijl voor degene die aan de beurt is: `doel` is de speler wiens dubbel geraakt is, nil is mis.
    /// Doet niets na de winst of bij een speler die niet bestaat.
    mutating func gooi(_ doel: Int?) {
        guard stand.winnaar == nil, Self.geldig(doel, spelers: aantal) else { return }
        pijlen.append(doel)
    }

    mutating func ongedaan() {
        if !pijlen.isEmpty { pijlen.removeLast() }
    }
}
