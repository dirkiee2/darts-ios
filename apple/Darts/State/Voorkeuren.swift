import Foundation

enum ScoreInvoer: String, CaseIterable {
    case totaal, finish, perPijl

    var titel: String {
        switch self {
        case .totaal: return "Totaal"
        case .finish: return "Alleen bij finish"
        case .perPijl: return "Per pijl"
        }
    }

    /// Korte naam voor de knop in de invoerregel.
    var kort: String { self == .finish ? "Bij finish" : titel }
}

/// Het laatst gestarte gewone potje (geen toernooipotje), voor "Nog een keer".
enum LaatstePotje: Equatable {
    case x01(Instellingen)
    case cricket(CricketInstellingen)

    /// Dezelfde instellingen, maar de beginner schuift een speler op. Bij Dartbot blijft het zoals bewaard.
    var volgende: LaatstePotje {
        switch self {
        case .x01(var i):
            if i.dartbot == nil, i.spelers.count > 1 { i.beginner = (i.beginner + 1) % i.spelers.count }
            return .x01(i)
        case .cricket(var i):
            if i.dartbot == nil, i.spelers.count > 1 { i.beginner = (i.beginner + 1) % i.spelers.count }
            return .cricket(i)
        }
    }

    var spelers: [String] {
        switch self {
        case .x01(let i): return i.spelers
        case .cricket(let i): return i.spelers
        }
    }

    /// Bovenregel van de kaart, bijvoorbeeld "501 double-in · best of 3 legs".
    var spelvorm: String {
        switch self {
        case .x01(let i):
            var tekst = "\(i.startScore)" + (i.doubleIn ? " double-in" : "")
            if i.sets > 1 {
                tekst += " · \(i.sets) sets"
            } else if i.legsPerSet > 1 {
                tekst += " · best of \(2 * i.legsPerSet - 1) legs"
            }
            if let niveau = i.dartbot { tekst += " · Dartbot niveau \(niveau)" }
            return tekst
        case .cricket(let i):
            var tekst = i.legs > 1 ? "Cricket · best of \(2 * i.legs - 1) legs" : "Cricket"
            if let niveau = i.dartbot { tekst += " · Dartbot niveau \(niveau)" }
            return tekst
        }
    }
}

/// Onthoudt namen en de laatste instellingen van een nieuw potje.
struct Voorkeuren {
    let opslag: UserDefaults

    init(opslag: UserDefaults = .standard) { self.opslag = opslag }

    /// De laatst gebruikte namen, nieuwste eerst (hooguit 8).
    var namen: [String] { opslag.stringArray(forKey: "darts.namen") ?? [] }

    func onthoud(_ nieuwe: [String]) {
        var lijst = namen
        for naam in nieuwe.reversed() {
            let n = naam.trimmingCharacters(in: .whitespaces)
            guard !n.isEmpty else { continue }
            lijst.removeAll { $0 == n }
            lijst.insert(n, at: 0)
        }
        opslag.set(Array(lijst.prefix(8)), forKey: "darts.namen")
    }

    /// De naam die bij Oefenen als laatste gekozen is (los van de namen voor Nieuw potje).
    var oefenNaam: String? {
        get { opslag.string(forKey: "darts.oefenNaam") }
        nonmutating set { opslag.set(newValue, forKey: "darts.oefenNaam") }
    }

    /// Voegt een naam achteraan toe zonder de volgorde van de andere te veranderen (alleen als er plek is).
    func voegNaamToe(_ naam: String) {
        let n = naam.trimmingCharacters(in: .whitespaces)
        var lijst = namen
        guard !n.isEmpty, !lijst.contains(n), lijst.count < 8 else { return }
        lijst.append(n)
        opslag.set(lijst, forKey: "darts.namen")
    }

    var legsPerSet: Int {
        get { geldig(opslag.integer(forKey: "darts.legsPerSet"), anders: 3) }
        nonmutating set { opslag.set(newValue, forKey: "darts.legsPerSet") }
    }

    var sets: Int {
        get { geldig(opslag.integer(forKey: "darts.sets"), anders: 1) }
        nonmutating set { opslag.set(newValue, forKey: "darts.sets") }
    }

    var aantalSpelers: Int {
        get { geldig(opslag.integer(forKey: "darts.aantalSpelers"), anders: 2, max: 4) }
        nonmutating set { opslag.set(newValue, forKey: "darts.aantalSpelers") }
    }

    /// 301, 501 of 701.
    var startScore: Int {
        get {
            let w = opslag.integer(forKey: "darts.startScore")
            return [301, 501, 701].contains(w) ? w : 501
        }
        nonmutating set { opslag.set(newValue, forKey: "darts.startScore") }
    }

    var scoreInvoer: ScoreInvoer {
        get {
            if let waarde = opslag.string(forKey: "darts.scoreInvoer"),
               let keuze = ScoreInvoer(rawValue: waarde) { return keuze }
            // De oorspronkelijke schakelaar uit build 5.
            return opslag.bool(forKey: "darts.perPijl") ? .perPijl : .totaal
        }
        nonmutating set { opslag.set(newValue.rawValue, forKey: "darts.scoreInvoer") }
    }

    var doubleIn: Bool {
        get { opslag.bool(forKey: "darts.doubleIn") }
        nonmutating set { opslag.set(newValue, forKey: "darts.doubleIn") }
    }

    /// Speelde je het laatst tegen Dartbot? Dan staat Nieuw potje (bij 1 speler) weer op Dartbot.
    var dartbotAan: Bool {
        get { opslag.bool(forKey: "darts.dartbotAan") }
        nonmutating set { opslag.set(newValue, forKey: "darts.dartbotAan") }
    }

    /// Niveau van Dartbot, 1 tot 10 (standaard 5).
    var dartbotNiveau: Int {
        get {
            let w = opslag.integer(forKey: "darts.dartbotNiveau")
            return (1...10).contains(w) ? w : 5
        }
        nonmutating set { opslag.set(newValue, forKey: "darts.dartbotNiveau") }
    }

    /// De stem die de score omroept (standaard aan).
    var stem: Bool {
        get { opslag.object(forKey: "darts.stem") as? Bool ?? true }
        nonmutating set { opslag.set(newValue, forKey: "darts.stem") }
    }

    /// Luisteren naar je score (spraakinvoer); standaard uit.
    var spraak: Bool {
        get { opslag.bool(forKey: "darts.spraak") }
        nonmutating set { opslag.set(newValue, forKey: "darts.spraak") }
    }

    /// Aantal spelers bij Killer (2 tot 8, standaard 4).
    var killerSpelers: Int {
        get {
            let w = opslag.integer(forKey: "darts.killerSpelers")
            return (2...8).contains(w) ? w : 4
        }
        nonmutating set { opslag.set(min(8, max(2, newValue)), forKey: "darts.killerSpelers") }
    }

    /// Levens bij Killer (1 tot 5, standaard 3).
    var killerLevens: Int {
        get {
            let w = opslag.integer(forKey: "darts.killerLevens")
            return (1...5).contains(w) ? w : 3
        }
        nonmutating set { opslag.set(min(5, max(1, newValue)), forKey: "darts.killerLevens") }
    }

    /// Was het laatste potje dat je startte Cricket? Dan opent Nieuw potje weer op Cricket.
    var laatsteIsCricket: Bool {
        get { opslag.bool(forKey: "darts.laatsteIsCricket") }
        nonmutating set { opslag.set(newValue, forKey: "darts.laatsteIsCricket") }
    }

    /// Legs om te winnen bij Cricket (1 tot 5, standaard 1).
    var cricketLegs: Int {
        get { geldig(opslag.integer(forKey: "darts.cricketLegs"), anders: 1) }
        nonmutating set { opslag.set(newValue, forKey: "darts.cricketLegs") }
    }

    /// Aantal spelers bij Cricket (1 tot 4, standaard 2); bij 1 speler is Dartbot de tegenstander.
    var cricketSpelers: Int {
        get {
            let w = opslag.integer(forKey: "darts.cricketSpelers")
            return (1...4).contains(w) ? w : 2
        }
        nonmutating set { opslag.set(newValue, forKey: "darts.cricketSpelers") }
    }

    /// Instellingen van het laatst gestarte gewone X01-potje (JSON); nil als er niets (geldigs) bewaard is.
    var laatsteX01: Instellingen? {
        get {
            guard let data = opslag.data(forKey: "darts.laatsteX01"),
                  let i = try? JSONDecoder().decode(Instellingen.self, from: data) else { return nil }
            let n = i.spelers.count
            guard (1...4).contains(n), (0..<n).contains(i.beginner) else { return nil }
            guard [301, 501, 701].contains(i.startScore) else { return nil }
            guard (1...5).contains(i.legsPerSet), (1...5).contains(i.sets) else { return nil }
            if let niveau = i.dartbot {
                guard (1...10).contains(niveau), n == 2 else { return nil }
            }
            return i
        }
        nonmutating set {
            let data = newValue.flatMap { try? JSONEncoder().encode($0) }
            opslag.set(data, forKey: "darts.laatsteX01")
        }
    }

    /// Instellingen van het laatst gestarte Cricket-potje (JSON); nil als er niets (geldigs) bewaard is.
    var laatsteCricket: CricketInstellingen? {
        get {
            guard let data = opslag.data(forKey: "darts.laatsteCricket"),
                  let i = try? JSONDecoder().decode(CricketInstellingen.self, from: data) else { return nil }
            let n = i.spelers.count
            guard (2...4).contains(n), (1...5).contains(i.legs), (0..<n).contains(i.beginner) else { return nil }
            if let niveau = i.dartbot {
                guard (1...10).contains(niveau), n == 2 else { return nil }
            }
            return i
        }
        nonmutating set {
            let data = newValue.flatMap { try? JSONEncoder().encode($0) }
            opslag.set(data, forKey: "darts.laatsteCricket")
        }
    }

    /// Het laatste gewone potje: Cricket of X01, zoals `laatsteIsCricket` zegt.
    var laatstePotje: LaatstePotje? {
        if laatsteIsCricket { return laatsteCricket.map { .cricket($0) } }
        return laatsteX01.map { .x01($0) }
    }

    func bewaarLaatste(_ i: Instellingen) {
        laatsteX01 = i
        laatsteIsCricket = false
    }

    func bewaarLaatste(_ i: CricketInstellingen) {
        laatsteCricket = i
        laatsteIsCricket = true
    }

    private func geldig(_ w: Int, anders: Int, max: Int = 5) -> Int {
        (1...max).contains(w) ? w : anders
    }
}
