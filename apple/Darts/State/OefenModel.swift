import Foundation
import Observation
import SwiftData

/// Eén lopende oefening, welk van de vijf spellen het ook is.
enum OefenSpel: Equatable, Sendable {
    case bobs27(Bobs27)
    case rondDeKlok(RondDeKlok)
    case uitgooi(UitgooiTraining)
    case shanghai(Shanghai)
    case halveIt(HalveIt)

    static func nieuw(_ soort: OefenSoort, bereik: UitgooiBereik, zaad: UInt64) -> OefenSpel {
        switch soort {
        case .bobs27: return .bobs27(Bobs27())
        case .rondDeKlok: return .rondDeKlok(RondDeKlok())
        case .uitgooi: return .uitgooi(UitgooiTraining(bereik: bereik, zaad: zaad))
        case .shanghai: return .shanghai(Shanghai())
        case .halveIt: return .halveIt(HalveIt())
        }
    }

    private var oefening: any Oefening {
        switch self {
        case .bobs27(let s): return s
        case .rondDeKlok(let s): return s
        case .uitgooi(let s): return s
        case .shanghai(let s): return s
        case .halveIt(let s): return s
        }
    }

    var klaar: Bool { oefening.klaar }
    var score: Int { oefening.score }
    var doelTekst: String { oefening.doelTekst }
    var voortgang: String { oefening.voortgang }

    /// Hoeveel invoeren er al zijn (voor "Ongedaan maken").
    var aantalInvoeren: Int {
        switch self {
        case .bobs27(let s): return s.rondes.count
        case .rondDeKlok(let s): return s.pijlen.count
        case .uitgooi(let s): return s.uitslagen.count
        case .shanghai(let s): return s.pijlen.count
        case .halveIt(let s): return s.rondes.count
        }
    }

    mutating func ongedaan() {
        switch self {
        case .bobs27(var s): s.ongedaan(); self = .bobs27(s)
        case .rondDeKlok(var s): s.ongedaan(); self = .rondDeKlok(s)
        case .uitgooi(var s): s.ongedaan(); self = .uitgooi(s)
        case .shanghai(var s): s.ongedaan(); self = .shanghai(s)
        case .halveIt(var s): s.ongedaan(); self = .halveIt(s)
        }
    }
}

/// Wat het resultaatvenster toont: een momentopname, zodat het niet meeverandert met een nieuw spel.
struct OefenEinde: Identifiable {
    let id = UUID()
    let soort: OefenSoort
    let bereik: UitgooiBereik
    let score: Int
    let eerder: Int?
    let isRecord: Bool
}

/// De lopende oefening voor het scherm: invoer, foutmeldingen en het eenmalig bewaren van de score.
@MainActor @Observable
final class OefenModel {
    let soort: OefenSoort
    let naam: String
    let bereik: UitgooiBereik
    /// Je beste score van vóór deze oefening; `nil` bij je eerste keer.
    let eerder: Int?
    private(set) var spel: OefenSpel
    /// Halve It: wat er op het cijferblok is ingetikt.
    private(set) var invoer = ""
    /// Telt op bij elke geweigerde invoer (voor de trilling).
    private(set) var fouten = 0
    private(set) var opgeslagen = false
    private var gevierdScore: Int?

    init(soort: OefenSoort, naam: String, bereik: UitgooiBereik, eerder: Int?, spel: OefenSpel? = nil,
         zaad: UInt64 = UInt64.random(in: .min ... .max)) {
        self.soort = soort
        self.naam = naam
        self.bereik = bereik
        self.eerder = eerder
        self.spel = spel ?? OefenSpel.nieuw(soort, bereik: bereik, zaad: zaad)
    }

    var klaar: Bool { spel.klaar }
    var score: Int { spel.score }
    var isRecord: Bool { klaar && OefenUitslag.verbetert(soort, score: score, beste: eerder) }

    var einde: OefenEinde {
        OefenEinde(soort: soort, bereik: bereik, score: score, eerder: eerder, isRecord: isRecord)
    }

    /// Eén keer per behaalde score: feest bij een record (niet opnieuw na ongedaan maken en weer afmaken met dezelfde score).
    func moetFeesten() -> Bool {
        guard isRecord, gevierdScore != score else { return false }
        gevierdScore = score
        return true
    }

    /// Voortgang; bij Shanghai ook welke pijl van de ronde.
    var voortgangTekst: String {
        if case .shanghai(let s) = spel, !s.klaar { return "\(spel.voortgang) · pijl \(s.pijlen.count % 3 + 1) van 3" }
        return spel.voortgang
    }

    /// Aantal keer Shanghai (alleen bij dat spel).
    var shanghais: Int {
        if case .shanghai(let s) = spel { return s.shanghais }
        return 0
    }

    /// De tip bij de huidige opgave (alleen Uitgooi-training).
    var tip: String? {
        if case .uitgooi(let s) = spel { return s.tip }
        return nil
    }

    // MARK: Invoer

    func bobs27(_ raak: Int) {
        guard case .bobs27(var s) = spel else { return }
        s.ronde(raak: raak)
        spel = .bobs27(s)
    }

    func rondDeKlok(raak: Bool) {
        guard case .rondDeKlok(var s) = spel else { return }
        s.pijl(raak: raak)
        spel = .rondDeKlok(s)
    }

    func uitgooi(gelukt: Bool) {
        guard case .uitgooi(var s) = spel else { return }
        s.opgave(gelukt: gelukt)
        spel = .uitgooi(s)
    }

    func shanghai(_ keer: Int) {
        guard case .shanghai(var s) = spel else { return }
        s.pijl(keer)
        spel = .shanghai(s)
    }

    func tik(_ cijfer: Int) {
        guard case .halveIt = spel, !klaar, invoer.count < 3 else { return }
        invoer = invoer == "0" ? String(cijfer) : invoer + String(cijfer)
    }

    func wis() { invoer = String(invoer.dropLast()) }

    /// OK op het cijferblok; leeg telt als 0. Een onmogelijk totaal geeft een fout en blijft staan.
    func bevestig() {
        guard case .halveIt(var s) = spel, !s.klaar else { return }
        do {
            try s.ronde(punten: Int(invoer) ?? 0)
            spel = .halveIt(s)
            invoer = ""
        } catch {
            fouten += 1
        }
    }

    func ongedaan() {
        spel.ongedaan()
        invoer = ""
    }

    // MARK: Bewaren

    /// Bewaart de score van een afgemaakte oefening, precies één keer. Geeft `true` als hij nu is bewaard.
    /// Lukt het niet, dan blijft `opgeslagen` uit en kan het nog eens.
    func bewaar(in context: ModelContext) -> Bool {
        guard klaar, !opgeslagen else { return false }
        let uitslag = OefenUitslag(naam: naam, soort: soort.rawValue, score: score,
                                   bereik: soort == .uitgooi ? bereik.rawValue : nil)
        opgeslagen = Bewaren.voer(context, bijFout: .terugdraaien) { context.insert(uitslag) }
        return opgeslagen
    }

    /// Een nieuwe oefening van hetzelfde spel en dezelfde naam (Uitgooi-training met nieuwe opgaven).
    func opnieuw() -> OefenModel {
        var beste = eerder
        if klaar {
            let nieuwBeste = beste.map { soort.hogerIsBeter ? max($0, score) : min($0, score) }
            beste = nieuwBeste ?? score
        }
        return OefenModel(soort: soort, naam: naam, bereik: bereik, eerder: beste)
    }
}
