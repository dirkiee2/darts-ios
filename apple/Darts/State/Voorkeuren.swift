import Foundation

enum ScoreInvoer: String, CaseIterable {
    case totaal, finish, perPijl

    var titel: String {
        switch self {
        case .totaal: return "Totaal"
        case .finish: return "Alleen bij finish"
        case .perPijl: return "Elke pijl"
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

    /// Aantal spelers bij Cricket (2 tot 4, standaard 2).
    var cricketSpelers: Int {
        get {
            let w = opslag.integer(forKey: "darts.cricketSpelers")
            return (2...4).contains(w) ? w : 2
        }
        nonmutating set { opslag.set(newValue, forKey: "darts.cricketSpelers") }
    }

    private func geldig(_ w: Int, anders: Int, max: Int = 5) -> Int {
        (1...max).contains(w) ? w : anders
    }
}
