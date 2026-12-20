import Foundation

// Back-upbestand: één formaat voor het bestand in iCloud en voor de handmatige back-up.
// Platte gegevens (geen SwiftData) plus de samenvoegregels; alleen Foundation, dus op Linux te testen.
// Datums staan in het bestand als seconden sinds 1970 (Double): milliseconden komen exact terug.

struct UitslagGegevens: Codable, Equatable, Sendable {
    var datum: Date
    var namen: [String]
    var winnaar: Int
    var sets: [Int]
    var legs: [Int]
    var gemiddeldes: [Double]
    var hoogste: [Int]
    var honderdTachtigs: [Int]
    var hoogsteUitgooi: [Int]
    var setsNodig: Int
    var legsPerSet: Int
    var startScore: Int
    var doubleIn: Bool
    var eersteNegen: [Double]
    var honderdPlus: [Int]
    var honderdVeertigPlus: [Int]
    var besteLeg: [Int]
    var uitgooiKansen: [Int]
    var uitgooiBenut: [Int]
    var toernooiID: UUID?
    var toernooiWedstrijd: Int?
    var soort: String
    var marksPerRonde: [Double]
    var bot: Int?

    /// Toernooipotje: één per wedstrijd (een aangepaste uitslag houdt dezelfde sleutel).
    /// Ander potje: soort, tijdstip in milliseconden en namen.
    var sleutel: String {
        if let id = toernooiID, let wedstrijd = toernooiWedstrijd {
            return "t|\(id.uuidString)|\(wedstrijd)"
        }
        let ms = Int(datum.timeIntervalSince1970 * 1000)
        return "p|\(soort)|\(ms)|\(namen.joined(separator: "\u{1F}"))"
    }
}

struct ToernooiGegevens: Codable, Equatable, Sendable {
    var id: UUID
    var datum: Date
    var namen: [String]
    var volgorde: [Int]
    var startScore: Int
    var pouleBestOf: Int
    var naPoule: String
    var knockoutBestOf: Int
    var aantalWedstrijden: Int

    var sleutel: String { "T|\(id.uuidString)" }
}

struct OefenGegevens: Codable, Equatable, Sendable {
    var datum: Date
    var naam: String
    var soort: String
    var score: Int
    var bereik: String?

    var sleutel: String {
        let ms = Int(datum.timeIntervalSince1970 * 1000)
        return "o|\(soort)|\(ms)|\(naam)|\(bereik ?? "")"
    }
}

/// Dit item is op `datum` verwijderd; de sleutel blijft bewaard zodat andere toestellen het ook weghalen.
struct Verwijdering: Codable, Equatable, Sendable {
    let sleutel: String
    let datum: Date
}

struct Backup: Codable, Equatable, Sendable {
    static let huidigeVersie = 1

    var versie: Int
    var gemaakt: Date
    var toestel: UUID
    var uitslagen: [UitslagGegevens]
    var toernooien: [ToernooiGegevens]
    var oefeningen: [OefenGegevens]
    var verwijderd: [Verwijdering]
}

enum BackupFout: Error, Equatable {
    case onleesbaar
    case andereVersie
}

enum BackupCodec {
    private struct Kop: Decodable { let versie: Int }

    static func codeer(_ b: Backup) throws -> Data {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .secondsSince1970
        encoder.outputFormatting = [.sortedKeys]
        return try encoder.encode(b)
    }

    /// Eerst alleen de versie lezen: JSON van iets anders is "onleesbaar", een nieuwere versie "andereVersie".
    static func decodeer(_ d: Data) throws -> Backup {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .secondsSince1970
        guard let kop = try? decoder.decode(Kop.self, from: d) else { throw BackupFout.onleesbaar }
        guard kop.versie == Backup.huidigeVersie else { throw BackupFout.andereVersie }
        guard let b = try? decoder.decode(Backup.self, from: d) else { throw BackupFout.onleesbaar }
        return b
    }
}

/// Wat er hier moet gebeuren om het andere bestand erbij te nemen.
struct Samenvoeging: Equatable, Sendable {
    var nieuweUitslagen: [UitslagGegevens] = []
    var vervangUitslagen: [UitslagGegevens] = []
    var weg: Set<String> = []
    var nieuweToernooien: [ToernooiGegevens] = []
    var nieuweOefeningen: [OefenGegevens] = []
    var alAanwezig = 0
}

enum Samenvoegen {
    /// Automatisch bijwerken met het bestand van een ander toestel; verwijderingen tellen mee.
    static func sync(hier: Backup, daar: Backup) -> Samenvoeging {
        voeg(hier: hier, daar: daar, metVerwijderingen: true)
    }

    /// Handmatig terugzetten: alles wat hier ontbreekt komt erbij, verwijderingen worden genegeerd.
    static func terugzetten(hier: Backup, bestand: Backup) -> Samenvoeging {
        voeg(hier: hier, daar: bestand, metVerwijderingen: false)
    }

    private static func voeg(hier: Backup, daar: Backup, metVerwijderingen: Bool) -> Samenvoeging {
        var uit = Samenvoeging()
        var weg: [String: Date] = [:]
        if metVerwijderingen {
            for v in hier.verwijderd + daar.verwijderd { weg[v.sleutel] = max(weg[v.sleutel] ?? v.datum, v.datum) }
        }
        func verwijderd(_ sleutel: String, _ datum: Date) -> Bool {
            guard let w = weg[sleutel] else { return false }
            return w >= datum
        }

        var uitslagenHier: [String: Date] = [:]
        for u in hier.uitslagen { uitslagenHier[u.sleutel] = u.datum }
        var gezien = Set<String>()
        for u in daar.uitslagen where gezien.insert(u.sleutel).inserted {
            if let bestaand = uitslagenHier[u.sleutel] {
                let toernooipotje = u.toernooiID != nil && u.toernooiWedstrijd != nil
                if toernooipotje && u.datum > bestaand && !verwijderd(u.sleutel, u.datum) {
                    uit.vervangUitslagen.append(u)
                } else {
                    uit.alAanwezig += 1
                }
            } else if !verwijderd(u.sleutel, u.datum) {
                uit.nieuweUitslagen.append(u)
            }
        }

        let toernooienHier = Set(hier.toernooien.map(\.sleutel))
        for t in daar.toernooien where gezien.insert(t.sleutel).inserted {
            if toernooienHier.contains(t.sleutel) {
                uit.alAanwezig += 1
            } else if !verwijderd(t.sleutel, t.datum) {
                uit.nieuweToernooien.append(t)
            }
        }

        let oefeningenHier = Set(hier.oefeningen.map(\.sleutel))
        for o in daar.oefeningen where gezien.insert(o.sleutel).inserted {
            if oefeningenHier.contains(o.sleutel) {
                uit.alAanwezig += 1
            } else if !verwijderd(o.sleutel, o.datum) {
                uit.nieuweOefeningen.append(o)
            }
        }

        if metVerwijderingen { uit.weg = teVerwijderen(hier: hier, daar: daar) }
        return uit
    }

    /// Items hier die niet nieuwer zijn dan een verwijdering uit het andere bestand.
    private static func teVerwijderen(hier: Backup, daar: Backup) -> Set<String> {
        var laatste: [String: Date] = [:]
        for v in daar.verwijderd { laatste[v.sleutel] = max(laatste[v.sleutel] ?? v.datum, v.datum) }
        var uit = Set<String>()
        func kijk(_ sleutel: String, _ datum: Date) {
            if let w = laatste[sleutel], datum <= w { uit.insert(sleutel) }
        }
        for u in hier.uitslagen { kijk(u.sleutel, u.datum) }
        for t in hier.toernooien { kijk(t.sleutel, t.datum) }
        for o in hier.oefeningen { kijk(o.sleutel, o.datum) }
        return uit
    }
}
