import Foundation

// Back-upbestand: één formaat voor het bestand in iCloud en voor de handmatige back-up.
// Platte gegevens (geen SwiftData) plus de samenvoegregels; alleen Foundation, dus op Linux te testen.
// Datums staan in het bestand als seconden sinds 1970 (Double): milliseconden komen exact terug.

/// Milliseconden sinds 1970 als gewoon getal; kan niet crashen, ook niet bij een rare datum.
func backupMs(_ datum: Date) -> Int {
    let v = (datum.timeIntervalSince1970 * 1000).rounded(.towardZero)
    guard v.isFinite else { return 0 }
    return Int(max(-1e15, min(1e15, v)))
}

// Let op: een nieuw veld in deze structs moet bij het lezen met `decodeIfPresent` en een
// standaardwaarde, zodat oude bestanden leesbaar blijven.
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
        let ms = backupMs(datum)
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
        let ms = backupMs(datum)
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

extension Backup {
    /// Alle datums tussen 2000 en 2200; alles daarbuiten is een kapot of verzonnen bestand.
    var datumsGeldig: Bool {
        let van = 946_684_800.0, tot = 7_258_118_400.0
        var datums = [gemaakt]
        datums += uitslagen.map(\.datum) + toernooien.map(\.datum)
        datums += oefeningen.map(\.datum) + verwijderd.map(\.datum)
        return datums.allSatisfy { $0.timeIntervalSince1970 >= van && $0.timeIntervalSince1970 < tot }
    }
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
        guard b.datumsGeldig else { throw BackupFout.onleesbaar }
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
    /// Verwijderingen van het andere toestel die wij nog niet (of met een oudere datum) hebben; ze reizen door.
    var nieuweVerwijderingen: [Verwijdering] = []
    /// Bij terugzetten: sleutels van alles wat erbij komt of vervangen wordt; de app vergeet daar de eigen verwijderingen van.
    var vergeten: Set<String> = []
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

    /// Per sleutel alleen het item met de laatste datum (milliseconden); volgorde van eerste voorkomen.
    private static func laatste<T>(_ lijst: [T], _ sleutel: (T) -> String, _ datum: (T) -> Date) -> [T] {
        var volgorde: [String] = []
        var beste: [String: T] = [:]
        for x in lijst {
            let k = sleutel(x)
            if let oud = beste[k] {
                if backupMs(datum(x)) > backupMs(datum(oud)) { beste[k] = x }
            } else {
                volgorde.append(k)
                beste[k] = x
            }
        }
        return volgorde.compactMap { beste[$0] }
    }

    private static func verwijderingen(_ lijst: [Verwijdering]) -> [String: Verwijdering] {
        var uit: [String: Verwijdering] = [:]
        for v in lijst {
            if let oud = uit[v.sleutel], backupMs(oud.datum) >= backupMs(v.datum) { continue }
            uit[v.sleutel] = v
        }
        return uit
    }

    /// Laatste verwijdering (ms) die voor deze sleutel geldt; een `T|id` geldt ook voor al zijn `t|id|…`-potjes.
    private static func grens(_ sleutel: String, _ weg: [String: Verwijdering]) -> Int? {
        var m = weg[sleutel].map { backupMs($0.datum) }
        let delen = sleutel.split(separator: "|", omittingEmptySubsequences: false)
        if delen.count == 3, delen[0] == "t", let t = weg["T|" + delen[1]] {
            m = max(m ?? Int.min, backupMs(t.datum))
        }
        return m
    }

    private static func voeg(hier: Backup, daar: Backup, metVerwijderingen: Bool) -> Samenvoeging {
        var uit = Samenvoeging()
        let hierWeg = metVerwijderingen ? verwijderingen(hier.verwijderd) : [:]
        let daarWeg = metVerwijderingen ? verwijderingen(daar.verwijderd) : [:]
        let alleWeg = metVerwijderingen ? verwijderingen(hier.verwijderd + daar.verwijderd) : [:]
        func geblokkeerd(_ sleutel: String, _ datum: Date) -> Bool {
            guard let g = grens(sleutel, alleWeg) else { return false }
            return g >= backupMs(datum)
        }

        let hierU = laatste(hier.uitslagen, { $0.sleutel }, { $0.datum })
        let daarU = laatste(daar.uitslagen, { $0.sleutel }, { $0.datum })
        let hierT = laatste(hier.toernooien, { $0.sleutel }, { $0.datum })
        let daarT = laatste(daar.toernooien, { $0.sleutel }, { $0.datum })
        let hierO = laatste(hier.oefeningen, { $0.sleutel }, { $0.datum })
        let daarO = laatste(daar.oefeningen, { $0.sleutel }, { $0.datum })

        var uitslagenHier: [String: Int] = [:]
        for u in hierU { uitslagenHier[u.sleutel] = backupMs(u.datum) }
        for u in daarU {
            if let bestaand = uitslagenHier[u.sleutel] {
                let toernooipotje = u.toernooiID != nil && u.toernooiWedstrijd != nil
                if toernooipotje && backupMs(u.datum) > bestaand && !geblokkeerd(u.sleutel, u.datum) {
                    uit.vervangUitslagen.append(u)
                } else {
                    uit.alAanwezig += 1
                }
            } else if !geblokkeerd(u.sleutel, u.datum) {
                uit.nieuweUitslagen.append(u)
            }
        }

        let toernooienHier = Set(hierT.map(\.sleutel))
        for t in daarT {
            if toernooienHier.contains(t.sleutel) {
                uit.alAanwezig += 1
            } else if !geblokkeerd(t.sleutel, t.datum) {
                uit.nieuweToernooien.append(t)
            }
        }

        let oefeningenHier = Set(hierO.map(\.sleutel))
        for o in daarO {
            if oefeningenHier.contains(o.sleutel) {
                uit.alAanwezig += 1
            } else if !geblokkeerd(o.sleutel, o.datum) {
                uit.nieuweOefeningen.append(o)
            }
        }

        if metVerwijderingen {
            var weg = Set<String>()
            func kijk(_ sleutel: String, _ datum: Date) {
                if let g = grens(sleutel, daarWeg), backupMs(datum) <= g { weg.insert(sleutel) }
            }
            for u in hierU { kijk(u.sleutel, u.datum) }
            for t in hierT { kijk(t.sleutel, t.datum) }
            for o in hierO { kijk(o.sleutel, o.datum) }
            uit.weg = weg.subtracting(uit.vervangUitslagen.map(\.sleutel))
            uit.nieuweVerwijderingen = daar.verwijderd.isEmpty ? [] : verwijderingen(daar.verwijderd).values
                .filter { v in hierWeg[v.sleutel].map { backupMs($0.datum) < backupMs(v.datum) } ?? true }
                .sorted { $0.sleutel < $1.sleutel }
        } else {
            var k = Set(uit.nieuweUitslagen.map(\.sleutel))
            k.formUnion(uit.vervangUitslagen.map(\.sleutel))
            k.formUnion(uit.nieuweToernooien.map(\.sleutel))
            k.formUnion(uit.nieuweOefeningen.map(\.sleutel))
            uit.vergeten = k
        }
        return uit
    }
}
