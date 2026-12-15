import Foundation
import Observation

/// Het lopende Killer-potje voor de schermen: pijl voor pijl invoeren en bewaren op het toestel.
/// Staat los van X01 en Cricket: er is hooguit één potje tegelijk open, maar elk heeft zijn eigen sleutel.
/// Een Killer-potje komt niet in de uitslagen of statistieken.
@MainActor @Observable
final class KillerModel {
    static let sleutel = "darts.killer"

    private(set) var spel: KillerSpel?
    /// Telt op bij elke geweigerde pijl (voor de trilling).
    private(set) var fouten = 0
    /// De laatste gebeurtenis die een melding waard is (killer, uit of winst).
    private(set) var melding: KillerGebeurtenis?
    private(set) var meldingen = 0
    private var eigenStemAan = true
    /// De stem-instelling staat in de gedeelde `Stem`, zodat alle spellen dezelfde waarde zien.
    var stemAan: Bool { stem?.aan ?? eigenStemAan }

    @ObservationIgnored private let opslag: UserDefaults
    @ObservationIgnored private let stem: Stem?

    init(opslag: UserDefaults = .standard, stem: Stem? = nil) {
        self.opslag = opslag
        self.stem = stem
        eigenStemAan = Voorkeuren(opslag: opslag).stem
        stem?.aan = eigenStemAan
        if let data = opslag.data(forKey: KillerModel.sleutel) {
            if let spel = try? JSONDecoder().decode(KillerSpel.self, from: data) {
                self.spel = spel
            } else {
                // Kapotte gegevens: liever een leeg beginscherm dan een potje dat niet te openen is.
                opslag.removeObject(forKey: KillerModel.sleutel)
            }
        }
    }

    var bezig: Bool { spel != nil }

    /// Is er een pijl om terug te nemen?
    var kanOngedaan: Bool { !(spel?.pijlen.isEmpty ?? true) }

    func start(_ instellingen: KillerInstellingen) {
        zet(KillerSpel(instellingen))
    }

    /// Zet een nieuw open potje (of wist het met nil).
    func zet(_ nieuw: KillerSpel?) {
        stem?.stil()
        spel = nieuw
        melding = nil
        bewaar()
    }

    func stop() { zet(nil) }

    /// Hetzelfde potje opnieuw met dezelfde nummers; de volgende speler begint.
    func revanche() {
        guard let spel else { return }
        var i = spel.instellingen
        i.beginner = (i.beginner + 1) % i.spelers.count
        zet(KillerSpel(i))
    }

    func zetStem(_ aan: Bool) {
        eigenStemAan = aan
        stem?.aan = aan
        Voorkeuren(opslag: opslag).stem = aan
    }

    // MARK: Invoer

    /// Eén pijl voor wie aan de beurt is: op de dubbel van speler `doel`, of nil voor mis.
    func gooi(_ doel: Int?) {
        guard var spel else { return }
        let ervoor = spel.pijlen.count
        spel.gooi(doel)
        guard spel.pijlen.count > ervoor else {
            fouten += 1
            return
        }
        self.spel = spel
        if let g = spel.stand.laatste {
            meld(g)
            omroep(g, namen: spel.instellingen.spelers)
        }
        bewaar()
    }

    /// Haalt de laatste pijl weg; wat de stem nog zegt wordt meteen afgebroken.
    func ongedaan() {
        guard var spel, !spel.pijlen.isEmpty else { return }
        stem?.stil()
        spel.ongedaan()
        self.spel = spel
        melding = nil
        bewaar()
    }

    // MARK: Intern

    private func meld(_ g: KillerGebeurtenis) {
        switch g {
        case .killer, .uit, .gewonnen:
            melding = g
            meldingen += 1
        case .levenKwijt, .niets:
            break
        }
    }

    private func omroep(_ g: KillerGebeurtenis, namen: [String]) {
        guard let stem, stem.aan else { return }
        if let tekst = Omroep.killer(g, namen: namen) { stem.zeg(tekst) }
    }

    private func bewaar() {
        if let spel, let data = try? JSONEncoder().encode(spel) {
            opslag.set(data, forKey: KillerModel.sleutel)
        } else {
            opslag.removeObject(forKey: KillerModel.sleutel)
        }
    }
}
