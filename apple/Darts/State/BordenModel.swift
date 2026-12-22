import Foundation
import Observation

enum BordRol: String, Equatable {
    case geen, leider, deelnemer
}

/// Toernooi op meerdere borden voor de schermen. De telefoon die het toernooi start is de leider:
/// hij houdt de officiële `BordToestand` bij en beslist over elke wijziging. Andere telefoons zijn
/// deelnemers met een kopie. Het verkeer loopt via de kanalen uit `BordKanaal.swift`.
/// Alles wat veranderd is, wordt eerst bewaard en pas daarna verstuurd, zodat een antwoord dat
/// meteen terugkomt (nep-net bezorgt synchroon) nooit een half bijgewerkte toestand ziet.
@MainActor @Observable
final class BordenModel {
    static let sleutelRol = "darts.borden.rol"
    static let sleutelToestand = "darts.borden.toestand"
    static let sleutelWachtrij = "darts.borden.wachtrij"
    static let sleutelTeStoppen = "darts.borden.teStoppen"
    static let sleutelGevonden = "darts.borden.gevonden"
    static let sleutelTelefoon = "darts.borden.telefoon"

    private(set) var rol: BordRol = .geen
    /// Leider: de officiële toestand. Deelnemer: de laatste kopie.
    private(set) var toestand: BordToestand?
    let telefoon: Telefoon
    private(set) var aantalVerbonden = 0
    private(set) var leiderBereikbaar = false
    /// Deelnemer: er loopt een start- of heropen-verzoek bij de leider.
    private(set) var wachtOpAntwoord = false
    /// Leider of deelnemer: toegang tot het lokale netwerk is geweigerd (het scherm wijst naar Instellingen).
    private(set) var netwerkGeweigerd = false
    var melding: String?
    /// Deelnemer: de laatste stand van een toernooi dat klaar was toen de leider het sloot, om die nog te kunnen zien en delen.
    private(set) var laatsteEindstand: Toernooi?
    private(set) var gevonden: [GevondenToernooi] = []
    /// Deelnemer: afgeronde potjes (wedstrijd → spel) die de leider nog niet bevestigd heeft.
    private(set) var wachtrij: [Int: Spel] = [:]

    var toernooi: Toernooi? { toestand?.toernooi }
    var wachtendeUitslagen: [Int] { wachtrij.keys.sorted() }

    @ObservationIgnored private let opslag: UserDefaults
    @ObservationIgnored private let toernooiModel: ToernooiModel
    @ObservationIgnored private let maakLeider: @MainActor () -> LeiderKanaal
    @ObservationIgnored private let maakDeelnemer: @MainActor () -> DeelnemerKanaal
    @ObservationIgnored private let startWacht: Duration
    @ObservationIgnored private var leiderKanaal: LeiderKanaal?
    @ObservationIgnored private var deelnemerKanaal: DeelnemerKanaal?
    /// Leider: welke telefoon bij welke verbinding hoort.
    @ObservationIgnored private var verbindingen: [UUID: UUID] = [:]
    @ObservationIgnored private var laatsteGevonden: GevondenToernooi?
    @ObservationIgnored private var laatstVerbonden = false
    /// Deelnemer: de wachtrij gaat pas mee als de eerste toestand na het verbinden bij hetzelfde toernooi hoort.
    @ObservationIgnored private var wachtrijVrij = false
    /// Deelnemer: afgebroken potjes die zonder verbinding nog niet bij de leider zijn vrijgegeven.
    @ObservationIgnored private var teStoppen: Set<Int> = []
    @ObservationIgnored private var startWachten: [Int: Wachtend<Bool>] = [:]
    @ObservationIgnored private var heropenWachten: [Int: Wachtend<Spel?>] = [:]

    /// Een vraag aan de leider waar nog geen antwoord op is, met zijn time-out.
    private struct Wachtend<Uitkomst> {
        let klaar: (Uitkomst) -> Void
        let taak: Task<Void, Never>
    }

    /// `startWacht` is hoe lang een deelnemer op het antwoord van de leider wacht (tests korter).
    init(opslag: UserDefaults, toernooi: ToernooiModel,
         maakLeider: @escaping @MainActor () -> LeiderKanaal,
         maakDeelnemer: @escaping @MainActor () -> DeelnemerKanaal,
         startWacht: Duration = .seconds(5)) {
        self.opslag = opslag
        self.toernooiModel = toernooi
        self.maakLeider = maakLeider
        self.maakDeelnemer = maakDeelnemer
        self.startWacht = startWacht
        if let tekst = opslag.string(forKey: BordenModel.sleutelTelefoon), let id = UUID(uuidString: tekst) {
            telefoon = Telefoon(id: id, naam: "Bord")
        } else {
            telefoon = Telefoon(id: UUID(), naam: "Bord")
            opslag.set(telefoon.id.uuidString, forKey: BordenModel.sleutelTelefoon)
        }
        if let tekst = opslag.string(forKey: BordenModel.sleutelRol), let r = BordRol(rawValue: tekst) {
            rol = r
        }
        let decoder = JSONDecoder()
        if let data = opslag.data(forKey: BordenModel.sleutelToestand) {
            toestand = try? decoder.decode(BordToestand.self, from: data)
        }
        if let data = opslag.data(forKey: BordenModel.sleutelWachtrij) {
            wachtrij = (try? decoder.decode([Int: Spel].self, from: data)) ?? [:]
        }
        if let data = opslag.data(forKey: BordenModel.sleutelTeStoppen),
           let lijst = try? decoder.decode([Int].self, from: data) {
            teStoppen = Set(lijst)
        }
        if let data = opslag.data(forKey: BordenModel.sleutelGevonden) {
            laatsteGevonden = try? decoder.decode(GevondenToernooi.self, from: data)
        }
        if toestand == nil && rol != .deelnemer { rol = .geen }
    }

    // MARK: Lezen

    func vrijePotjes() -> [Wedstrijd] {
        guard let t = toestand else { return [] }
        return t.vrijePotjes(borden: max(1, t.telefoons.count))
    }

    func kanStarten(_ wedstrijd: Int) -> Bool {
        toestand?.kanStarten(wedstrijd) ?? false
    }

    var speeltOpDitBord: Bool {
        (toestand?.bezig ?? []).contains { $0.telefoon == telefoon.id }
    }

    func bezig(_ wedstrijd: Int) -> Bezig? {
        toestand?.bezig.first { $0.wedstrijd == wedstrijd }
    }

    func isVanMij(_ wedstrijd: Int) -> Bool {
        bezig(wedstrijd)?.telefoon == telefoon.id
    }

    // MARK: Leider: toernooi beginnen en stoppen

    /// Begint een toernooi op meerdere borden: bewaart het ook in `ToernooiModel` en adverteert.
    func begin(_ t: Toernooi) {
        ruimOp()
        var nieuw = BordToestand(toernooi: t)
        nieuw.meedoen(Telefoon(id: telefoon.id, naam: "Bord 1"))
        rol = .leider
        toestand = nieuw
        wachtrij = [:]
        teStoppen = []
        laatsteGevonden = nil
        laatsteEindstand = nil
        melding = nil
        toernooiModel.begin(t)
        bewaar()
        startLeider()
    }

    /// Stuurt `toernooiGestopt` en stopt het adverteren. Het toernooi zelf blijft in `ToernooiModel`
    /// staan; wat daarmee gebeurt is aan het scherm. De leider moet dit aanroepen zodra zijn toernooi
    /// afloopt of wordt gesloten: anders haalt `hervat()` het bij de volgende start weer terug in
    /// `ToernooiModel`.
    func stopToernooi() {
        guard rol == .leider else { return }
        stuurIedereen(.toernooiGestopt)
        ruimOp()
        rol = .geen
        toestand = nil
        bewaar()
    }

    /// Bij app-start: de leider adverteert weer, de deelnemer verbindt weer met het laatste toernooi.
    func hervat() {
        switch rol {
        case .leider:
            guard leiderKanaal == nil, let t = toestand else { return }
            if toernooiModel.toernooi != t.toernooi { toernooiModel.begin(t.toernooi) }
            startLeider()
        case .deelnemer:
            guard deelnemerKanaal == nil else { return }
            let k = nieuwDeelnemerKanaal()
            k.zoek()
            if let g = laatsteGevonden { k.verbind(g) }
        case .geen:
            break
        }
    }

    private func startLeider() {
        guard let t = toestand else { return }
        let k = maakLeider()
        k.ontvangen = { [weak self] verbinding, data in self?.leiderOntvangen(verbinding, data) }
        k.weg = { [weak self] verbinding in self?.leiderWeg(verbinding) }
        k.veranderd = { [weak self] in self?.netwerkGeweigerd = self?.leiderKanaal?.geweigerd ?? false }
        leiderKanaal = k
        k.start(omschrijving: BordenModel.omschrijving(t.toernooi))
    }

    private static func omschrijving(_ t: Toernooi) -> String {
        t.spelers.joined(separator: ", ") + " · " + String(t.startScore)
    }

    // MARK: Deelnemer: zoeken en meedoen

    func zoek() {
        guard rol != .leider else { return }
        let k = deelnemerKanaal ?? nieuwDeelnemerKanaal()
        k.zoek()
        gevonden = k.gevonden
    }

    func stopZoeken() {
        deelnemerKanaal?.stopZoeken()
        if rol != .deelnemer { deelnemerKanaal = nil; gevonden = [] }
    }

    func meedoen(_ g: GevondenToernooi) {
        guard rol != .leider else { return }
        if laatsteGevonden?.id != g.id {
            toestand = nil
            wachtrij = [:]
            teStoppen = []
        }
        rol = .deelnemer
        laatsteGevonden = g
        laatsteEindstand = nil
        melding = nil
        bewaar()
        let k = deelnemerKanaal ?? nieuwDeelnemerKanaal()
        k.zoek()
        k.verbind(g)
    }

    /// Deelnemer: meldt zich af en maakt alles leeg.
    func verlaat() {
        guard rol == .deelnemer else { return }
        stuur(.verlaat(telefoon.id))
        ruimOp()
        rol = .geen
        toestand = nil
        wachtrij = [:]
        teStoppen = []
        laatsteGevonden = nil
        bewaar()
    }

    private func nieuwDeelnemerKanaal() -> DeelnemerKanaal {
        let k = maakDeelnemer()
        k.veranderd = { [weak self] in self?.deelnemerVeranderd() }
        k.ontvangen = { [weak self] data in self?.deelnemerOntvangen(data) }
        deelnemerKanaal = k
        laatstVerbonden = false
        return k
    }

    private func deelnemerVeranderd() {
        guard let k = deelnemerKanaal else { return }
        gevonden = k.gevonden
        let nu = k.verbonden
        netwerkGeweigerd = k.geweigerd
        if nu && !laatstVerbonden {
            laatstVerbonden = true
            wachtrijVrij = false
            meldAan()
        } else if !nu {
            laatstVerbonden = false
            wachtrijVrij = false
        }
        leiderBereikbaar = nu && wachtrijVrij
    }

    /// Na (her)verbinden: eerst meedoen. De wachtende uitslagen gaan pas na de eerste toestand
    /// (`stuurWachtrij`), zodat ze nooit in een ander toernooi met dezelfde naam terechtkomen.
    private func meldAan() {
        stuur(.meedoen(telefoon))
    }

    private func stuurWachtrij() {
        for wedstrijd in wachtendeUitslagen {
            guard let spel = wachtrij[wedstrijd] else { continue }
            stuur(.uitslag(wedstrijd: wedstrijd, spel: spel, telefoon: telefoon.id))
        }
        for wedstrijd in teStoppen.sorted() {
            stuur(.stopPotje(wedstrijd: wedstrijd, telefoon: telefoon.id))
        }
    }

    private func werkWachtBij() {
        wachtOpAntwoord = !startWachten.isEmpty || !heropenWachten.isEmpty
    }

    // MARK: Acties van de schermen

    func vraagStart(_ wedstrijd: Int, klaar: @escaping (Bool) -> Void) {
        if rol == .leider {
            let (antwoord, veranderd) = leiderStart(wedstrijd, door: telefoon.id)
            meldStart(antwoord)
            if veranderd { stuurToestand() }
            klaar(antwoord == .ok)
            return
        }
        guard rol == .deelnemer, let k = deelnemerKanaal, k.verbonden, wachtrijVrij else {
            melding = "Geen verbinding met het toernooi"
            klaar(false)
            return
        }
        if teStoppen.remove(wedstrijd) != nil { bewaar() }
        if let oud = startWachten.removeValue(forKey: wedstrijd) {
            oud.taak.cancel()
            oud.klaar(false)
        }
        let wacht = startWacht
        let taak = Task { @MainActor [weak self] in
            do { try await Task.sleep(for: wacht) } catch { return }
            self?.startTijdUit(wedstrijd)
        }
        startWachten[wedstrijd] = Wachtend(klaar: klaar, taak: taak)
        werkWachtBij()
        stuur(.start(wedstrijd: wedstrijd, telefoon: telefoon.id))
    }

    private func startTijdUit(_ wedstrijd: Int) {
        guard let w = startWachten.removeValue(forKey: wedstrijd) else { return }
        werkWachtBij()
        melding = "Geen antwoord van het toernooi"
        w.klaar(false)
    }

    private func meldStart(_ antwoord: StartAntwoord) {
        switch antwoord {
        case .ok: break
        case .alBezig: melding = "Dit potje is net op een ander bord begonnen"
        case .nietVrij: melding = "Dit potje is niet meer vrij"
        }
    }

    func tussenstand(_ wedstrijd: Int, _ spel: Spel) {
        let stand = Tussenstand.van(spel)
        if rol == .leider {
            guard var t = toestand else { return }
            t.tussenstand(wedstrijd, stand)
            if neem(t, bewaren: false) { stuurToestand() }
        } else if rol == .deelnemer {
            stuur(.tussenstand(wedstrijd: wedstrijd, stand))
        }
    }

    func potjeKlaar(_ wedstrijd: Int, _ spel: Spel) {
        if rol == .leider {
            guard var t = toestand else { return }
            let antwoord = t.uitslag(wedstrijd, spel: spel, van: telefoon.id)
            let veranderd = neem(t)
            if antwoord == .geweigerd { melding = geweigerdTekst(wedstrijd) }
            if veranderd { stuurToestand() }
        } else if rol == .deelnemer {
            teStoppen.remove(wedstrijd)
            wachtrij[wedstrijd] = spel
            bewaar()
            if deelnemerKanaal?.verbonden == true, wachtrijVrij {
                stuur(.uitslag(wedstrijd: wedstrijd, spel: spel, telefoon: telefoon.id))
            }
        }
    }

    func stopPotje(_ wedstrijd: Int) {
        if rol == .leider {
            guard var t = toestand else { return }
            t.stopPotje(wedstrijd, van: telefoon.id)
            if neem(t) { stuurToestand() }
        } else if rol == .deelnemer {
            teStoppen.insert(wedstrijd)
            bewaar()
            if deelnemerKanaal?.verbonden == true, wachtrijVrij {
                stuur(.stopPotje(wedstrijd: wedstrijd, telefoon: telefoon.id))
            }
        }
    }

    /// Leider: haalt een potje van een ander bord weg (bijvoorbeeld als dat bord weg is).
    func vrijgeven(_ wedstrijd: Int) {
        guard rol == .leider, var t = toestand else { return }
        t.vrijgeven(wedstrijd)
        if neem(t) { stuurToestand() }
    }

    func vraagHeropen(_ wedstrijd: Int, klaar: @escaping (Spel?) -> Void) {
        if rol == .leider {
            let (spel, veranderd) = leiderHeropen(wedstrijd, door: telefoon.id)
            if spel == nil { melding = "Dit potje kan niet meer worden aangepast" }
            if veranderd { stuurToestand() }
            klaar(spel)
            return
        }
        guard rol == .deelnemer, let k = deelnemerKanaal, k.verbonden, wachtrijVrij else {
            melding = "Geen verbinding met het toernooi"
            klaar(nil)
            return
        }
        if let oud = heropenWachten.removeValue(forKey: wedstrijd) {
            oud.taak.cancel()
            oud.klaar(nil)
        }
        let wacht = startWacht
        let taak = Task { @MainActor [weak self] in
            do { try await Task.sleep(for: wacht) } catch { return }
            self?.heropenTijdUit(wedstrijd)
        }
        heropenWachten[wedstrijd] = Wachtend(klaar: klaar, taak: taak)
        werkWachtBij()
        stuur(.heropen(wedstrijd: wedstrijd, telefoon: telefoon.id))
    }

    private func heropenTijdUit(_ wedstrijd: Int) {
        guard let w = heropenWachten.removeValue(forKey: wedstrijd) else { return }
        werkWachtBij()
        melding = "Geen antwoord van het toernooi"
        w.klaar(nil)
    }

    // MARK: Leider: berichten verwerken

    private func leiderOntvangen(_ verbinding: UUID, _ data: Data) {
        guard rol == .leider, let bericht = try? BerichtCodec.decodeer(data) else { return }
        switch bericht {
        case .meedoen(let tel):
            leiderMeedoen(verbinding, tel)
        case .start(let wedstrijd, let id):
            let (antwoord, veranderd) = leiderStart(wedstrijd, door: id)
            stuur(.startAntwoord(wedstrijd: wedstrijd, antwoord: antwoord), naar: verbinding)
            if veranderd { stuurToestand() }
        case .tussenstand(let wedstrijd, let stand):
            guard var t = toestand else { return }
            t.tussenstand(wedstrijd, stand)
            if neem(t, bewaren: false) { stuurToestand() }
        case .uitslag(let wedstrijd, let spel, let id):
            guard var t = toestand else { return }
            let antwoord = t.uitslag(wedstrijd, spel: spel, van: id)
            let veranderd = neem(t)
            stuur(.uitslagAntwoord(wedstrijd: wedstrijd, antwoord: antwoord), naar: verbinding)
            if veranderd { stuurToestand() }
        case .heropen(let wedstrijd, let id):
            let (spel, veranderd) = leiderHeropen(wedstrijd, door: id)
            stuur(.heropenAntwoord(wedstrijd: wedstrijd, spel: spel), naar: verbinding)
            if veranderd { stuurToestand() }
        case .stopPotje(let wedstrijd, let id):
            guard var t = toestand else { return }
            t.stopPotje(wedstrijd, van: id)
            if neem(t) { stuurToestand() }
        case .verlaat(let id):
            guard var t = toestand else { return }
            t.verlaat(id)
            for (v, tel) in verbindingen where tel == id { verbindingen[v] = nil }
            aantalVerbonden = Set(verbindingen.values).count
            if neem(t) { stuurToestand() }
        case .toestand, .startAntwoord, .uitslagAntwoord, .heropenAntwoord, .toernooiGestopt:
            break
        }
    }

    private func leiderWeg(_ verbinding: UUID) {
        verbindingen[verbinding] = nil
        aantalVerbonden = Set(verbindingen.values).count
    }

    private func leiderMeedoen(_ verbinding: UUID, _ tel: Telefoon) {
        guard var t = toestand else { return }
        verbindingen[verbinding] = tel.id
        aantalVerbonden = Set(verbindingen.values).count
        var inschrijving = tel
        if let bestaand = t.telefoons.first(where: { $0.id == tel.id }) {
            inschrijving = bestaand
        } else {
            inschrijving.naam = BordenModel.vrijeNaam(t.telefoons)
        }
        t.meedoen(inschrijving)
        if neem(t) {
            stuurToestand()
        } else {
            stuurToestand(naar: verbinding)
        }
    }

    /// "Bord 2", "Bord 3" in volgorde: de laagste die nog vrij is.
    private static func vrijeNaam(_ telefoons: [Telefoon]) -> String {
        let gebruikt = Set(telefoons.map(\.naam))
        var n = 2
        while gebruikt.contains("Bord \(n)") { n += 1 }
        return "Bord \(n)"
    }

    /// Het antwoord en of de toestand veranderd is; de aanroeper verstuurt eerst het antwoord, dan de toestand.
    private func leiderStart(_ wedstrijd: Int, door id: UUID) -> (StartAntwoord, Bool) {
        guard var t = toestand else { return (.nietVrij, false) }
        let antwoord = t.start(wedstrijd, door: id)
        return (antwoord, neem(t))
    }

    private func leiderHeropen(_ wedstrijd: Int, door id: UUID) -> (Spel?, Bool) {
        guard var t = toestand else { return (nil, false) }
        let spel = t.heropen(wedstrijd, door: id)
        return (spel, neem(t))
    }

    /// Neemt een nieuwe officiële toestand over, bewaart hem en houdt `ToernooiModel` gelijk.
    /// Geeft terug of er iets veranderd is. Verstuurt zelf niets.
    /// Een tussenstand wordt niet bewaard (`bewaren: false`): ze is alleen voor het overzicht.
    private func neem(_ nieuw: BordToestand, bewaren: Bool = true) -> Bool {
        guard nieuw != toestand else { return false }
        toestand = nieuw
        if toernooiModel.toernooi != nieuw.toernooi { toernooiModel.begin(nieuw.toernooi) }
        if bewaren { bewaar() }
        return true
    }

    /// Dezelfde toestand zonder de tussenstanden, om te zien of alleen die veranderd zijn.
    private static func zonderTussenstand(_ t: BordToestand) -> BordToestand {
        var kopie = t
        for i in kopie.bezig.indices { kopie.bezig[i].tussenstand = nil }
        return kopie
    }

    private func geweigerdTekst(_ wedstrijd: Int) -> String {
        var namen = ""
        if let t = toestand?.toernooi, t.wedstrijden.indices.contains(wedstrijd) {
            let w = t.wedstrijden[wedstrijd]
            if let a = w.a, let b = w.b { namen = "\(t.spelers[a]) – \(t.spelers[b])" }
        }
        let wie = namen.isEmpty ? "De uitslag" : "De uitslag van \(namen)"
        return "\(wie) telde niet meer: het potje was al vrijgegeven."
    }

    // MARK: Deelnemer: berichten verwerken

    private func deelnemerOntvangen(_ data: Data) {
        guard rol == .deelnemer, let bericht = try? BerichtCodec.decodeer(data) else { return }
        switch bericht {
        case .toestand(let t):
            if !wachtrijVrij, let oud = toestand, oud.toernooi.id != t.toernooi.id {
                // Een ander toernooi onder dezelfde naam: het oude is gestopt. Meld ons wel af,
                // anders blijft er een bord zonder telefoon in de nieuwe leider staan.
                stuur(.verlaat(telefoon.id))
                gestoptDoorLeider()
                return
            }
            let alleenTussenstand = toestand.map {
                BordenModel.zonderTussenstand($0) == BordenModel.zonderTussenstand(t)
            } ?? false
            toestand = t
            let eigenBezig = Set(t.bezig.filter { $0.telefoon == telefoon.id }.map(\.wedstrijd))
            let voorStop = teStoppen
            teStoppen.formIntersection(eigenBezig)
            if !alleenTussenstand || teStoppen != voorStop { bewaar() }
            if !wachtrijVrij {
                wachtrijVrij = true
                leiderBereikbaar = deelnemerKanaal?.verbonden == true
                stuurWachtrij()
            }
        case .startAntwoord(let wedstrijd, let antwoord):
            guard let w = startWachten.removeValue(forKey: wedstrijd) else {
                // Te laat (time-out al voorbij): geef het potje meteen weer vrij.
                if antwoord == .ok { stuur(.stopPotje(wedstrijd: wedstrijd, telefoon: telefoon.id)) }
                return
            }
            w.taak.cancel()
            werkWachtBij()
            meldStart(antwoord)
            w.klaar(antwoord == .ok)
        case .heropenAntwoord(let wedstrijd, let spel):
            guard let w = heropenWachten.removeValue(forKey: wedstrijd) else {
                // Te laat: stoppen zet de oude uitslag terug.
                if spel != nil { stuur(.stopPotje(wedstrijd: wedstrijd, telefoon: telefoon.id)) }
                return
            }
            w.taak.cancel()
            werkWachtBij()
            if spel == nil { melding = "Dit potje kan niet meer worden aangepast" }
            w.klaar(spel)
        case .uitslagAntwoord(let wedstrijd, let antwoord):
            if antwoord == .geweigerd { melding = geweigerdTekst(wedstrijd) }
            wachtrij[wedstrijd] = nil
            bewaar()
        case .toernooiGestopt:
            gestoptDoorLeider()
        case .meedoen, .start, .tussenstand, .uitslag, .heropen, .stopPotje, .verlaat:
            break
        }
    }

    /// Het scherm is klaar met de eindstand van een afgelopen toernooi.
    func wisEindstand() { laatsteEindstand = nil }

    private func gestoptDoorLeider() {
        let afgelopen = toestand.map { $0.toernooi.klaar && $0.bezig.isEmpty } ?? false
        laatsteEindstand = afgelopen ? toestand?.toernooi : nil
        ruimOp()
        rol = .geen
        toestand = nil
        wachtrij = [:]
        teStoppen = []
        laatsteGevonden = nil
        melding = afgelopen ? "Het toernooi is afgelopen" : "Het toernooi is gestopt"
        bewaar()
    }

    // MARK: Versturen en opslaan

    private func stuur(_ bericht: Bericht) {
        guard let data = try? BerichtCodec.codeer(bericht) else { return }
        deelnemerKanaal?.stuur(data)
    }

    private func stuur(_ bericht: Bericht, naar verbinding: UUID) {
        guard let data = try? BerichtCodec.codeer(bericht) else { return }
        leiderKanaal?.stuur(data, naar: verbinding)
    }

    private func stuurIedereen(_ bericht: Bericht) {
        guard let data = try? BerichtCodec.codeer(bericht) else { return }
        leiderKanaal?.stuurIedereen(data)
    }

    private func stuurToestand() {
        guard let t = toestand else { return }
        stuurIedereen(.toestand(t))
    }

    private func stuurToestand(naar verbinding: UUID) {
        guard let t = toestand else { return }
        stuur(.toestand(t), naar: verbinding)
    }

    /// Sluit kanalen en wachtende vragen; de rol en opgeslagen gegevens blijven aan de aanroeper.
    private func ruimOp() {
        for (_, w) in startWachten { w.taak.cancel() }
        for (_, w) in heropenWachten { w.taak.cancel() }
        startWachten = [:]
        heropenWachten = [:]
        wachtOpAntwoord = false
        if let k = leiderKanaal {
            k.ontvangen = nil
            k.weg = nil
            k.veranderd = nil
            k.stop()
        }
        leiderKanaal = nil
        if let k = deelnemerKanaal {
            k.veranderd = nil
            k.ontvangen = nil
            k.verbreek()
            k.stopZoeken()
        }
        deelnemerKanaal = nil
        verbindingen = [:]
        aantalVerbonden = 0
        leiderBereikbaar = false
        netwerkGeweigerd = false
        laatstVerbonden = false
        wachtrijVrij = false
        gevonden = []
    }

    private func bewaar() {
        opslag.set(rol.rawValue, forKey: BordenModel.sleutelRol)
        let encoder = JSONEncoder()
        zet(toestand.flatMap { try? encoder.encode($0) }, BordenModel.sleutelToestand)
        let rij: Data? = wachtrij.isEmpty ? nil : try? encoder.encode(wachtrij)
        zet(rij, BordenModel.sleutelWachtrij)
        let stoppen: Data? = teStoppen.isEmpty ? nil : try? encoder.encode(teStoppen.sorted())
        zet(stoppen, BordenModel.sleutelTeStoppen)
        zet(laatsteGevonden.flatMap { try? encoder.encode($0) }, BordenModel.sleutelGevonden)
    }

    private func zet(_ data: Data?, _ sleutel: String) {
        if let data {
            opslag.set(data, forKey: sleutel)
        } else {
            opslag.removeObject(forKey: sleutel)
        }
    }
}
