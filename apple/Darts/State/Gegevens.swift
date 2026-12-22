import Foundation
import SwiftData
#if canImport(UIKit)
import UIKit
#endif

// Omzetten tussen de bewaarde modellen en het back-upbestand (Kern/Backup.swift), en het toepassen
// van een samenvoeging op de opslag. Geen scherm hierin: iCloud en het scherm Back-up en iCloud gebruiken het samen.

extension UitslagGegevens {
    init(_ u: Uitslag) {
        self.init(datum: u.datum, namen: u.namen, winnaar: u.winnaar, sets: u.sets, legs: u.legs,
                  gemiddeldes: u.gemiddeldes, hoogste: u.hoogste, honderdTachtigs: u.honderdTachtigs,
                  hoogsteUitgooi: u.hoogsteUitgooi, setsNodig: u.setsNodig, legsPerSet: u.legsPerSet,
                  startScore: u.startScore, doubleIn: u.doubleIn, eersteNegen: u.eersteNegen,
                  honderdPlus: u.honderdPlus, honderdVeertigPlus: u.honderdVeertigPlus,
                  besteLeg: u.besteLeg, uitgooiKansen: u.uitgooiKansen, uitgooiBenut: u.uitgooiBenut,
                  toernooiID: u.toernooiID, toernooiWedstrijd: u.toernooiWedstrijd, soort: u.soort,
                  marksPerRonde: u.marksPerRonde, bot: u.bot)
    }
}

extension Uitslag {
    convenience init(_ g: UitslagGegevens) {
        self.init(datum: g.datum, namen: g.namen, winnaar: g.winnaar, sets: g.sets, legs: g.legs,
                  gemiddeldes: g.gemiddeldes, hoogste: g.hoogste, honderdTachtigs: g.honderdTachtigs,
                  hoogsteUitgooi: g.hoogsteUitgooi, setsNodig: g.setsNodig, legsPerSet: g.legsPerSet,
                  startScore: g.startScore, doubleIn: g.doubleIn)
        eersteNegen = g.eersteNegen
        honderdPlus = g.honderdPlus
        honderdVeertigPlus = g.honderdVeertigPlus
        besteLeg = g.besteLeg
        uitgooiKansen = g.uitgooiKansen
        uitgooiBenut = g.uitgooiBenut
        toernooiID = g.toernooiID
        toernooiWedstrijd = g.toernooiWedstrijd
        soort = g.soort
        marksPerRonde = g.marksPerRonde
        bot = g.bot
    }
}

extension ToernooiGegevens {
    init(_ t: ToernooiUitslag) {
        self.init(id: t.id, datum: t.datum, namen: t.namen, volgorde: t.volgorde, startScore: t.startScore,
                  pouleBestOf: t.pouleBestOf, naPoule: t.naPoule, knockoutBestOf: t.knockoutBestOf,
                  aantalWedstrijden: t.aantalWedstrijden)
    }
}

extension ToernooiUitslag {
    convenience init(_ g: ToernooiGegevens) {
        self.init(id: g.id, datum: g.datum, namen: g.namen, volgorde: g.volgorde, startScore: g.startScore,
                  pouleBestOf: g.pouleBestOf, naPoule: g.naPoule, knockoutBestOf: g.knockoutBestOf,
                  aantalWedstrijden: g.aantalWedstrijden)
    }
}

extension OefenGegevens {
    init(_ o: OefenUitslag) {
        self.init(datum: o.datum, naam: o.naam, soort: o.soort, score: o.score, bereik: o.bereik)
    }
}

extension OefenUitslag {
    convenience init(_ g: OefenGegevens) {
        self.init(datum: g.datum, naam: g.naam, soort: g.soort, score: g.score, bereik: g.bereik)
    }
}

/// De lokale verwijderlijst (`darts.verwijderd`) en terugzet-markeringen (`darts.teruggezet`), als JSON in UserDefaults.
enum Verwijderd {
    static let sleutelVerwijderd = "darts.verwijderd"
    static let sleutelTeruggezet = "darts.teruggezet"

    /// In proefmodus een eigen opslag, zodat echte gegevens nooit geraakt worden.
    static var standaard: UserDefaults {
        Proef.modus == nil ? .standard : UserDefaults(suiteName: "darts.proef.gegevens")!
    }

    private static func lees(_ sleutel: String, _ opslag: UserDefaults) -> [Verwijdering] {
        guard let data = opslag.data(forKey: sleutel) else { return [] }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .secondsSince1970
        return (try? decoder.decode([Verwijdering].self, from: data)) ?? []
    }

    private static func schrijf(_ lijst: [Verwijdering], _ sleutel: String, _ opslag: UserDefaults) {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .secondsSince1970
        if lijst.isEmpty { opslag.removeObject(forKey: sleutel); return }
        if let data = try? encoder.encode(lijst) { opslag.set(data, forKey: sleutel) }
    }

    /// Per sleutel alleen de nieuwste.
    private static func nieuwste(_ lijst: [Verwijdering]) -> [Verwijdering] {
        var uit: [String: Verwijdering] = [:]
        for v in lijst {
            if let oud = uit[v.sleutel], backupMs(oud.datum) >= backupMs(v.datum) { continue }
            uit[v.sleutel] = v
        }
        return uit.values.sorted { $0.sleutel < $1.sleutel }
    }

    static func lijst(_ opslag: UserDefaults) -> [Verwijdering] { lees(sleutelVerwijderd, opslag) }
    static func teruggezet(_ opslag: UserDefaults) -> [Verwijdering] { lees(sleutelTeruggezet, opslag) }

    /// Legt vast dat deze sleutels nu verwijderd zijn.
    static func leg(_ sleutels: [String], in opslag: UserDefaults, nu: Date = .now) {
        guard !sleutels.isEmpty else { return }
        bewaar(sleutels.map { Verwijdering(sleutel: $0, datum: nu) }, in: opslag)
    }

    /// Voegt verwijderingen samen met de bewaarde (nieuwste per sleutel).
    static func bewaar(_ nieuw: [Verwijdering], in opslag: UserDefaults) {
        guard !nieuw.isEmpty else { return }
        schrijf(nieuwste(lijst(opslag) + nieuw), sleutelVerwijderd, opslag)
    }

    /// Voegt terugzet-markeringen samen met de bewaarde (nieuwste per sleutel).
    static func bewaarTeruggezet(_ nieuw: [Verwijdering], in opslag: UserDefaults) {
        guard !nieuw.isEmpty else { return }
        schrijf(nieuwste(teruggezet(opslag) + nieuw), sleutelTeruggezet, opslag)
    }

    /// Haalt de eigen verwijderingen van deze sleutels weg (na terugzetten).
    static func vergeet(_ sleutels: Set<String>, in opslag: UserDefaults) {
        guard !sleutels.isEmpty else { return }
        let rest = lijst(opslag).filter { !sleutels.contains($0.sleutel) }
        schrijf(rest, sleutelVerwijderd, opslag)
    }
}

extension UitslagItem {
    /// Alle sleutels die bij het verwijderen van dit item vastgelegd moeten worden: bij een toernooi
    /// `T|<id>` én die van elk potje dat meegaat (oude toernooipotjes hebben geen wedstrijdnummer, dus een `p|`-sleutel).
    @MainActor
    func verwijderSleutels(in context: ModelContext) throws -> [String] {
        switch self {
        case .potje(let u):
            return [UitslagGegevens(u).sleutel]
        case .toernooi(let t):
            let uitslagen = try context.fetch(FetchDescriptor<Uitslag>())
            let potjes = uitslagen.filter { $0.toernooiID == t.id }.map { UitslagGegevens($0).sleutel }
            return [ToernooiGegevens(t).sleutel] + potjes
        }
    }
}

@MainActor
enum Gegevens {
    /// Het id van dit toestel (willekeurig, per installatie; nooit de toestelnaam).
    static func toestel(_ opslag: UserDefaults, apparaat: String? = huidigApparaat()) -> UUID {
        // Een iPhone-back-up of Quick Start neemt `darts.toestel` mee naar een nieuwe telefoon. Het apparaat-id
        // (alleen lokaal, nooit in het back-upbestand) verraadt dat: dan krijgt de nieuwe telefoon een eigen id.
        var vers = false
        if let apparaat {
            let bewaard = opslag.string(forKey: "darts.toestelApparaat")
            if let bewaard, bewaard != apparaat { vers = true }
            if bewaard != apparaat { opslag.set(apparaat, forKey: "darts.toestelApparaat") }
        }
        if !vers, let tekst = opslag.string(forKey: "darts.toestel"), let id = UUID(uuidString: tekst) { return id }
        let nieuw = UUID()
        opslag.set(nieuw.uuidString, forKey: "darts.toestel")
        return nieuw
    }

    /// Het id van deze telefoon voor de app (op Linux en in tests zonder UIKit: geen).
    static func huidigApparaat() -> String? {
        #if canImport(UIKit)
        return UIDevice.current.identifierForVendor?.uuidString
        #else
        return nil
        #endif
    }

    /// Leest de potjes. Alleen tests zetten hier een mislukkende functie neer.
    static var leesUitslagen: (ModelContext) throws -> [Uitslag] = { try $0.fetch(FetchDescriptor<Uitslag>()) }

    /// Alles wat bewaard is, als back-upbestand, zonder kapotte rijen (anders keurt een ander toestel het af). Lukt het lezen niet, dan een fout: nooit een half bestand.
    static func backup(context: ModelContext, opslag: UserDefaults) throws -> Backup {
        let uitslagen = try leesUitslagen(context)
        let toernooien = try context.fetch(FetchDescriptor<ToernooiUitslag>())
        let oefeningen = try context.fetch(FetchDescriptor<OefenUitslag>())
        return Backup(versie: Backup.huidigeVersie, gemaakt: .now, toestel: toestel(opslag),
                      uitslagen: uitslagen.map { UitslagGegevens($0) }.sorted { $0.sleutel < $1.sleutel },
                      toernooien: toernooien.map { ToernooiGegevens($0) }.sorted { $0.sleutel < $1.sleutel },
                      oefeningen: oefeningen.map { OefenGegevens($0) }.sorted { $0.sleutel < $1.sleutel },
                      verwijderd: Verwijderd.lijst(opslag).sorted { $0.sleutel < $1.sleutel },
                      teruggezet: Verwijderd.teruggezet(opslag).sorted { $0.sleutel < $1.sleutel })
            .zonderKapotteRijen
    }

    /// Past een samenvoeging toe. Eén keer bewaren aan het eind; bij een fout niets veranderd.
    static func pasToe(_ s: Samenvoeging, context: ModelContext, opslag: UserDefaults) throws {
        try Bewaren.draaiTerugBijFout(context) { try wijzig(s, context: context) }
        Verwijderd.bewaar(s.nieuweVerwijderingen, in: opslag)
        Verwijderd.bewaarTeruggezet(s.nieuweTeruggezet, in: opslag)
        Verwijderd.vergeet(s.vergeten, in: opslag)
    }

    private static func wijzig(_ s: Samenvoeging, context: ModelContext) throws {
        // Een kapotte rij hier (niet in de back-up) maakt plaats voor een goede met dezelfde sleutel van elders.
        let vervang = Set(s.vervangUitslagen.map(\.sleutel))
        let nieuw = Set(s.nieuweUitslagen.map(\.sleutel) + s.nieuweToernooien.map(\.sleutel))
        let uitslagen = try context.fetch(FetchDescriptor<Uitslag>())
        for u in uitslagen {
            let g = UitslagGegevens(u)
            if s.weg.contains(g.sleutel) || vervang.contains(g.sleutel) || (!g.geldig && nieuw.contains(g.sleutel)) {
                context.delete(u)
            }
        }
        let toernooien = try context.fetch(FetchDescriptor<ToernooiUitslag>())
        var toernooiWeg = Set<String>()
        for t in toernooien {
            let g = ToernooiGegevens(t)
            if s.weg.contains(g.sleutel) || (!g.geldig && nieuw.contains(g.sleutel)) {
                context.delete(t)
                toernooiWeg.insert(g.sleutel)
            }
        }
        let oefeningen = try context.fetch(FetchDescriptor<OefenUitslag>())
        for o in oefeningen where s.weg.contains(OefenGegevens(o).sleutel) { context.delete(o) }
        // Tweede slot: komt een sleutel al voor (bijvoorbeeld door een samenvoeging die verouderd was), dan niet nog eens.
        var uitslagSleutels = Set<String>()
        for u in uitslagen {
            let k = UitslagGegevens(u).sleutel
            let kapot = !UitslagGegevens(u).geldig && nieuw.contains(k)
            if !s.weg.contains(k) && !vervang.contains(k) && !kapot { uitslagSleutels.insert(k) }
        }
        for g in s.vervangUitslagen { context.insert(Uitslag(g)); uitslagSleutels.insert(g.sleutel) }
        for g in s.nieuweUitslagen where uitslagSleutels.insert(g.sleutel).inserted { context.insert(Uitslag(g)) }
        var toernooiSleutels = Set<String>()
        for t in toernooien where !toernooiWeg.contains(ToernooiGegevens(t).sleutel) {
            toernooiSleutels.insert(ToernooiGegevens(t).sleutel)
        }
        for g in s.nieuweToernooien where toernooiSleutels.insert(g.sleutel).inserted { context.insert(ToernooiUitslag(g)) }
        var oefenSleutels = Set<String>()
        for o in oefeningen where !s.weg.contains(OefenGegevens(o).sleutel) { oefenSleutels.insert(OefenGegevens(o).sleutel) }
        for g in s.nieuweOefeningen where oefenSleutels.insert(g.sleutel).inserted { context.insert(OefenUitslag(g)) }
    }

    /// Resultaat van een import: de tekst voor het scherm en of het gelukt is.
    struct ImportUitkomst: Equatable {
        let tekst: String
        let gelukt: Bool
    }

    static func importeerUitkomst(_ data: Data, context: ModelContext, opslag: UserDefaults) -> ImportUitkomst {
        let bestand: Backup
        do {
            bestand = try BackupCodec.decodeer(data)
        } catch BackupFout.andereVersie {
            return ImportUitkomst(tekst: "Deze back-up komt uit een nieuwere versie van Darts.", gelukt: false)
        } catch {
            return ImportUitkomst(tekst: "Dit bestand is geen back-up van Darts.", gelukt: false)
        }
        return importeerUitkomst(bestand, context: context, opslag: opslag)
    }

    /// Zelfde, voor een bestand dat al gelezen is (het scherm leest en decodeert buiten de hoofdlijn).
    static func importeerUitkomst(_ bestand: Backup, context: ModelContext, opslag: UserDefaults) -> ImportUitkomst {
        if bestand.uitslagen.isEmpty && bestand.toernooien.isEmpty && bestand.oefeningen.isEmpty {
            return ImportUitkomst(tekst: "Dit back-upbestand is leeg.", gelukt: false)
        }
        let s: Samenvoeging
        do {
            let hier = try backup(context: context, opslag: opslag)
            s = Samenvoegen.terugzetten(hier: hier, bestand: bestand, nu: .now)
            try pasToe(s, context: context, opslag: opslag)
        } catch {
            return ImportUitkomst(tekst: "Terugzetten is niet gelukt. Er is niets veranderd.", gelukt: false)
        }
        return ImportUitkomst(tekst: melding(s), gelukt: true)
    }

    /// Voor wie alleen de tekst wil.
    static func importeer(_ data: Data, context: ModelContext, opslag: UserDefaults) -> String {
        importeerUitkomst(data, context: context, opslag: opslag).tekst
    }

    static func melding(_ s: Samenvoeging) -> String {
        let potjes = s.nieuweUitslagen.count + s.vervangUitslagen.count
        var delen: [String] = []
        if potjes > 0 { delen.append("\(potjes) " + (potjes == 1 ? "potje" : "potjes")) }
        let t = s.nieuweToernooien.count
        if t > 0 { delen.append("\(t) " + (t == 1 ? "toernooi" : "toernooien")) }
        let o = s.nieuweOefeningen.count
        if o > 0 { delen.append("\(o) " + (o == 1 ? "oefening" : "oefeningen")) }
        guard !delen.isEmpty else { return "Alles uit dit bestand stond er al." }
        var tekst = delen.count > 1
            ? delen.dropLast().joined(separator: ", ") + " en " + delen[delen.count - 1]
            : delen[0]
        tekst += " toegevoegd"
        if s.alAanwezig > 0 {
            tekst += "; \(s.alAanwezig) " + (s.alAanwezig == 1 ? "stond er al." : "stonden er al.")
        } else {
            tekst += "."
        }
        return tekst
    }
}
