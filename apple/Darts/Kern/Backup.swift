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
    /// Terugzet-markeringen: een verwijdering telt alleen als ze later is dan de laatste markering van die sleutel.
    var teruggezet: [Verwijdering] = []
}

extension Backup {
    /// Eigen decoder: `teruggezet` ontbreekt in oudere bestanden (decodeIfPresent).
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        versie = try c.decode(Int.self, forKey: .versie)
        gemaakt = try c.decode(Date.self, forKey: .gemaakt)
        toestel = try c.decode(UUID.self, forKey: .toestel)
        uitslagen = try c.decode([UitslagGegevens].self, forKey: .uitslagen)
        toernooien = try c.decode([ToernooiGegevens].self, forKey: .toernooien)
        oefeningen = try c.decode([OefenGegevens].self, forKey: .oefeningen)
        verwijderd = try c.decode([Verwijdering].self, forKey: .verwijderd)
        teruggezet = try c.decodeIfPresent([Verwijdering].self, forKey: .teruggezet) ?? []
    }
}

/// Wat een geldige rij is, op één plek: voor het lezen van een bestand en voor wat er in een back-up komt.
private func datumGeldig(_ d: Date) -> Bool {
    d.timeIntervalSince1970 >= 946_684_800 && d.timeIntervalSince1970 < 7_258_118_400 // 2000 tot 2200
}

// De winnaar en de eindstand van een toernooi wijzen altijd naar een naam in de lijst; onze eigen
// uitslagen halen dat allemaal (ook oude, alleen spelen en Cricket). Zo niet, dan is de rij beschadigd.
extension UitslagGegevens {
    var geldig: Bool { datumGeldig(datum) && namen.indices.contains(winnaar) }
}

extension ToernooiGegevens {
    var geldig: Bool {
        datumGeldig(datum) && !namen.isEmpty && volgorde.allSatisfy { namen.indices.contains($0) }
    }
}

extension OefenGegevens {
    var geldig: Bool { datumGeldig(datum) }
}

extension Verwijdering {
    var geldig: Bool { datumGeldig(datum) }
}

extension Backup {
    /// Alleen de geldige rijen. Een weggelaten rij is geen verwijdering: die staan alleen in `verwijderd`.
    var zonderKapotteRijen: Backup {
        var b = self
        b.uitslagen = uitslagen.filter(\.geldig)
        b.toernooien = toernooien.filter(\.geldig)
        b.oefeningen = oefeningen.filter(\.geldig)
        b.verwijderd = verwijderd.filter(\.geldig)
        b.teruggezet = teruggezet.filter(\.geldig)
        return b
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
    /// `streng` (handmatig terugzetten): één kapotte rij keurt het hele bestand af. Anders (iCloud) vallen
    /// alleen de kapotte rijen weg.
    static func decodeer(_ d: Data, streng: Bool = true) throws -> Backup {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .secondsSince1970
        guard let kop = try? decoder.decode(Kop.self, from: d) else { throw BackupFout.onleesbaar }
        guard kop.versie == Backup.huidigeVersie else { throw BackupFout.andereVersie }
        guard let b = try? decoder.decode(Backup.self, from: d) else { throw BackupFout.onleesbaar }
        guard datumGeldig(b.gemaakt) else { throw BackupFout.onleesbaar }
        let goed = b.zonderKapotteRijen
        guard !streng || goed == b else { throw BackupFout.onleesbaar }
        return goed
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
    /// Terugzet-markeringen van het andere toestel die wij nog niet (of met een oudere datum) hebben; ze reizen door.
    /// Bij terugzetten: de markeringen die de app bij zichzelf moet bewaren.
    var nieuweTeruggezet: [Verwijdering] = []
}

enum Samenvoegen {
    /// Automatisch bijwerken met het bestand van een ander toestel; verwijderingen tellen mee.
    static func sync(hier: Backup, daar: Backup) -> Samenvoeging {
        voeg(hier: hier, daar: daar, metVerwijderingen: true)
    }

    /// Handmatig terugzetten: alles wat hier ontbreekt komt erbij, verwijderingen worden genegeerd.
    static func terugzetten(hier: Backup, bestand: Backup, nu: Date = .now) -> Samenvoeging {
        voeg(hier: hier, daar: bestand, metVerwijderingen: false, nu: nu)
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

    /// Laatste geldige verwijdering (ms) voor deze sleutel; een `T|id` geldt ook voor al zijn `t|id|…`-potjes.
    /// Een verwijdering telt niet als er een latere terugzet-markering is.
    private static func grens(_ sleutel: String, _ weg: [String: Verwijdering], _ terug: [String: Verwijdering]) -> Int? {
        func telt(_ v: Verwijdering, tegen sleutels: [String]) -> Int? {
            let ms = backupMs(v.datum)
            for k in sleutels {
                if let m = terug[k], backupMs(m.datum) >= ms { return nil }
            }
            return ms
        }
        var m = weg[sleutel].flatMap { telt($0, tegen: [sleutel]) }
        let delen = sleutel.split(separator: "|", omittingEmptySubsequences: false)
        if delen.count == 3, delen[0] == "t", let t = weg["T|" + delen[1]],
           let x = telt(t, tegen: [sleutel, "T|" + delen[1]]) {
            m = max(m ?? Int.min, x)
        }
        return m
    }

    private static func voeg(hier: Backup, daar: Backup, metVerwijderingen: Bool,
                              nu: Date = .now) -> Samenvoeging {
        var uit = Samenvoeging()
        let hierWeg = metVerwijderingen ? verwijderingen(hier.verwijderd) : [:]
        let daarWeg = metVerwijderingen ? verwijderingen(daar.verwijderd) : [:]
        let alleWeg = metVerwijderingen ? verwijderingen(hier.verwijderd + daar.verwijderd) : [:]
        let terug = metVerwijderingen ? verwijderingen(hier.teruggezet + daar.teruggezet) : [:]
        func geblokkeerd(_ sleutel: String, _ datum: Date) -> Bool {
            guard let g = grens(sleutel, alleWeg, terug) else { return false }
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
                if let g = grens(sleutel, daarWeg, terug), backupMs(datum) <= g { weg.insert(sleutel) }
            }
            for u in hierU { kijk(u.sleutel, u.datum) }
            for t in hierT { kijk(t.sleutel, t.datum) }
            for o in hierO { kijk(o.sleutel, o.datum) }
            uit.weg = weg.subtracting(uit.vervangUitslagen.map(\.sleutel))
            uit.nieuweVerwijderingen = daar.verwijderd.isEmpty ? [] : verwijderingen(daar.verwijderd).values
                .filter { v in hierWeg[v.sleutel].map { backupMs($0.datum) < backupMs(v.datum) } ?? true }
                .filter { v in terug[v.sleutel].map { backupMs($0.datum) < backupMs(v.datum) } ?? true }
                .sorted { $0.sleutel < $1.sleutel }
            let hierTerug = verwijderingen(hier.teruggezet)
            uit.nieuweTeruggezet = verwijderingen(daar.teruggezet).values
                .filter { m in hierTerug[m.sleutel].map { backupMs($0.datum) < backupMs(m.datum) } ?? true }
                .sorted { $0.sleutel < $1.sleutel }
        } else {
            var k = Set(uit.nieuweUitslagen.map(\.sleutel))
            k.formUnion(uit.vervangUitslagen.map(\.sleutel))
            k.formUnion(uit.nieuweToernooien.map(\.sleutel))
            k.formUnion(uit.nieuweOefeningen.map(\.sleutel))
            uit.vergeten = k
            uit.nieuweTeruggezet = k.sorted().map { Verwijdering(sleutel: $0, datum: nu) }
        }
        return uit
    }
}
