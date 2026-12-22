import Foundation
import Observation

/// Het lopende Cricket-potje voor de schermen: pijl voor pijl invoeren en bewaren op het toestel.
/// Staat los van het X01-potje (`SpelModel`): er is hooguit één potje tegelijk open, maar elk heeft zijn eigen sleutel.
@MainActor @Observable
final class CricketModel {
    static let sleutel = "darts.cricket"

    private(set) var spel: CricketSpel?
    /// Wat de volgende pijl telt: 1 enkel, 2 dubbel, 3 treble. Na elke pijl weer 1.
    var keer = 1
    /// Telt op bij elke geweigerde pijl (voor de trilling).
    private(set) var fouten = 0
    /// De laatst gewonnen leg of het potje (voor de korte melding).
    private(set) var melding: Gebeurtenis?
    private(set) var meldingen = 0
    /// Of de stem de winnaar van een leg of potje omroept (onthouden in de voorkeuren).
    private var eigenStemAan = true
    /// De stem-instelling staat in de gedeelde `Stem`, zodat X01 en Cricket dezelfde waarde zien.
    var stemAan: Bool { stem?.aan ?? eigenStemAan }

    /// Dartbot is aan de beurt en gooit zijn pijlen: de invoer staat dan uit.
    private(set) var botDenkt = false
    /// De pijlen van zijn laatste beurt, kort in beeld na zijn worp ("T20 · 19 · mis").
    private(set) var botBeurt: [CricketPijl]?
    /// Telt op bij elke leg of het potje dat de mens wint (voor de trilling; de bot trilt nooit).
    private(set) var successen = 0
    /// Telt jouw eigen pijlen (voor de tik; de pijlen van Dartbot tikken niet).
    private(set) var eigenPijlen = 0
    /// Hoe lang zijn pijlen in beeld blijven nadat hij gegooid heeft.
    var zichttijd: Duration
    /// Hoe lang Dartbot "nadenkt" voordat hij zijn eerste pijl gooit (tests zetten `.zero`).
    var wachtijd: Duration
    /// De tijd tussen twee pijlen van Dartbot, zodat je de marks één voor één ziet verschijnen.
    var pijlWacht: Duration

    @ObservationIgnored private let opslag: UserDefaults
    @ObservationIgnored private let stem: Stem?
    @ObservationIgnored private var zichtTaak: Task<Void, Never>?
    /// De lopende bot-beurt (wachten, dan drie pijlen gooien); `nil` als hij niets te doen heeft.
    @ObservationIgnored private(set) var botTaak: Task<Void, Never>?
    /// Dartbot plant en gooit alleen zolang het spelscherm in beeld is.
    @ObservationIgnored private var zichtbaar = false
    /// Zoveel pijlen had het potje toen Dartbot ging gooien; wijkt het af, dan is er iets veranderd.
    @ObservationIgnored private var botVerwacht = 0
    @ObservationIgnored var toeval = VasteToeval(zaad: UInt64.random(in: 0...UInt64.max))

    init(opslag: UserDefaults = .standard, stem: Stem? = nil,
         wachtijd: Duration = .milliseconds(1500), pijlWacht: Duration = .milliseconds(700),
         zichttijd: Duration = .seconds(2)) {
        self.opslag = opslag
        self.stem = stem
        self.wachtijd = wachtijd
        self.pijlWacht = pijlWacht
        self.zichttijd = zichttijd
        eigenStemAan = Voorkeuren(opslag: opslag).stem
        stem?.aan = eigenStemAan
        if let data = opslag.data(forKey: CricketModel.sleutel) {
            if let spel = try? JSONDecoder().decode(CricketSpel.self, from: data) {
                self.spel = spel
            } else {
                // Kapotte gegevens: liever een leeg beginscherm dan een potje dat niet te openen is.
                opslag.removeObject(forKey: CricketModel.sleutel)
            }
        }
    }

    var bezig: Bool { spel != nil }

    func start(_ instellingen: CricketInstellingen) {
        zet(CricketSpel(instellingen))
    }

    /// Zet een nieuw open potje (of wist het met nil).
    func zet(_ nieuw: CricketSpel?) {
        stem?.stil()
        stopBot()
        botBeurt = nil
        spel = nieuw
        keer = 1
        melding = nil
        bewaar()
        planBot()
    }

    func stop() { zet(nil) }

    /// Hetzelfde potje opnieuw, de ander begint.
    func revanche() {
        guard let spel else { return }
        var i = spel.instellingen
        i.beginner = (i.beginner + 1) % i.spelers.count
        zet(CricketSpel(i))
        Voorkeuren(opslag: opslag).bewaarLaatste(i)
    }

    func zetStem(_ aan: Bool) {
        eigenStemAan = aan
        stem?.aan = aan
        Voorkeuren(opslag: opslag).stem = aan
    }

    // MARK: Invoer

    /// Eén pijl voor wie aan de beurt is: op `doel` (15 tot 20, of 25 voor de bull) met de gekozen `keer`; nil is mis.
    func gooi(_ doel: Int?) {
        guard var spel, !botDenkt, !botIsAanBeurt else { return }
        do {
            let g = try spel.gooi(doel: doel, keer: keer)
            self.spel = spel
            botBeurt = nil
            eigenPijlen += 1
            keer = 1
            meld(g)
            omroep(g)
            bewaar()
            planBot()
        } catch {
            fouten += 1
        }
    }

    /// Kan er iets ongedaan gemaakt worden? Tegen Dartbot pas als jij zelf gegooid hebt.
    var kanOngedaan: Bool {
        guard let spel else { return false }
        if spel.instellingen.dartbot == nil { return !spel.pijlen.isEmpty }
        return spel.pijlen.contains { $0.speler == 0 }
    }

    /// Haalt de laatste pijl weg; wat de stem nog zegt wordt meteen afgebroken.
    /// Tegen Dartbot gaan ook zijn pijlen na jouw laatste pijl weg, en daarna jouw laatste pijl.
    func ongedaan() {
        guard var spel, kanOngedaan else { return }
        stopBot()
        botBeurt = nil
        stem?.stil()
        if spel.instellingen.dartbot != nil {
            while spel.pijlen.last?.speler == 1 { spel.ongedaan() }
        }
        spel.ongedaan()
        self.spel = spel
        keer = 1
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

    /// Laat Dartbot na `wachtijd` zijn eerste pijl gooien als hij aan de beurt is (en er niet al een beurt loopt).
    private func planBot() {
        guard zichtbaar, botIsAanBeurt, botTaak == nil, let spel else { return }
        botVerwacht = spel.pijlen.count
        botDenkt = true
        botTaak = Task { @MainActor [weak self] in
            var wacht = self?.wachtijd
            while let tijd = wacht {
                do { try await Task.sleep(for: tijd) } catch { return }
                guard !Task.isCancelled, let self else { return }
                wacht = self.speelBotPijl()
            }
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
        botBeurt = nil
    }

    /// Het scherm komt terug: Dartbot gooit na de volle wachttijd, als hij aan de beurt is.
    func hervatBot() {
        zichtbaar = true
        planBot()
    }

    /// Eén pijl van Dartbot. Geeft de wachttijd tot zijn volgende pijl, of `nil` als zijn beurt voorbij is.
    private func speelBotPijl() -> Duration? {
        guard var spel, botIsAanBeurt, let niveau = spel.instellingen.dartbot else {
            botTaak = nil
            botDenkt = false
            return nil
        }
        guard spel.pijlen.count == botVerwacht else {
            // Het potje staat anders dan toen hij ging nadenken: opnieuw beginnen, niet blijven hangen.
            botTaak = nil
            botDenkt = false
            planBot()
            return nil
        }
        let stand = spel.stand
        let pijl = CricketBot(niveau: niveau).pijl(stand: stand, ik: 1, rng: &toeval)
        var gebeurtenis = try? spel.gooi(doel: pijl.doel, keer: pijl.keer)
        if gebeurtenis == nil {
            // Zou niet moeten kunnen; liever een misser dan een bot die blijft hangen.
            gebeurtenis = try? spel.gooi(doel: nil, keer: 0)
        }
        guard let g = gebeurtenis else {
            assertionFailure("Dartbot kan geen pijl gooien")
            botTaak = nil
            botDenkt = false
            return nil
        }
        self.spel = spel
        botVerwacht += 1
        meld(g, bot: true)
        omroep(g)
        bewaar()
        if botIsAanBeurt { return pijlWacht }
        // Zijn beurt is af (of het potje is voorbij): zijn pijlen blijven nog even in beeld.
        toonBotBeurt()
        // Misschien is hij meteen weer aan de beurt in een nieuwe leg.
        botTaak = nil
        botDenkt = false
        planBot()
        return nil
    }

    /// Zijn laatste drie pijlen (of minder, als de leg eerder eindigde) blijven `zichttijd` in beeld.
    private func toonBotBeurt() {
        guard let spel else { return }
        var pijlen: [CricketPijl] = []
        for p in spel.pijlen.reversed() {
            guard p.speler == 1, pijlen.count < 3 else { break }
            pijlen.insert(p, at: 0)
        }
        guard !pijlen.isEmpty else { return }
        botBeurt = pijlen
        zichtTaak?.cancel()
        let wacht = zichttijd
        zichtTaak = Task { @MainActor [weak self] in
            do { try await Task.sleep(for: wacht) } catch { return }
            guard let self, self.botBeurt == pijlen else { return }
            self.botBeurt = nil
        }
    }

    // MARK: Intern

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

    private func omroep(_ g: Gebeurtenis) {
        guard let stem, stem.aan, let spel else { return }
        if let tekst = Omroep.cricket(g, namen: spel.instellingen.spelers) { stem.zeg(tekst) }
    }

    private func bewaar() {
        if let spel, let data = try? JSONEncoder().encode(spel) {
            opslag.set(data, forKey: CricketModel.sleutel)
        } else {
            opslag.removeObject(forKey: CricketModel.sleutel)
        }
    }
}
