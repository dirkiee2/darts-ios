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
    /// Eerst een dubbel gooien voordat er punten tellen.
    var doubleIn: Bool = false
    /// Niveau 1...10; als gezet is speler 1 de dartbot.
    var dartbot: Int? = nil
}

extension Instellingen {
    private enum CodingKeys: String, CodingKey {
        case spelers, legsPerSet, sets, beginner, startScore, doubleIn, dartbot
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        spelers = try c.decode([String].self, forKey: .spelers)
        legsPerSet = try c.decodeIfPresent(Int.self, forKey: .legsPerSet) ?? 3
        sets = try c.decodeIfPresent(Int.self, forKey: .sets) ?? 1
        beginner = try c.decodeIfPresent(Int.self, forKey: .beginner) ?? 0
        startScore = try c.decodeIfPresent(Int.self, forKey: .startScore) ?? 501
        doubleIn = try c.decodeIfPresent(Bool.self, forKey: .doubleIn) ?? false
        dartbot = try c.decodeIfPresent(Int.self, forKey: .dartbot)
    }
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
    /// Alleen aanwezig bij invoer per pijl. Oudere potjes bevatten alleen een totaal.
    var worpen: [X01Pijl]? = nil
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
    /// Per speler: staat hij "in" (zonder double-in altijd waar; reset per leg).
    var isIn: [Bool] = []
}

/// Een potje 501. De beurten zijn de bron; al het andere wordt eruit uitgerekend,
/// zodat ongedaan maken gewoon de laatste beurt weghaalt.
struct Spel: Codable, Equatable, Sendable {
    let instellingen: Instellingen
    private(set) var beurten: [Beurt] = []
    private var lopend: [X01Pijl]?
    var worpen: [X01Pijl] { lopend ?? [] }

    init(_ instellingen: Instellingen) {
        self.instellingen = instellingen
    }

    var aantal: Int { instellingen.spelers.count }

    /// Op het bord telt een onvoltooide beurt al mee, in de statistieken pas na afloop.
    var stand: Stand {
        var s = Spel.bereken(instellingen, beurten)
        if let lopend {
            let wie = s.aanBeurt
            let score = X01Pijl.totaal(lopend, isIn: s.isIn[wie])
            s.rest[wie] -= score
            if score > 0 { s.isIn[wie] = true }
        }
        return s
    }

    var beurtTotaal: Int {
        guard let lopend else { return 0 }
        let start = Spel.bereken(instellingen, beurten)
        return X01Pijl.totaal(lopend, isIn: start.isIn[start.aanBeurt])
    }

    static func bereken(_ i: Instellingen, _ beurten: [Beurt]) -> Stand {
        speel(i, beurten, voor: nil)
    }

    /// Eén replay voor `bereken` en `verloop`; `voor` krijgt per beurt de stand vóór die beurt.
    static func speel(_ i: Instellingen, _ beurten: [Beurt],
                      voor: ((Int, Stand) -> Void)?) -> Stand {
        let n = i.spelers.count
        var s = Stand(rest: Array(repeating: i.startScore, count: n),
                      legs: Array(repeating: 0, count: n),
                      legsTotaal: Array(repeating: 0, count: n),
                      sets: Array(repeating: 0, count: n),
                      aanBeurt: i.beginner % max(n, 1),
                      isIn: Array(repeating: !i.doubleIn, count: n))
        for (index, b) in beurten.enumerated() {
            voor?(index, s)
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
                s.isIn = Array(repeating: !i.doubleIn, count: n)
                s.aanBeurt = (i.beginner + s.legNummer) % n
                s.legStart = index + 1
            } else {
                s.rest[b.speler] -= b.score
                if b.score > 0 { s.isIn[b.speler] = true }
                s.aanBeurt = (b.speler + 1) % n
            }
        }
        return s
    }

    // MARK: Spelen

    static func mogelijk(_ score: Int) -> Bool {
        Uitgooi.mogelijkeTotalen.contains(score)
    }

    enum Voorbeeld: Equatable {
        case rest(Int), bust, uit, ongeldig
    }

    /// Reken op een kopie zodat de voorvertoning exact dezelfde regels gebruikt als de invoer.
    func voorbeeld(_ score: Int) -> Voorbeeld {
        var kopie = self
        guard let resultaat = try? kopie.gooi(score) else { return .ongeldig }
        switch resultaat {
        case .bust: return .bust
        case .beurt:
            let nu = stand
            return .rest(nu.rest[nu.aanBeurt] - score)
        case .legGewonnen, .setGewonnen, .potjeGewonnen: return .uit
        }
    }

    @discardableResult
    mutating func gooi(_ score: Int, pijlen: Int = 3) throws -> Gebeurtenis {
        let s = stand
        guard s.winnaar == nil else { throw Invoerfout.potjeIsKlaar }
        guard lopend == nil else { throw Invoerfout.onmogelijk }
        guard score <= 180 else { throw Invoerfout.teHoog }
        guard score >= 0, Spel.mogelijk(score) else { throw Invoerfout.onmogelijk }
        let wie = s.aanBeurt
        // Nog niet "in" (double-in): alleen totalen die met een dubbel of de Bull als eerste pijl kunnen.
        if !s.isIn[wie], !Uitgooi.mogelijkeDoubleInTotalen.contains(score) { throw Invoerfout.onmogelijk }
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

    /// Legt een bust vast voor wie aan de beurt is (0 punten, 3 pijlen).
    @discardableResult
    mutating func gooiBust() throws -> Gebeurtenis {
        let s = stand
        guard s.winnaar == nil else { throw Invoerfout.potjeIsKlaar }
        guard lopend == nil else { throw Invoerfout.onmogelijk }
        beurten.append(Beurt(speler: s.aanBeurt, score: 0, bust: true, pijlen: 3, uit: false))
        return .bust
    }

    /// Nil zolang dezelfde speler nog een pijl mag gooien.
    @discardableResult
    mutating func gooiPijl(_ vak: Int, keer: Int = 1) throws -> Gebeurtenis? {
        guard let pijl = X01Pijl(vak, keer: keer) else { throw Invoerfout.onmogelijk }
        let start = Spel.bereken(instellingen, beurten)
        guard start.winnaar == nil else { throw Invoerfout.potjeIsKlaar }
        let wie = start.aanBeurt
        let reeks = worpen + [pijl]
        let score = X01Pijl.totaal(reeks, isIn: start.isIn[wie])
        let rest = start.rest[wie] - score
        let bust = rest < 0 || rest == 1 || (rest == 0 && !pijl.isDubbel)
        guard bust || rest == 0 || reeks.count == 3 else {
            lopend = reeks
            return nil
        }

        // Boek één volledige beurt vanaf de oorspronkelijke stand. Ook bij een vroege bust
        // vervallen alle punten, terwijl de werkelijk gegooide pijlen corrigeerbaar blijven.
        var klaar = self
        klaar.lopend = nil
        let resultaat = try bust ? klaar.gooiBust() : klaar.gooi(score, pijlen: reeks.count)
        klaar.beurten[klaar.beurten.count - 1].worpen = reeks
        self = klaar
        return resultaat
    }

    mutating func wisLopendePijlen() {
        lopend = nil
    }

    mutating func ongedaan(perPijl: Bool = false) {
        if let lopend {
            self.lopend = lopend.count > 1 ? Array(lopend.dropLast()) : nil
        } else if let laatste = beurten.popLast(), perPijl,
                  let reeks = laatste.worpen, reeks.count > 1 {
            lopend = Array(reeks.dropLast())
        }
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
