import Foundation

// Het verkeer tussen telefoons voor een toernooi op meerdere borden, als klein protocol.
// Er zijn twee uitvoeringen: `NepNet` hieronder (in het geheugen, voor tests en proefstanden)
// en het Network-framework (Bonjour, peer-to-peer). `BordenModel` kent alleen de protocollen.
// Alle callbacks worden op de main actor aangeroepen.

struct GevondenToernooi: Identifiable, Equatable, Sendable, Codable {
    let id: String
    /// Bijvoorbeeld "Jan, Piet, Klaas, Kees · 501".
    let omschrijving: String
}

/// De kant van de telefoon die het toernooi leidt: ontvangt van alle deelnemers.
@MainActor
protocol LeiderKanaal: AnyObject {
    var ontvangen: (@MainActor (_ verbinding: UUID, _ data: Data) -> Void)? { get set }
    var weg: (@MainActor (_ verbinding: UUID) -> Void)? { get set }
    /// Meldt dat `geweigerd` veranderd is.
    var veranderd: (@MainActor () -> Void)? { get set }
    /// Waar toegang tot het lokale netwerk geweigerd is.
    var geweigerd: Bool { get }
    func start(omschrijving: String)
    func stop()
    func stuur(_ data: Data, naar verbinding: UUID)
    func stuurIedereen(_ data: Data)
}

/// De kant van een deelnemer: zoekt toernooien in de buurt en praat met de leider.
/// Na een verbroken verbinding probeert het kanaal zelf opnieuw te verbinden zolang `verbind` geldt.
/// `verbonden` en `gevonden` gaan via `veranderd` mee.
@MainActor
protocol DeelnemerKanaal: AnyObject {
    var gevonden: [GevondenToernooi] { get }
    var veranderd: (@MainActor () -> Void)? { get set }
    var ontvangen: (@MainActor (Data) -> Void)? { get set }
    var verbonden: Bool { get }
    /// Waar toegang tot het lokale netwerk geweigerd is; `veranderd` meldt de wijziging.
    var geweigerd: Bool { get }
    func zoek()
    func stopZoeken()
    func verbind(_ t: GevondenToernooi)
    func verbreek()
    func stuur(_ data: Data)
}

extension DeelnemerKanaal {
    var geweigerd: Bool { false }
}

extension LeiderKanaal {
    var geweigerd: Bool { false }
}

// MARK: Nep-net

/// Een net in het geheugen met hooguit één leider (een nieuwe leider vervangt de vorige) en
/// willekeurig veel deelnemers. Bezorgt SYNCHROON: `stuur` roept de ontvanger meteen aan.
/// Dat maakt tests eenvoudig; wie een antwoord op een ontvangen bericht stuurt, komt dus al terug
/// in de afzender terwijl die nog in `stuur` zit. De modellen houden daarom hun toestand bij en
/// bewaren die vóórdat ze iets versturen, en leggen een wachtende vraag vast vóór ze versturen.
/// Het toernooi heeft op het nep-net altijd id "nep-toernooi".
@MainActor
final class NepNet {
    fileprivate static let toernooiID = "nep-toernooi"

    fileprivate var actieveLeider: NepLeider?
    fileprivate var deelnemers: [NepDeelnemer] = []

    init() {}

    func leider() -> LeiderKanaal {
        if let oud = actieveLeider { oud.stop() }
        let nieuw = NepLeider(net: self)
        actieveLeider = nieuw
        return nieuw
    }

    func deelnemer() -> DeelnemerKanaal {
        let d = NepDeelnemer(net: self)
        deelnemers.append(d)
        return d
    }

    /// Laat de verbinding van deze deelnemer wegvallen (en niet vanzelf terugkomen).
    func knip(_ d: DeelnemerKanaal) {
        guard let d = d as? NepDeelnemer else { return }
        d.geknipt = true
        ververs()
    }

    /// Laat de verbinding terugkomen (zoals het kanaal zelf opnieuw verbindt).
    func herstel(_ d: DeelnemerKanaal) {
        guard let d = d as? NepDeelnemer else { return }
        d.geknipt = false
        ververs()
    }

    /// Brengt elke deelnemer in de juiste toestand en meldt wat veranderd is.
    fileprivate func ververs() {
        for d in deelnemers { d.ververs() }
    }
}

@MainActor
private final class NepLeider: LeiderKanaal {
    var ontvangen: (@MainActor (UUID, Data) -> Void)?
    var weg: (@MainActor (UUID) -> Void)?
    var veranderd: (@MainActor () -> Void)?
    private unowned let net: NepNet
    private(set) var omschrijving = ""
    private(set) var actief = false

    init(net: NepNet) { self.net = net }

    func start(omschrijving: String) {
        self.omschrijving = omschrijving
        actief = true
        net.ververs()
    }

    func stop() {
        guard actief else { return }
        actief = false
        net.ververs()
    }

    func stuur(_ data: Data, naar verbinding: UUID) {
        guard actief, let d = net.deelnemers.first(where: { $0.id == verbinding && $0.verbonden }) else { return }
        d.ontvangen?(data)
    }

    func stuurIedereen(_ data: Data) {
        guard actief else { return }
        for d in net.deelnemers where d.verbonden { d.ontvangen?(data) }
    }
}

@MainActor
private final class NepDeelnemer: DeelnemerKanaal {
    let id = UUID()
    var veranderd: (@MainActor () -> Void)?
    var ontvangen: (@MainActor (Data) -> Void)?
    private(set) var verbonden = false
    private(set) var gevonden: [GevondenToernooi] = []
    var geknipt = false
    private var zoekt = false
    private var doel: GevondenToernooi?
    private unowned let net: NepNet
    /// De leider waarmee verbonden is, om hem een `weg` te geven als hij verdwijnt.
    private weak var verbondenMet: NepLeider?

    init(net: NepNet) { self.net = net }

    func zoek() {
        zoekt = true
        net.ververs()
    }

    func stopZoeken() {
        zoekt = false
        net.ververs()
    }

    func verbind(_ t: GevondenToernooi) {
        doel = t
        net.ververs()
    }

    func verbreek() {
        doel = nil
        net.ververs()
    }

    func stuur(_ data: Data) {
        guard verbonden, let leider = verbondenMet else { return }
        leider.ontvangen?(id, data)
    }

    func ververs() {
        let leider = net.actieveLeider
        let leiderActief = leider?.actief == true
        let nieuweLijst: [GevondenToernooi]
        if zoekt, leiderActief, let leider {
            nieuweLijst = [GevondenToernooi(id: NepNet.toernooiID, omschrijving: leider.omschrijving)]
        } else {
            nieuweLijst = []
        }
        let wil = leiderActief && !geknipt && doel?.id == NepNet.toernooiID
        var gewijzigd = nieuweLijst != gevonden
        gevonden = nieuweLijst
        if wil != verbonden || (wil && verbondenMet !== leider) {
            let was = verbondenMet
            verbonden = wil
            verbondenMet = wil ? leider : nil
            gewijzigd = true
            if let was, was !== leider || !wil { was.weg?(id) }
        }
        if gewijzigd { veranderd?() }
    }
}
