import Foundation

enum NaPoule: String, Codable, CaseIterable, Sendable { case niets, finale, halveFinales }

enum Fase: String, Codable, Sendable { case poule, halveFinale, finale }

/// Eén potje in het toernooi. `a` en `b` zijn speler-indexen; nil = nog onbekend (knock-out).
struct Wedstrijd: Codable, Equatable, Identifiable, Sendable {
    let id: Int
    let fase: Fase
    var a: Int?
    var b: Int?
    /// Afgelopen potje met alle beurten; nil = nog te spelen. Speler 0 in het spel is `a`, speler 1 is `b`.
    var spel: Spel?

    /// Het potje is uitgespeeld (er is een winnaar).
    var gespeeld: Bool { winnaar != nil }

    /// Speler-index van de winnaar.
    var winnaar: Int? {
        guard let w = spel?.stand.winnaar else { return nil }
        return w == 0 ? a : b
    }
}

struct StandRegel: Equatable, Sendable {
    let speler: Int
    let gespeeld: Int
    let gewonnen: Int
    let legsVoor: Int
    let legsTegen: Int
    let gemiddelde: Double
    var saldo: Int { legsVoor - legsTegen }
}

struct Toernooi: Codable, Equatable, Identifiable, Sendable {
    let id: UUID
    let spelers: [String]
    let startScore: Int
    let pouleBestOf: Int
    let naPoule: NaPoule
    let knockoutBestOf: Int
    private(set) var wedstrijden: [Wedstrijd]

    init(id: UUID = UUID(), spelers: [String], startScore: Int, pouleBestOf: Int,
         naPoule: NaPoule, knockoutBestOf: Int) {
        self.id = id
        self.spelers = spelers
        self.startScore = startScore
        self.pouleBestOf = pouleBestOf
        self.naPoule = naPoule
        self.knockoutBestOf = knockoutBestOf
        var lijst: [Wedstrijd] = Toernooi.pouleVolgorde(spelers.count).enumerated().map {
            Wedstrijd(id: $0.offset, fase: .poule, a: $0.element.0, b: $0.element.1)
        }
        for fase in Toernooi.knockoutFases(naPoule) {
            lijst.append(Wedstrijd(id: lijst.count, fase: fase))
        }
        wedstrijden = lijst
    }

    static func standaardNaPoule(_ aantal: Int) -> NaPoule {
        aantal >= 5 ? .halveFinales : .finale
    }

    private static func knockoutFases(_ na: NaPoule) -> [Fase] {
        switch na {
        case .niets: return []
        case .finale: return [.finale]
        case .halveFinales: return [.halveFinale, .halveFinale, .finale]
        }
    }

    // MARK: Programma van de poule

    /// Alle paren één keer. Vanaf 4 spelers speelt niemand twee potjes direct achter elkaar.
    static func pouleVolgorde(_ aantal: Int) -> [(Int, Int)] {
        // Eerst streng; met 4 spelers kan dat niet (na een paar moet steeds het
        // overgebleven paar komen), dan mag niemand drie potjes achter elkaar spelen.
        for rust in [1, 2, 0] {
            var zoeker = PouleZoeker(aantal: aantal, rust: aantal < 4 ? 0 : rust)
            if zoeker.zoek() { return zoeker.gekozen }
        }
        return []
    }

    // MARK: Stand

    var aantalDoor: Int {
        switch naPoule {
        case .niets: return 0
        case .finale: return 2
        case .halveFinales: return 4
        }
    }

    private var pouleWedstrijden: [Wedstrijd] { wedstrijden.filter { $0.fase == .poule } }

    private var gespeeldePoule: [Wedstrijd] { pouleWedstrijden.filter(\.gespeeld) }

    var pouleKlaar: Bool { pouleWedstrijden.allSatisfy(\.gespeeld) }

    var stand: [StandRegel] {
        let regels = (0..<spelers.count).map { standRegel($0) }
        let volgorde = Toernooi.rangschik(Array(0..<spelers.count), gespeeldePoule, regels)
        return volgorde.map { regels[$0] }
    }

    private func standRegel(_ speler: Int) -> StandRegel {
        var gespeeld = 0, gewonnen = 0, voor = 0, tegen = 0, punten = 0, pijlen = 0
        for w in gespeeldePoule {
            guard let kant = Toernooi.kant(w, speler), let spel = w.spel else { continue }
            gespeeld += 1
            if w.winnaar == speler { gewonnen += 1 }
            let legs = spel.stand.legsTotaal
            voor += legs[kant]
            tegen += legs[1 - kant]
            let beurten = spel.beurten.filter { $0.speler == kant }
            punten += beurten.reduce(0) { $0 + $1.score }
            pijlen += beurten.reduce(0) { $0 + $1.pijlen }
        }
        let gem = pijlen > 0 ? Double(punten) / Double(pijlen) * 3 : 0
        return StandRegel(speler: speler, gespeeld: gespeeld, gewonnen: gewonnen,
                          legsVoor: voor, legsTegen: tegen, gemiddelde: gem)
    }

    /// 0 als `speler` de `a` van de wedstrijd is, 1 als hij `b` is, anders nil.
    private static func kant(_ w: Wedstrijd, _ speler: Int) -> Int? {
        if w.a == speler { return 0 }
        if w.b == speler { return 1 }
        return nil
    }

    /// Rangschikt een groep spelers die gelijk staat: eerst gewonnen potjes alleen binnen de groep,
    /// splitst dat de groep dan elke deelgroep opnieuw, anders saldo, legs voor, gemiddelde, index.
    private static func rangschik(_ groep: [Int], _ potjes: [Wedstrijd], _ regels: [StandRegel]) -> [Int] {
        guard groep.count > 1 else { return groep }
        let winst = onderlingeWinst(groep, potjes)
        let niveaus = Set(winst.values).sorted(by: >)
        guard niveaus.count > 1 else { return terugval(groep, regels) }
        var uitkomst: [Int] = []
        for niveau in niveaus {
            let deel = groep.filter { winst[$0] == niveau }
            uitkomst += rangschik(deel, potjes, regels)
        }
        return uitkomst
    }

    private static func onderlingeWinst(_ groep: [Int], _ potjes: [Wedstrijd]) -> [Int: Int] {
        var winst = Dictionary(uniqueKeysWithValues: groep.map { ($0, 0) })
        for w in potjes {
            guard let a = w.a, let b = w.b, groep.contains(a), groep.contains(b) else { continue }
            if let wie = w.winnaar { winst[wie, default: 0] += 1 }
        }
        return winst
    }

    private static func terugval(_ groep: [Int], _ regels: [StandRegel]) -> [Int] {
        groep.sorted { x, y in
            let r = regels[x], s = regels[y]
            if r.saldo != s.saldo { return r.saldo > s.saldo }
            if r.legsVoor != s.legsVoor { return r.legsVoor > s.legsVoor }
            if r.gemiddelde != s.gemiddelde { return r.gemiddelde > s.gemiddelde }
            return x < y
        }
    }

    // MARK: Wedstrijden

    var volgende: Wedstrijd? {
        wedstrijden.first { !$0.gespeeld && $0.a != nil && $0.b != nil }
    }

    /// De instellingen voor een potje; `beginner` is de speler-index (a of b) die begint.
    func instellingen(_ id: Int, beginner: Int) -> Instellingen {
        let w = wedstrijden[id]
        precondition(w.a != nil && w.b != nil, "instellingen: spelers van wedstrijd \(id) nog onbekend")
        let a = w.a ?? 0, b = w.b ?? 0
        let bestOf = w.fase == .poule ? pouleBestOf : knockoutBestOf
        return Instellingen(spelers: [spelers[a], spelers[b]],
                            legsPerSet: (bestOf + 1) / 2, sets: 1,
                            beginner: beginner == b ? 1 : 0, startScore: startScore)
    }

    mutating func verwerk(_ id: Int, _ spel: Spel) {
        guard wedstrijden.indices.contains(id), spel.stand.winnaar != nil,
              wedstrijden[id].a != nil, wedstrijden[id].b != nil else { return }
        wedstrijden[id].spel = spel
        vulKnockoutIn()
    }

    func kanAanpassen(_ id: Int) -> Bool {
        guard wedstrijden.indices.contains(id), wedstrijden[id].gespeeld else { return false }
        switch wedstrijden[id].fase {
        case .poule: return !wedstrijden.contains { $0.fase != .poule && $0.gespeeld }
        case .halveFinale: return !wedstrijden.contains { $0.fase == .finale && $0.gespeeld }
        case .finale: return true
        }
    }

    mutating func heropen(_ id: Int) -> Spel? {
        guard kanAanpassen(id) else { return nil }
        let spel = wedstrijden[id].spel
        wedstrijden[id].spel = nil
        switch wedstrijden[id].fase {
        case .poule: wisKnockout { _ in true }
        case .halveFinale: wisKnockout { $0.fase == .finale }
        case .finale: break
        }
        return spel
    }

    private mutating func wisKnockout(_ treft: (Wedstrijd) -> Bool) {
        for i in wedstrijden.indices where wedstrijden[i].fase != .poule && treft(wedstrijden[i]) {
            wedstrijden[i].a = nil
            wedstrijden[i].b = nil
        }
    }

    // MARK: Knock-out

    private mutating func vulKnockoutIn() {
        guard naPoule != .niets, pouleKlaar else { return }
        let top = stand.map(\.speler)
        guard top.count >= aantalDoor else { return }
        let eerste = pouleWedstrijden.count
        if naPoule == .finale {
            zet(eerste, top[0], top[1])
            return
        }
        zet(eerste, top[0], top[3])
        zet(eerste + 1, top[1], top[2])
        let w1 = wedstrijden[eerste].winnaar, w2 = wedstrijden[eerste + 1].winnaar
        if let w1, let w2 { zet(eerste + 2, w1, w2) }
    }

    private mutating func zet(_ id: Int, _ a: Int, _ b: Int) {
        wedstrijden[id].a = a
        wedstrijden[id].b = b
    }

    // MARK: Einde

    private var finale: Wedstrijd? { wedstrijden.last { $0.fase == .finale } }

    var winnaar: Int? {
        if naPoule == .niets { return pouleKlaar ? stand.first?.speler : nil }
        return finale?.winnaar
    }

    var klaar: Bool { winnaar != nil }
}

/// Diepte-eerst zoeken naar een pouleprogramma zonder twee potjes direct achter elkaar.
private struct PouleZoeker {
    let aantal: Int
    /// 1 = niemand direct achter elkaar, 2 = niemand drie keer achter elkaar, 0 = geen regel.
    let rust: Int
    var gekozen: [(Int, Int)] = []
    private var over: [(Int, Int)] = []
    private var laatst: [Int]
    /// Aantal potjes dat elke speler al gespeeld heeft.
    private var gesp: [Int]

    init(aantal: Int, rust: Int) {
        self.aantal = aantal
        self.rust = rust
        laatst = Array(repeating: -1, count: aantal)
        gesp = Array(repeating: 0, count: aantal)
        for a in 0..<aantal { for b in (a + 1)..<aantal { over.append((a, b)) } }
    }

    /// Paren van spelers met de minste potjes eerst, dan wie het langst wacht, dan laagste index.
    private func kandidaten() -> [(Int, Int)] {
        let toegestaan = over.filter { !magNiet($0) }
        return toegestaan.sorted { x, y in
            let kx = sleutel(x), ky = sleutel(y)
            if kx != ky { return kx.lexicographicallyPrecedes(ky) }
            return x.0 != y.0 ? x.0 < y.0 : x.1 < y.1
        }
    }

    private func magNiet(_ paar: (Int, Int)) -> Bool {
        rust > 0 && (reeksLengte(paar.0) >= rust || reeksLengte(paar.1) >= rust)
    }

    /// Hoeveel potjes direct voor dit moment speelde de speler achter elkaar?
    private func reeksLengte(_ speler: Int) -> Int {
        var n = 0
        for paar in gekozen.reversed() {
            guard paar.0 == speler || paar.1 == speler else { break }
            n += 1
        }
        return n
    }

    private func sleutel(_ p: (Int, Int)) -> [Int] {
        [max(gesp[p.0], gesp[p.1]), gesp[p.0] + gesp[p.1],
         min(laatst[p.0], laatst[p.1]), laatst[p.0] + laatst[p.1]]
    }

    mutating func zoek() -> Bool {
        if over.isEmpty { return true }
        for paar in kandidaten() {
            zet(paar)
            if zoek() { return true }
            terugzetten(paar)
        }
        return false
    }

    private mutating func zet(_ paar: (Int, Int)) {
        over.removeAll { $0 == paar }
        laatst[paar.0] = gekozen.count
        laatst[paar.1] = gekozen.count
        gesp[paar.0] += 1
        gesp[paar.1] += 1
        gekozen.append(paar)
    }

    private mutating func terugzetten(_ paar: (Int, Int)) {
        gekozen.removeLast()
        laatst[paar.0] = laatstGespeeld(paar.0)
        laatst[paar.1] = laatstGespeeld(paar.1)
        gesp[paar.0] -= 1
        gesp[paar.1] -= 1
        over.append(paar)
    }

    private func laatstGespeeld(_ speler: Int) -> Int {
        gekozen.lastIndex { $0.0 == speler || $0.1 == speler } ?? -1
    }
}
