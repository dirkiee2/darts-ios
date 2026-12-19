import Foundation

// Toernooi op meerdere borden: de officiële toestand die de leider bijhoudt,
// de berichten tussen telefoons en de verpakking op het net. Alleen Foundation.

struct Telefoon: Codable, Equatable, Sendable {
    let id: UUID
    var naam: String
}

/// Hoe een potje er nu voor staat, voor de overzichtsregel op andere telefoons.
struct Tussenstand: Codable, Equatable, Sendable {
    var legs: [Int]
    var rest: [Int]
    var aanBeurt: Int

    static func van(_ spel: Spel) -> Tussenstand {
        let s = spel.stand
        return Tussenstand(legs: s.legsTotaal, rest: s.rest, aanBeurt: s.aanBeurt)
    }
}

/// Een potje dat nu op een telefoon gespeeld wordt.
struct Bezig: Codable, Equatable, Sendable {
    let wedstrijd: Int
    let telefoon: UUID
    /// Bij een heropend potje: de uitslag die tot de nieuwe binnen is blijft staan.
    var oudSpel: Spel?
    var tussenstand: Tussenstand?
}

enum StartAntwoord: String, Codable, Sendable { case ok, alBezig, nietVrij }

enum UitslagAntwoord: String, Codable, Sendable { case verwerkt, alOntvangen, geweigerd }

struct BordToestand: Codable, Equatable, Sendable {
    var toernooi: Toernooi
    var bezig: [Bezig] = []
    var telefoons: [Telefoon] = []
    /// Gaat omhoog bij elke echte wijziging, zodat een kopie kan zien of ze achterloopt.
    var volgnummer = 0
    /// De spelers (indexen) van het laatst afgeronde potje; die mogen even uitrusten.
    var laatstKlaar: [Int] = []

    init(toernooi: Toernooi) {
        self.toernooi = toernooi
    }

    // MARK: Vrije potjes

    private func bezigIndex(_ wedstrijd: Int) -> Int? {
        bezig.firstIndex { $0.wedstrijd == wedstrijd }
    }

    /// Spelers die nu in een potje zitten.
    private var bezetteSpelers: Set<Int> {
        var set = Set<Int>()
        for b in bezig where toernooi.wedstrijden.indices.contains(b.wedstrijd) {
            let w = toernooi.wedstrijden[b.wedstrijd]
            if let a = w.a { set.insert(a) }
            if let x = w.b { set.insert(x) }
        }
        return set
    }

    private func isVrij(_ w: Wedstrijd, bezet: Set<Int>) -> Bool {
        guard !w.gespeeld, let a = w.a, let b = w.b else { return false }
        if bezigIndex(w.id) != nil { return false }
        return !bezet.contains(a) && !bezet.contains(b)
    }

    /// Kan dit potje nu beginnen (niet gespeeld, spelers bekend, niet bezig en geen speler op een ander bord)?
    func kanStarten(_ wedstrijd: Int) -> Bool {
        guard toernooi.wedstrijden.indices.contains(wedstrijd) else { return false }
        return isVrij(toernooi.wedstrijden[wedstrijd], bezet: bezetteSpelers)
    }

    /// Potjes die nu gestart mogen worden, hooguit `borden` (minstens 1).
    /// Wie net klaar is, komt achter de anderen.
    func vrijePotjes(borden: Int) -> [Wedstrijd] {
        let bezet = bezetteSpelers
        let vrij = toernooi.wedstrijden.filter { isVrij($0, bezet: bezet) }
        let moe = Set(laatstKlaar)
        let fris = vrij.filter { !moe.contains($0.a ?? -1) && !moe.contains($0.b ?? -1) }
        let rest = vrij.filter { w in !fris.contains { $0.id == w.id } }
        return Array((fris + rest).prefix(max(1, borden)))
    }

    // MARK: Starten en stoppen

    mutating func start(_ wedstrijd: Int, door telefoon: UUID) -> StartAntwoord {
        if bezigIndex(wedstrijd) != nil { return .alBezig }
        guard toernooi.wedstrijden.indices.contains(wedstrijd),
              isVrij(toernooi.wedstrijden[wedstrijd], bezet: bezetteSpelers) else { return .nietVrij }
        bezig.append(Bezig(wedstrijd: wedstrijd, telefoon: telefoon))
        volgnummer += 1
        return .ok
    }

    /// Breekt een potje af zonder uitslag; een heropend potje krijgt zijn oude uitslag terug.
    mutating func stopPotje(_ wedstrijd: Int, van telefoon: UUID) {
        guard let i = bezigIndex(wedstrijd), bezig[i].telefoon == telefoon else { return }
        haalWeg(i)
    }

    mutating func vrijgeven(_ wedstrijd: Int) {
        guard let i = bezigIndex(wedstrijd) else { return }
        haalWeg(i)
    }

    private mutating func haalWeg(_ i: Int) {
        let b = bezig.remove(at: i)
        if let oud = b.oudSpel { toernooi.verwerk(b.wedstrijd, oud) }
        volgnummer += 1
    }

    // MARK: Uitslag

    /// Klopt het spel met dit potje: een winnaar, dezelfde spelers en startscore.
    private func geldig(_ spel: Spel, _ w: Wedstrijd) -> Bool {
        guard spel.stand.winnaar != nil, let a = w.a, let b = w.b else { return false }
        let namen = [toernooi.spelers[a], toernooi.spelers[b]]
        return spel.instellingen.spelers == namen
            && spel.instellingen.startScore == toernooi.startScore
    }

    mutating func uitslag(_ wedstrijd: Int, spel: Spel, van telefoon: UUID) -> UitslagAntwoord {
        guard toernooi.wedstrijden.indices.contains(wedstrijd) else { return .geweigerd }
        let w = toernooi.wedstrijden[wedstrijd]
        if w.gespeeld && w.spel == spel { return .alOntvangen }
        guard geldig(spel, w) else { return .geweigerd }
        if let i = bezigIndex(wedstrijd) {
            guard bezig[i].telefoon == telefoon else { return .geweigerd }
            bezig.remove(at: i)
        } else {
            // Geen bezig-regel (leider herstart): alleen als het potje vrij is.
            guard !w.gespeeld, isVrij(w, bezet: bezetteSpelers) else { return .geweigerd }
        }
        toernooi.verwerk(wedstrijd, spel)
        laatstKlaar = [w.a ?? 0, w.b ?? 0]
        volgnummer += 1
        return .verwerkt
    }

    // MARK: Heropenen

    func kanHeropenen(_ wedstrijd: Int) -> Bool {
        guard toernooi.kanAanpassen(wedstrijd), bezigIndex(wedstrijd) == nil else { return false }
        let w = toernooi.wedstrijden[wedstrijd]
        let bezet = bezetteSpelers
        if bezet.contains(w.a ?? -1) || bezet.contains(w.b ?? -1) { return false }
        let fase = toernooi.wedstrijden[wedstrijd].fase
        return !bezig.contains { raaktKnockout($0.wedstrijd, van: fase) }
    }

    /// Wordt dit bezige potje gewist als een potje van `fase` heropend wordt?
    private func raaktKnockout(_ id: Int, van fase: Fase) -> Bool {
        guard toernooi.wedstrijden.indices.contains(id) else { return false }
        let eigen = toernooi.wedstrijden[id].fase
        switch fase {
        case .poule: return eigen != .poule
        case .halveFinale: return eigen == .finale
        case .finale: return false
        }
    }

    mutating func heropen(_ wedstrijd: Int, door telefoon: UUID) -> Spel? {
        guard kanHeropenen(wedstrijd), let oud = toernooi.heropen(wedstrijd) else { return nil }
        bezig.append(Bezig(wedstrijd: wedstrijd, telefoon: telefoon, oudSpel: oud))
        volgnummer += 1
        return oud
    }

    // MARK: Tussenstand en telefoons

    mutating func tussenstand(_ wedstrijd: Int, _ t: Tussenstand) {
        guard let i = bezigIndex(wedstrijd) else { return }
        bezig[i].tussenstand = t
    }

    mutating func meedoen(_ t: Telefoon) {
        if let i = telefoons.firstIndex(where: { $0.id == t.id }) {
            guard telefoons[i] != t else { return }
            telefoons[i] = t
        } else {
            telefoons.append(t)
        }
        volgnummer += 1
    }

    mutating func verlaat(_ telefoon: UUID) {
        let voor = telefoons.count
        telefoons.removeAll { $0.id == telefoon }
        if telefoons.count != voor { volgnummer += 1 }
    }
}

// MARK: Berichten

enum Bericht: Codable, Equatable, Sendable {
    case meedoen(Telefoon)
    case toestand(BordToestand)
    case start(wedstrijd: Int, telefoon: UUID)
    case startAntwoord(wedstrijd: Int, antwoord: StartAntwoord)
    case tussenstand(wedstrijd: Int, Tussenstand)
    case uitslag(wedstrijd: Int, spel: Spel, telefoon: UUID)
    case uitslagAntwoord(wedstrijd: Int, antwoord: UitslagAntwoord)
    case heropen(wedstrijd: Int, telefoon: UUID)
    case heropenAntwoord(wedstrijd: Int, spel: Spel?)
    case stopPotje(wedstrijd: Int, telefoon: UUID)
    case verlaat(UUID)
    case toernooiGestopt
}

enum BerichtFout: Error, Equatable { case teGroot, andereVersie, onleesbaar }

enum BerichtCodec {
    static let versie = 1
    static let maximum = 2_000_000

    private struct Envelop: Codable {
        let versie: Int
        let bericht: Bericht
    }

    private struct Kop: Decodable { let versie: Int }

    static func codeer(_ b: Bericht) throws -> Data {
        let data = try JSONEncoder().encode(Envelop(versie: versie, bericht: b))
        guard data.count <= maximum else { throw BerichtFout.teGroot }
        return data
    }

    static func decodeer(_ d: Data) throws -> Bericht {
        guard d.count <= maximum else { throw BerichtFout.teGroot }
        let decoder = JSONDecoder()
        guard let kop = try? decoder.decode(Kop.self, from: d) else { throw BerichtFout.onleesbaar }
        guard kop.versie == versie else { throw BerichtFout.andereVersie }
        guard let env = try? decoder.decode(Envelop.self, from: d) else { throw BerichtFout.onleesbaar }
        return env.bericht
    }
}

// MARK: Framing

/// Op een stroom: 4 bytes lengte (big-endian), dan de inhoud.
enum Frame {
    static func verpak(_ d: Data) -> Data {
        var lengte = UInt32(d.count).bigEndian
        var uit = withUnsafeBytes(of: &lengte) { Data($0) }
        uit.append(d)
        return uit
    }

    /// Haalt alle complete berichten uit de buffer; een onvolledig stuk blijft staan.
    static func lees(_ buffer: inout Data) throws -> [Data] {
        var uit: [Data] = []
        while buffer.count >= 4 {
            let start = buffer.startIndex
            var lengte = 0
            for i in 0..<4 { lengte = lengte << 8 | Int(buffer[start + i]) }
            guard lengte <= BerichtCodec.maximum else { throw BerichtFout.teGroot }
            guard buffer.count >= 4 + lengte else { break }
            uit.append(Data(buffer[(start + 4)..<(start + 4 + lengte)]))
            buffer = Data(buffer.dropFirst(4 + lengte))
        }
        return uit
    }
}
