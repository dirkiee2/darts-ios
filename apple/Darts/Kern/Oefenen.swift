import Foundation

enum OefenSoort: String, Codable, CaseIterable, Identifiable, Sendable {
    case bobs27, rondDeKlok, uitgooi, shanghai, halveIt

    var id: String { rawValue }

    var naam: String {
        switch self {
        case .bobs27: return "Bob's 27"
        case .rondDeKlok: return "Rond de klok"
        case .uitgooi: return "Uitgooi-training"
        case .shanghai: return "Shanghai"
        case .halveIt: return "Halve It"
        }
    }

    /// Eén korte zin voor in de lijst; de volledige uitleg staat achter de i-knop.
    var kortUitleg: String {
        switch self {
        case .bobs27: return "Dubbel 1 t/m 20 en bull, start op 27"
        case .rondDeKlok: return "1 t/m 20 en bull, zo min mogelijk pijlen"
        case .uitgooi: return "Tien keer een rest uitgooien met drie pijlen"
        case .shanghai: return "Zeven rondes, drie pijlen op één getal"
        case .halveIt: return "Zeven doelen; mis je er één, dan halveert je score"
        }
    }

    var uitleg: String {
        switch self {
        case .bobs27:
            return "Je begint met 27 punten en gooit op dubbel 1 tot en met 20 en daarna op de bull; elke raak telt erbij. Mis je alle drie, dan gaat die waarde eraf, en bij 0 of lager is het afgelopen."
        case .rondDeKlok:
            return "Gooi op 1 tot en met 20 en daarna op de bull, steeds één getal tegelijk. Je telt het aantal pijlen dat je nodig hebt, dus minder is beter."
        case .uitgooi:
            return "Je krijgt tien keer een rest die je met één beurt van drie pijlen moet uitgooien. Je score is hoe vaak dat lukt."
        case .shanghai:
            return "Zeven rondes lang gooi je drie pijlen op één getal: 1, dan 2, enzovoort. Gooi je in één ronde een enkel, dubbel en treble, dan krijg je 100 punten extra."
        case .halveIt:
            return "Je begint met 40 punten en gooit op zeven doelen na elkaar; wat je op het doel gooit, komt erbij. Raak je het doel niet, dan wordt je score gehalveerd."
        }
    }

    var hogerIsBeter: Bool { self != .rondDeKlok }

    /// Wat "terugdraaien" bij dit spel haalt weg: een pijl, een ronde of een beurt.
    var terugdraaien: String {
        switch self {
        case .rondDeKlok, .shanghai: return "Laatste pijl terugdraaien"
        case .bobs27, .halveIt: return "Laatste ronde terugdraaien"
        case .uitgooi: return "Laatste beurt terugdraaien"
        }
    }
}

protocol Oefening: Codable, Equatable, Sendable {
    var klaar: Bool { get }
    var score: Int { get }
    var doelTekst: String { get }
    var voortgang: String { get }
    mutating func ongedaan()
}

// MARK: - Bob's 27

struct Bobs27: Oefening {
    private(set) var rondes: [Int] = []

    init() {}

    private static func waarde(_ ronde: Int) -> Int { ronde == 21 ? 50 : 2 * ronde }

    var score: Int {
        var s = 27
        for (i, k) in rondes.enumerated() {
            let w = Bobs27.waarde(i + 1)
            s += k == 0 ? -w : k * w
        }
        return s
    }

    var klaar: Bool { rondes.count >= 21 || score <= 0 }

    private var nummer: Int { klaar ? max(rondes.count, 1) : rondes.count + 1 }
    var doelTekst: String { nummer == 21 ? "Bull" : "D\(nummer)" }
    var voortgang: String { "Ronde \(nummer) van 21" }

    mutating func ronde(raak: Int) {
        guard !klaar, (0...3).contains(raak) else { return }
        rondes.append(raak)
    }

    mutating func ongedaan() {
        if !rondes.isEmpty { rondes.removeLast() }
    }
}

// MARK: - Rond de klok

struct RondDeKlok: Oefening {
    private(set) var pijlen: [Bool] = []

    init() {}

    private var raken: Int { pijlen.filter { $0 }.count }
    var klaar: Bool { raken >= 21 }
    var score: Int { pijlen.count }

    private var doel: Int { min(raken + 1, 21) }
    var doelTekst: String { doel == 21 ? "Bull" : String(doel) }
    var voortgang: String { "Doel \(doel) van 21" }

    mutating func pijl(raak: Bool) {
        guard !klaar else { return }
        pijlen.append(raak)
    }

    mutating func ongedaan() {
        if !pijlen.isEmpty { pijlen.removeLast() }
    }
}

// MARK: - Uitgooi-training

enum UitgooiBereik: String, Codable, CaseIterable, Sendable {
    case laag, midden, hoog

    var bereik: ClosedRange<Int> {
        switch self {
        case .laag: return 2...40
        case .midden: return 41...100
        case .hoog: return 101...170
        }
    }
}

struct UitgooiTraining: Oefening {
    let bereik: UitgooiBereik
    let opgaven: [Int]
    private(set) var uitslagen: [Bool] = []

    init(bereik: UitgooiBereik, zaad: UInt64) {
        self.bereik = bereik
        var toeval = VasteToeval(zaad: zaad)
        let kandidaten = bereik.bereik.filter { Uitgooi.kanUitgooien($0) }
        opgaven = Array(kandidaten.shuffled(using: &toeval).prefix(10))
    }

    var klaar: Bool { uitslagen.count >= opgaven.count }
    var score: Int { uitslagen.filter { $0 }.count }

    private var huidig: Int { min(uitslagen.count, opgaven.count - 1) }
    var doelTekst: String { String(opgaven[huidig]) }
    var voortgang: String { "Opgave \(huidig + 1) van \(opgaven.count)" }

    /// Uitgooi-tip voor de huidige opgave, bijvoorbeeld "T20 · T20 · Bull".
    var tip: String? {
        guard !klaar else { return nil }
        return Uitgooi.route(opgaven[huidig])?.joined(separator: " · ")
    }

    mutating func opgave(gelukt: Bool) {
        guard !klaar else { return }
        uitslagen.append(gelukt)
    }

    mutating func ongedaan() {
        if !uitslagen.isEmpty { uitslagen.removeLast() }
    }
}

// MARK: - Shanghai

struct Shanghai: Oefening {
    private(set) var pijlen: [Int] = []

    init() {}

    var klaar: Bool { pijlen.count >= 21 }

    private var rondes: [[Int]] {
        stride(from: 0, to: pijlen.count - pijlen.count % 3, by: 3).map { Array(pijlen[$0..<$0 + 3]) }
    }

    var shanghais: Int { rondes.filter { Set($0) == [1, 2, 3] }.count }

    var score: Int {
        let punten = pijlen.enumerated().reduce(0) { $0 + ($1.offset / 3 + 1) * $1.element }
        return punten + 100 * shanghais
    }

    private var ronde: Int { min(pijlen.count / 3 + 1, 7) }
    var doelTekst: String { String(ronde) }
    var voortgang: String { "Ronde \(ronde) van 7" }

    mutating func pijl(_ keer: Int) {
        guard !klaar, (0...3).contains(keer) else { return }
        pijlen.append(keer)
    }

    mutating func ongedaan() {
        if !pijlen.isEmpty { pijlen.removeLast() }
    }
}

// MARK: - Halve It

struct HalveIt: Oefening {
    static let doelen = ["20", "16", "Een dubbel", "17", "Een treble", "18", "Bull"]

    private(set) var rondes: [Int] = []

    init() {}

    var klaar: Bool { rondes.count >= HalveIt.doelen.count }

    var score: Int {
        rondes.reduce(40) { $1 > 0 ? $0 + $1 : $0 / 2 }
    }

    private var nummer: Int { min(rondes.count, HalveIt.doelen.count - 1) }
    var doelTekst: String { HalveIt.doelen[nummer] }
    var voortgang: String { "Ronde \(nummer + 1) van \(HalveIt.doelen.count)" }

    /// Grootste getal waarvan het aantal punten een veelvoud moet zijn, en het maximum.
    private static func regel(_ doel: String) -> (stap: Int, max: Int) {
        switch doel {
        case "Bull": return (25, 150)
        case "Een dubbel": return (2, 150)
        case "Een treble": return (3, 180)
        default:
            guard let n = Int(doel) else { preconditionFailure("onbekend doel \(doel)") }
            return (n, 9 * n)
        }
    }

    private func geldig(_ punten: Int) -> Bool {
        let r = HalveIt.regel(doelTekst)
        // De bull telt als dubbel (50): met drie pijlen kom je niet op 142 t/m 148.
        if doelTekst == "Een dubbel", punten > 140, punten != 150 { return false }
        return punten >= 0 && punten <= r.max && punten % r.stap == 0
    }

    mutating func ronde(punten: Int) throws {
        guard !klaar else { return }
        guard geldig(punten) else { throw Invoerfout.onmogelijk }
        rondes.append(punten)
    }

    mutating func ongedaan() {
        if !rondes.isEmpty { rondes.removeLast() }
    }
}
