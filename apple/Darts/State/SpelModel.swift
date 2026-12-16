import Foundation
import Observation

/// Het lopende potje voor de schermen: invoer op het cijferblok, opslaan op het toestel.
@MainActor @Observable
final class SpelModel {
    static let sleutel = "darts.lopend"
    static let toernooiSleutel = "darts.lopend.toernooiWedstrijd"

    private(set) var spel: Spel?
    /// Nummer van de toernooiwedstrijd die nu open staat; nil = een gewoon potje.
    private(set) var toernooiWedstrijd: Int?
    /// Wat er nu op het cijferblok is ingetikt.
    private(set) var invoer = ""
    private(set) var scoreInvoer: ScoreInvoer = .totaal
    var perPijl: Bool {
        // Maak de beurt altijd af, ook als na een misser geen finish meer mogelijk is.
        if spel?.worpen.isEmpty == false { return true }
        switch scoreInvoer {
        case .totaal: return false
        case .perPijl: return true
        case .finish:
            guard let spel else { return false }
            let stand = spel.stand
            let wie = stand.aanBeurt
            return stand.winnaar == nil && (spel.instellingen.dartbot == nil || wie != 1)
                && stand.isIn[wie] && Uitgooi.kanUitgooien(stand.rest[wie])
        }
    }
    var keer = 1
    /// Wacht op het antwoord "met hoeveel pijlen uitgegooid?" (score en het minste aantal pijlen).
    private(set) var vraagPijlen: (score: Int, minst: Int)?
    /// Telt op bij elke geweigerde invoer (voor de trilling).
    private(set) var fouten = 0
    private(set) var laatsteFout: Invoerfout?
    /// De laatste leg/set die gewonnen is (voor de korte melding).
    private(set) var melding: Gebeurtenis?
    private(set) var meldingen = 0
    /// Of de stem de score omroept (onthouden in de voorkeuren).
    private var eigenStemAan = true
    /// De stem-instelling staat in de gedeelde `Stem`, zodat X01 en Cricket dezelfde waarde zien.
    var stemAan: Bool { stem?.aan ?? eigenStemAan }
    /// Praat de stem nu? (De spraakinvoer luistert dan niet mee.)
    var praat: Bool { stem?.praat ?? false }
    /// De gedeelde stem, zodat de spraakinvoer de audio-sessie met hem kan delen.
    var stemObject: Stem? { stem }

    /// Dartbot is aan de beurt en wacht even voordat hij gooit: de invoer staat dan uit.
    private(set) var botDenkt = false
    /// De pijlen van zijn laatste beurt ("T20", "20", "5"), kort in beeld na zijn worp.
    private(set) var botPijlen: [String]?
    /// Wat die beurt opleverde en of het een bust was (voor "= 85").
    private(set) var botScore = 0
    private(set) var botBust = false
    /// Telt op bij elke leg of set die de mens wint (voor de trilling; de bot trilt nooit).
    private(set) var successen = 0
    /// Hoe lang Dartbot "nadenkt" voordat zijn beurt verschijnt (tests zetten `.zero`).
    var wachtijd: Duration
    /// Hoe lang zijn pijlen in beeld blijven nadat hij gegooid heeft.
    var zichttijd: Duration
    /// Na een spelerwissel telt een tik op OK of een snelknop zo lang niet (een dubbele tik wordt dan geen 0
    /// voor de volgende speler). Tests en proefstanden zetten `.zero`.
    var tikRust: Duration
    /// Na het laatste cijfer wissen, na OK en na ongedaan blijft de wis-toets nog even een (dove) wis-toets, daarna
    /// wordt hij de terug-toets. Zo maakt een extra tik op wis geen beurt ongedaan. Tests en proefstanden zetten `.zero`.
    var wisRust: Duration
    /// De wis-toets is nog in rust: hij doet niets en wordt nog geen terug-toets.
    private(set) var wisBlok = false
    @ObservationIgnored private var wisTaak: Task<Void, Never>?
    @ObservationIgnored private let opslag: UserDefaults
    @ObservationIgnored private let stem: Stem?
    /// De lopende bot-beurt (wachten, dan gooien); `nil` als hij niets te doen heeft.
    @ObservationIgnored private(set) var botTaak: Task<Void, Never>?
    @ObservationIgnored private var zichtTaak: Task<Void, Never>?
    /// Dartbot plant en gooit alleen zolang het spelscherm in beeld is.
    @ObservationIgnored private var zichtbaar = false
    /// Het moment waarop de laatste beurt is afgerond (voor `tikRust`).
    @ObservationIgnored private var laatsteWissel: ContinuousClock.Instant?
    @ObservationIgnored var toeval = VasteToeval(zaad: UInt64.random(in: 0...UInt64.max))

    init(opslag: UserDefaults = .standard, tikRust: Duration = .milliseconds(400), stem: Stem? = nil,
         wachtijd: Duration = .milliseconds(1500), zichttijd: Duration = .seconds(2),
         wisRust: Duration = .seconds(1)) {
        self.opslag = opslag
        self.stem = stem
        self.wachtijd = wachtijd
        self.zichttijd = zichttijd
        self.tikRust = tikRust
        self.wisRust = wisRust
        scoreInvoer = Voorkeuren(opslag: opslag).scoreInvoer
        eigenStemAan = Voorkeuren(opslag: opslag).stem
        stem?.aan = eigenStemAan
        if let data = opslag.data(forKey: SpelModel.sleutel),
           let spel = try? JSONDecoder().decode(Spel.self, from: data) {
            self.spel = spel
            if opslag.object(forKey: SpelModel.toernooiSleutel) != nil {
                toernooiWedstrijd = opslag.integer(forKey: SpelModel.toernooiSleutel)
            }
        }
    }

    var bezig: Bool { spel != nil }

    func start(_ instellingen: Instellingen, toernooiWedstrijd: Int? = nil) {
        zet(Spel(instellingen), toernooiWedstrijd: toernooiWedstrijd)
    }

    /// Zet een nieuw open potje (of wist het met nil). Dit begint steeds een nieuw potje: voor een
    /// toernooipotje, ook als je een wedstrijd heropent, moet `toernooiWedstrijd` opnieuw meegegeven worden.
    func zet(_ nieuw: Spel?, toernooiWedstrijd: Int? = nil) {
        stem?.stil()
        stopBot()
        botPijlen = nil
        laatsteWissel = nil
        beeindigWisRust()
        spel = nieuw
        keer = 1
        scoreInvoer = Voorkeuren(opslag: opslag).scoreInvoer
        self.toernooiWedstrijd = nieuw == nil ? nil : toernooiWedstrijd
        invoer = ""
        vraagPijlen = nil
        melding = nil
        bewaar()
        planBot()
    }

    func zetStem(_ aan: Bool) {
        eigenStemAan = aan
        stem?.aan = aan
        Voorkeuren(opslag: opslag).stem = aan
    }

    /// Laat de stem iets zeggen (alleen als de stem aan staat).
    func zeg(_ tekst: String) {
        guard stemAan else { return }
        stem?.zeg(tekst)
    }

    func stop() { zet(nil) }

    func revanche() {
        guard let spel else { return }
        let nieuw = spel.revanche()
        let gewoon = toernooiWedstrijd == nil
        zet(nieuw)
        // Een gewoon potje: "Nog een keer" op het beginscherm moet de beginner van deze revanche kennen.
        if gewoon {
            Voorkeuren(opslag: opslag).bewaarLaatste(nieuw.instellingen)
        }
    }

    // MARK: Per pijl

    var heeftInvoer: Bool { !invoer.isEmpty || spel?.worpen.isEmpty == false }

    func zetPerPijl(_ aan: Bool, wisInvoer: Bool = false) {
        zetScoreInvoer(aan ? .perPijl : .totaal, wisInvoer: wisInvoer)
    }

    func zetScoreInvoer(_ keuze: ScoreInvoer, wisInvoer: Bool = false) {
        guard keuze != scoreInvoer, vraagPijlen == nil, !heeftInvoer || wisInvoer else { return }
        spel?.wisLopendePijlen()
        invoer = ""
        keer = 1
        scoreInvoer = keuze
        Voorkeuren(opslag: opslag).scoreInvoer = keuze
        bewaar()
    }

    func gooiPijl(_ vak: Int, keer: Int) {
        guard perPijl, var spel, !botDenkt, !botIsAanBeurt, vraagPijlen == nil else { return }
        // De eerste pijl van een nieuwe speler telt pas na de rusttijd (een dubbele tik op de derde pijl).
        if spel.worpen.isEmpty, inRust { return }
        let voor = spel.stand
        do {
            let resultaat = try spel.gooiPijl(vak, keer: keer)
            self.keer = 1
            if let resultaat {
                verwerkBeurt(spel, resultaat, voor: voor)
            } else {
                self.spel = spel
                botPijlen = nil
                bewaar()
            }
        } catch let fout as Invoerfout {
            laatsteFout = fout
            fouten += 1
        } catch {}
    }

    /// Dezelfde opslag, omroep en tegenstander voor een beurt in beide invoerstanden.
    private func verwerkBeurt(_ spel: Spel, _ resultaat: Gebeurtenis, voor: Stand) {
        self.spel = spel
        invoer = ""
        botPijlen = nil
        if voor.aanBeurt != spel.stand.aanBeurt { laatsteWissel = .now }
        startWisRust()
        meld(resultaat)
        omroep(resultaat, score: spel.beurten.last?.score ?? 0, voor: voor)
        bewaar()
        planBot()
    }

    // MARK: Cijferblok

    func tik(_ cijfer: Int) {
        guard !perPijl, invoer.count < 3, !botDenkt else { return }
        if invoer == "0" { invoer = "" }
        invoer += String(cijfer)
    }

    func wis() {
        guard !botDenkt, !invoer.isEmpty else { return }
        invoer.removeLast()
        if invoer.isEmpty { startWisRust() }
    }

    /// Zet de wis-toets een tijdje op slot (zie `wisRust`).
    private func startWisRust() {
        wisTaak?.cancel()
        wisTaak = nil
        guard wisRust > .zero else {
            wisBlok = false
            return
        }
        wisBlok = true
        let rust = wisRust
        wisTaak = Task { @MainActor [weak self] in
            do { try await Task.sleep(for: rust) } catch { return }
            self?.wisBlok = false
            self?.wisTaak = nil
        }
    }

    private func beeindigWisRust() {
        wisTaak?.cancel()
        wisTaak = nil
        wisBlok = false
    }

    /// OK: de ingetikte score (leeg = 0) als beurt.
    func bevestig() {
        gooi(Int(invoer) ?? 0)
    }

    /// Snelknop: meteen deze score.
    func snel(_ score: Int) {
        gooi(score)
    }

    /// Valt een tik binnen de rusttijd na de vorige beurt? Dan telt hij niet.
    private var inRust: Bool {
        guard let laatsteWissel else { return false }
        return ContinuousClock.now < laatsteWissel.advanced(by: tikRust)
    }

    func gooi(_ score: Int) {
        guard !perPijl, var spel, !botDenkt, !botIsAanBeurt, !inRust else { return }
        let stand = spel.stand
        let rest = stand.rest[stand.aanBeurt]
        if score == rest, let minst = Uitgooi.minstePijlen(rest), minst < 3 {
            vraagPijlen = (score, minst)
            return
        }
        do {
            let g = try spel.gooi(score)
            verwerkBeurt(spel, g, voor: stand)
        } catch let fout as Invoerfout {
            laatsteFout = fout
            fouten += 1
        } catch {}
    }

    /// Antwoord op "met hoeveel pijlen uitgegooid?". `nil` = annuleren.
    func uitgegooid(pijlen: Int?) {
        guard let vraag = vraagPijlen, var spel else { return }
        let stand = spel.stand
        vraagPijlen = nil
        guard let pijlen else { return }
        if let g = try? spel.gooi(vraag.score, pijlen: pijlen) {
            verwerkBeurt(spel, g, voor: stand)
        }
    }

    /// Kan er iets ongedaan gemaakt worden? Tegen Dartbot pas als jij zelf gegooid hebt.
    var kanOngedaan: Bool {
        guard let spel else { return false }
        if !spel.worpen.isEmpty { return true }
        if spel.instellingen.dartbot == nil { return !spel.beurten.isEmpty }
        return spel.beurten.contains { $0.speler == 0 }
    }

    var corrigeertPijl: Bool {
        guard let spel, scoreInvoer != .totaal || !spel.worpen.isEmpty else { return false }
        if !spel.worpen.isEmpty { return true }
        let laatste = spel.beurten.last { spel.instellingen.dartbot == nil || $0.speler == 0 }
        return laatste?.worpen != nil
    }

    func ongedaan() {
        guard var spel, kanOngedaan else { return }
        stopBot()
        botPijlen = nil
        stem?.stil()
        keer = 1
        laatsteWissel = nil
        startWisRust()
        // Bij een nieuwe, nog onvoltooide beurt blijft het antwoord van de bot staan.
        if spel.worpen.isEmpty, spel.instellingen.dartbot != nil {
            while spel.beurten.last?.speler == 1 { spel.ongedaan() }
        }
        // De volgende speler kan in totaalstand staan, terwijl de vorige per pijl gooide.
        spel.ongedaan(perPijl: corrigeertPijl)
        self.spel = spel
        invoer = ""
        melding = nil
        bewaar()
        planBot()
    }

    // MARK: Dartbot

    /// Is Dartbot nu aan de beurt in een potje dat nog loopt?
    private var botIsAanBeurt: Bool {
        guard let spel, spel.instellingen.dartbot != nil else { return false }
        let stand = spel.stand
        return stand.winnaar == nil && stand.aanBeurt == 1
    }

    /// Laat Dartbot na `wachtijd` gooien als hij aan de beurt is (en er niet al een beurt loopt).
    private func planBot() {
        guard zichtbaar, botIsAanBeurt, vraagPijlen == nil, botTaak == nil, let spel else { return }
        let aantalBeurten = spel.beurten.count
        let instellingen = spel.instellingen
        botDenkt = true
        botTaak = Task { @MainActor [weak self] in
            guard let wacht = self?.wachtijd else { return }
            do { try await Task.sleep(for: wacht) } catch { return }
            guard !Task.isCancelled, let self else { return }
            // Alleen als het potje nog precies zo staat als toen hij ging nadenken.
            guard let nu = self.spel, nu.beurten.count == aantalBeurten, nu.instellingen == instellingen else {
                // Het potje staat anders dan toen hij ging nadenken: opnieuw beginnen, niet blijven hangen.
                self.botTaak = nil
                self.botDenkt = false
                self.planBot()
                return
            }
            self.speelBot()
        }
    }

    /// Zegt de lopende bot-beurt af (stoppen, ongedaan maken, nieuw potje, scherm weg).
    private func stopBot() {
        botTaak?.cancel()
        botTaak = nil
        zichtTaak?.cancel()
        zichtTaak = nil
        botDenkt = false
    }

    /// Het scherm gaat weg ("Later verder"): Dartbot gooit pas weer als je terugkomt.
    func pauzeBot() {
        zichtbaar = false
        stopBot()
    }

    /// Het scherm komt terug: Dartbot gooit na de volle wachttijd, als hij aan de beurt is.
    func hervatBot() {
        zichtbaar = true
        planBot()
    }

    private func speelBot() {
        botTaak = nil
        botDenkt = false
        guard var spel, botIsAanBeurt, let niveau = spel.instellingen.dartbot else { return }
        let stand = spel.stand
        let beurt = Dartbot(niveau: niveau).beurt(rest: stand.rest[1], rng: &toeval)
        var bust = beurt.bust
        var gooi: Gebeurtenis?
        if !bust { gooi = try? spel.gooi(beurt.score, pijlen: beurt.pijlen.count) }
        if gooi == nil {
            // Zou niet moeten kunnen; liever een bust dan een bot die blijft hangen.
            gooi = try? spel.gooiBust()
            bust = true
        }
        guard let gebeurtenis = gooi else {
            // Zou niet kunnen; de bot blijft aan de beurt maar de invoer weigert (zie `gooi`).
            assertionFailure("Dartbot kan geen beurt zetten")
            return
        }
        self.spel = spel
        botPijlen = beurt.pijlen
        botScore = bust ? 0 : beurt.score
        botBust = bust
        laatsteWissel = .now
        meld(gebeurtenis, bot: true)
        omroep(gebeurtenis, score: beurt.score, voor: stand)
        bewaar()
        houdPijlenInBeeld()
        planBot()
    }

    /// De pijlen van de bot verdwijnen na `zichttijd` weer, tenzij hij dan al weer gegooid heeft.
    private func houdPijlenInBeeld() {
        zichtTaak?.cancel()
        let pijlen = botPijlen
        let wacht = zichttijd
        zichtTaak = Task { @MainActor [weak self] in
            do { try await Task.sleep(for: wacht) } catch { return }
            guard let self, self.botPijlen == pijlen else { return }
            self.botPijlen = nil
        }
    }

    /// Voor proefstanden en schermafbeeldingen: laat de pijlen van een bot-beurt zien.
    func toonBotBeurt(pijlen: [String], score: Int, bust: Bool = false) {
        botPijlen = pijlen
        botScore = score
        botBust = bust
    }

    /// De stem zegt de score van deze beurt en, als het kan, wie er nu op een uitgooibare rest staat.
    private func omroep(_ g: Gebeurtenis, score: Int, voor oud: Stand) {
        guard let stem, stem.aan, let spel else { return }
        let nu = spel.stand
        let namen = spel.instellingen.spelers
        let wie = namen[oud.aanBeurt]
        let volgende = (naam: namen[nu.aanBeurt], rest: nu.rest[nu.aanBeurt])
        let botVolgt = spel.instellingen.dartbot != nil && nu.aanBeurt == 1
        let tekst = Omroep.naBeurt(g, score: score, naam: wie, volgende: volgende,
                                   alleen: namen.count == 1, volgendeIsBot: botVolgt)
        stem.zeg(tekst)
    }

    private func meld(_ g: Gebeurtenis, bot: Bool = false) {
        switch g {
        case .legGewonnen, .setGewonnen, .potjeGewonnen:
            melding = g
            meldingen += 1
            if !bot { successen += 1 }
        case .beurt, .bust:
            break
        }
    }

    private func bewaar() {
        if let spel, let data = try? JSONEncoder().encode(spel) {
            opslag.set(data, forKey: SpelModel.sleutel)
        } else {
            opslag.removeObject(forKey: SpelModel.sleutel)
        }
        if spel != nil, let toernooiWedstrijd {
            opslag.set(toernooiWedstrijd, forKey: SpelModel.toernooiSleutel)
        } else {
            opslag.removeObject(forKey: SpelModel.toernooiSleutel)
        }
    }
}
