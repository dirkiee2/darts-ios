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

    @ObservationIgnored private let opslag: UserDefaults
    @ObservationIgnored private let stem: Stem?

    init(opslag: UserDefaults = .standard, stem: Stem? = nil) {
        self.opslag = opslag
        self.stem = stem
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
        spel = nieuw
        keer = 1
        melding = nil
        bewaar()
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
        guard var spel else { return }
        do {
            let g = try spel.gooi(doel: doel, keer: keer)
            self.spel = spel
            keer = 1
            meld(g)
            omroep(g)
            bewaar()
        } catch {
            fouten += 1
        }
    }

    /// Haalt de laatste pijl weg; wat de stem nog zegt wordt meteen afgebroken.
    func ongedaan() {
        guard var spel, !spel.pijlen.isEmpty else { return }
        stem?.stil()
        spel.ongedaan()
        self.spel = spel
        keer = 1
        melding = nil
        bewaar()
    }

    // MARK: Intern

    private func meld(_ g: Gebeurtenis) {
        switch g {
        case .legGewonnen, .setGewonnen, .potjeGewonnen:
            melding = g
            meldingen += 1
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
