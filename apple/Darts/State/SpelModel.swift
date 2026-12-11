import Foundation
import Observation

/// Het lopende potje voor de schermen: invoer op het cijferblok, opslaan op het toestel.
@MainActor @Observable
final class SpelModel {
    static let sleutel = "darts.lopend"

    private(set) var spel: Spel?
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

    @ObservationIgnored private let opslag: UserDefaults

    init(opslag: UserDefaults = .standard) {
        self.opslag = opslag
        if let data = opslag.data(forKey: SpelModel.sleutel),
           let spel = try? JSONDecoder().decode(Spel.self, from: data) {
            self.spel = spel
        }
    }

    var bezig: Bool { spel != nil }

    func start(_ instellingen: Instellingen) {
        zet(Spel(instellingen))
    }

    func zet(_ nieuw: Spel?) {
        spel = nieuw
        invoer = ""
        vraagPijlen = nil
        melding = nil
        bewaar()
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
            bewaar()
        } catch let fout as Invoerfout {
            laatsteFout = fout
            fouten += 1
        } catch {}
    }

    /// Antwoord op "met hoeveel pijlen uitgegooid?". `nil` = annuleren.
    func uitgegooid(pijlen: Int?) {
        guard let vraag = vraagPijlen, var spel else { return }
        vraagPijlen = nil
        guard let pijlen else { return }
        if let g = try? spel.gooi(vraag.score, pijlen: pijlen) {
            self.spel = spel
            invoer = ""
            meld(g)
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
    }
}
