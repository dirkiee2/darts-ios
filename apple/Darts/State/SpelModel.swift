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

    @ObservationIgnored private let opslag: UserDefaults
    @ObservationIgnored private let stem: Stem?

    init(opslag: UserDefaults = .standard, stem: Stem? = nil) {
        self.opslag = opslag
        self.stem = stem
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
        spel = nieuw
        self.toernooiWedstrijd = nieuw == nil ? nil : toernooiWedstrijd
        invoer = ""
        vraagPijlen = nil
        melding = nil
        bewaar()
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
        zet(spel.revanche())
    }

    // MARK: Cijferblok

    func tik(_ cijfer: Int) {
        guard invoer.count < 3 else { return }
        if invoer == "0" { invoer = "" }
        invoer += String(cijfer)
    }

    func wis() {
        if !invoer.isEmpty { invoer.removeLast() }
    }

    /// OK: de ingetikte score (leeg = 0) als beurt.
    func bevestig() {
        gooi(Int(invoer) ?? 0)
    }

    /// Snelknop: meteen deze score.
    func snel(_ score: Int) {
        gooi(score)
    }

    func gooi(_ score: Int) {
        guard var spel else { return }
        let stand = spel.stand
        let rest = stand.rest[stand.aanBeurt]
        if score == rest, let minst = Uitgooi.minstePijlen(rest), minst < 3 {
            vraagPijlen = (score, minst)
            return
        }
        do {
            let g = try spel.gooi(score)
            self.spel = spel
            invoer = ""
            meld(g)
            omroep(g, score: score, voor: stand)
            bewaar()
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
            self.spel = spel
            invoer = ""
            meld(g)
            omroep(g, score: vraag.score, voor: stand)
            bewaar()
        }
    }

    func ongedaan() {
        guard var spel, !spel.beurten.isEmpty else { return }
        spel.ongedaan()
        self.spel = spel
        invoer = ""
        melding = nil
        bewaar()
    }

    /// De stem zegt de score van deze beurt en, als het kan, wie er nu op een uitgooibare rest staat.
    private func omroep(_ g: Gebeurtenis, score: Int, voor oud: Stand) {
        guard let stem, stem.aan, let spel else { return }
        let nu = spel.stand
        let namen = spel.instellingen.spelers
        let wie = namen[oud.aanBeurt]
        let volgende = (naam: namen[nu.aanBeurt], rest: nu.rest[nu.aanBeurt])
        let tekst = Omroep.naBeurt(g, score: score, naam: wie, volgende: volgende,
                                   alleen: namen.count == 1)
        stem.zeg(tekst)
    }

    private func meld(_ g: Gebeurtenis) {
        switch g {
        case .legGewonnen, .setGewonnen, .potjeGewonnen:
            melding = g
            meldingen += 1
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
