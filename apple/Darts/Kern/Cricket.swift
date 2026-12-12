import Foundation

/// Instellingen van een Cricket-potje. Buiten het bereik (2…4 spelers, 1…5 legs, beginner bestaat)
/// is een programmeerfout: `CricketSpel.init` stopt dan met `precondition`. De schermen laten
/// alleen geldige keuzes toe, dus we klemmen niet stilletjes.
struct CricketInstellingen: Codable, Equatable, Sendable {
    var spelers: [String]
    /// Aantal legs om het potje te winnen (eerste tot).
    var legs: Int = 1
    var beginner: Int = 0
}

/// Eén gegooide pijl. `doel` is 15…20 of 25 (bull); nil is mis (dan is `keer` 0).
struct CricketPijl: Codable, Equatable, Sendable {
    let speler: Int
    let doel: Int?
    let keer: Int
}

struct CricketStand: Equatable, Sendable {
    /// Per speler: doel → 0…3 marks.
    var marks: [[Int: Int]]
    var punten: [Int]
    var legs: [Int]
    var aanBeurt: Int
    /// Hoeveelste pijl van de beurt (0…2).
    var pijlInBeurt: Int
    var legNummer: Int
    var winnaar: Int?
    /// Pijlen van de lopende beurt.
    var laatsteBeurt: [CricketPijl]
}

struct CricketSpel: Codable, Equatable, Sendable {
    static let doelen = [20, 19, 18, 17, 16, 15, 25]

    let instellingen: CricketInstellingen
    /// De bron van alles: `stand` speelt deze pijlen opnieuw af.
    private(set) var pijlen: [CricketPijl] = []

    init(_ i: CricketInstellingen) {
        precondition((2...4).contains(i.spelers.count), "Cricket heeft 2 tot 4 spelers")
        precondition((1...5).contains(i.legs), "Cricket: 1 tot 5 legs")
        precondition(i.spelers.indices.contains(i.beginner), "Cricket: beginner bestaat niet")
        instellingen = i
    }

    private var aantal: Int { instellingen.spelers.count }

    private func legStart(_ nummer: Int) -> Int { (instellingen.beginner + nummer) % aantal }

    /// De stand, afgeleid uit alle pijlen.
    var stand: CricketStand {
        var s = Self.legBegin(aantal: aantal)
        s.aanBeurt = legStart(0)
        for p in pijlen { pasToe(p, op: &s) }
        return s
    }

    private static func legBegin(aantal: Int) -> CricketStand {
        let leeg = Dictionary(uniqueKeysWithValues: doelen.map { ($0, 0) })
        return CricketStand(marks: Array(repeating: leeg, count: aantal),
                            punten: Array(repeating: 0, count: aantal),
                            legs: Array(repeating: 0, count: aantal),
                            aanBeurt: 0, pijlInBeurt: 0, legNummer: 0, winnaar: nil, laatsteBeurt: [])
    }

    /// Verwerkt één pijl in de stand; bij een gewonnen leg begint meteen de volgende.
    private func pasToe(_ p: CricketPijl, op s: inout CricketStand) {
        let w = p.speler
        if let d = p.doel, p.keer > 0 {
            let voor = s.marks[w][d] ?? 0
            s.marks[w][d] = min(3, voor + p.keer)
            let extra = max(0, voor + p.keer - 3)
            let anderOpen = s.marks.indices.contains { $0 != w && (s.marks[$0][d] ?? 0) < 3 }
            if extra > 0 && anderOpen { s.punten[w] += extra * d }
        }
        s.laatsteBeurt.append(p)
        s.pijlInBeurt += 1
        if wintLeg(w, s) {
            s.legs[w] += 1
            if s.legs[w] >= instellingen.legs {
                s.winnaar = w
                return
            }
            s = nieuweLeg(na: s)
        } else if s.pijlInBeurt == 3 {
            s.aanBeurt = (s.aanBeurt + 1) % aantal
            s.pijlInBeurt = 0
            s.laatsteBeurt = []
        }
    }

    private func wintLeg(_ w: Int, _ s: CricketStand) -> Bool {
        guard Self.doelen.allSatisfy({ (s.marks[w][$0] ?? 0) >= 3 }) else { return false }
        let anderen = s.punten.indices.filter { $0 != w }.map { s.punten[$0] }
        return s.punten[w] >= (anderen.max() ?? 0)
    }

    private func nieuweLeg(na s: CricketStand) -> CricketStand {
        var n = Self.legBegin(aantal: aantal)
        n.legs = s.legs
        n.legNummer = s.legNummer + 1
        n.aanBeurt = legStart(n.legNummer)
        return n
    }

    /// Gooit één pijl voor degene die aan de beurt is. `doel` nil is mis.
    @discardableResult
    mutating func gooi(doel: Int?, keer: Int) throws -> Gebeurtenis {
        let voor = stand
        if voor.winnaar != nil { throw Invoerfout.potjeIsKlaar }
        if let d = doel {
            guard Self.doelen.contains(d), (1...3).contains(keer), !(d == 25 && keer == 3) else {
                throw Invoerfout.onmogelijk
            }
        }
        let p = CricketPijl(speler: voor.aanBeurt, doel: doel, keer: doel == nil ? 0 : keer)
        pijlen.append(p)
        let na = stand
        if let w = na.winnaar { return .potjeGewonnen(w) }
        if na.legNummer > voor.legNummer { return .legGewonnen(p.speler) }
        return .beurt
    }

    mutating func ongedaan() {
        if !pijlen.isEmpty { pijlen.removeLast() }
    }

    /// Alle raak-marks (ook die op al gesloten getallen en die scoorden) per gegooide ronde van drie pijlen.
    func marksPerRonde(_ s: Int) -> Double {
        let eigen = pijlen.filter { $0.speler == s }
        guard !eigen.isEmpty else { return 0 }
        let marks = eigen.reduce(0) { $0 + ($1.doel == nil ? 0 : $1.keer) }
        return Double(marks) / (Double(eigen.count) / 3)
    }
}
