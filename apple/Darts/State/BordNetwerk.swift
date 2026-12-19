import Foundation
import Network

// Het echte net voor een toernooi op meerdere borden: Bonjour + peer-to-peer via het
// Network-framework. `BordenModel` kent alleen de protocollen uit `BordKanaal.swift`.
// Alles draait op de main queue; de handlers springen met `MainActor.assumeIsolated` terug
// naar de main actor. Er wordt niets via internet of een server verstuurd.
// Onderweg staat elk bericht als 4 bytes lengte + bericht (`Frame`).

private enum NetwerkHulp {
    static let type = "_dartstoernooi._tcp"
    static let wachtOpnieuw: Duration = .seconds(2)
    /// `kDNSServiceErr_PolicyDenied`: de gebruiker weigerde toegang tot het lokale netwerk.
    /// Als getal, zodat `dnssd` niet apart geïmporteerd hoeft te worden.
    static let beleidGeweigerd: Int32 = -65570

    static func parameters() -> NWParameters {
        let tcp = NWProtocolTCP.Options()
        tcp.noDelay = true
        tcp.connectionTimeout = 5
        tcp.enableKeepalive = true
        tcp.keepaliveIdle = 5
        tcp.keepaliveInterval = 3
        tcp.keepaliveCount = 3
        let p = NWParameters(tls: nil, tcp: tcp)
        p.includePeerToPeer = true
        return p
    }

    /// Een Bonjour-servicenaam mag hooguit 63 bytes UTF-8 zijn; we knippen nooit midden in een teken.
    static func servicenaam(_ tekst: String) -> String {
        var uit = ""
        var bytes = 0
        for teken in tekst {
            let n = String(teken).utf8.count
            if bytes + n > 63 { break }
            uit.append(teken)
            bytes += n
        }
        return uit.isEmpty ? "Toernooi" : uit
    }

    static func isGeweigerd(_ fout: NWError) -> Bool {
        if case .dns(let code) = fout { return code == beleidGeweigerd }
        return false
    }

    /// De servicenaam van een gevonden Bonjour-resultaat.
    static func naam(_ endpoint: NWEndpoint) -> String? {
        if case .service(let naam, _, _, _) = endpoint { return naam }
        return nil
    }
}

// MARK: Leider

@MainActor
final class NetwerkLeider: LeiderKanaal {
    var ontvangen: (@MainActor (UUID, Data) -> Void)?
    var weg: (@MainActor (UUID) -> Void)?
    var veranderd: (@MainActor () -> Void)?
    /// Waar toegang tot het lokale netwerk geweigerd is (de leider adverteert dan niet).
    var geweigerd: Bool { luisterGeweigerd || browserGeweigerd }
    private var luisterGeweigerd = false { didSet { meldWijziging(oud: oldValue || browserGeweigerd) } }
    private var browserGeweigerd = false { didSet { meldWijziging(oud: luisterGeweigerd || oldValue) } }

    private func meldWijziging(oud: Bool) {
        if geweigerd != oud { veranderd?() }
    }

    private var omschrijving = ""
    private var actief = false
    private var luisteraar: NWListener?
    private var luisterVolgnummer = 0
    /// Alleen om een geweigerde toestemming te zien: een `NWListener` meldt die niet altijd.
    private var toestemmingBrowser: NWBrowser?
    private var verbindingen: [UUID: NWConnection] = [:]
    private var klaar: Set<UUID> = []
    private var buffers: [UUID: Data] = [:]
    private var herstelTaak: Task<Void, Never>?
    private var browserHerstelTaak: Task<Void, Never>?

    init() {}

    isolated deinit {
        herstelTaak?.cancel()
        browserHerstelTaak?.cancel()
        luisteraar?.cancel()
        toestemmingBrowser?.cancel()
        for c in verbindingen.values { c.cancel() }
    }

    func start(omschrijving: String) {
        stop()
        self.omschrijving = omschrijving
        actief = true
        maakLuisteraar()
        startToestemmingBrowser()
    }

    private func startToestemmingBrowser() {
        let b = NWBrowser(for: .bonjour(type: NetwerkHulp.type, domain: nil), using: NetwerkHulp.parameters())
        b.stateUpdateHandler = { [weak self] staat in
            MainActor.assumeIsolated { self?.toestemmingStaat(staat) }
        }
        b.browseResultsChangedHandler = { _, _ in }
        toestemmingBrowser = b
        b.start(queue: .main)
    }

    /// Na een mislukte detectie-browser (zonder beleidsfout) na 2 s opnieuw starten.
    private func plantBrowserHerstel() {
        browserHerstelTaak?.cancel()
        browserHerstelTaak = Task { @MainActor [weak self] in
            try? await Task.sleep(for: NetwerkHulp.wachtOpnieuw)
            guard let self, !Task.isCancelled else { return }
            self.browserHerstelTaak = nil
            if self.actief, self.toestemmingBrowser == nil { self.startToestemmingBrowser() }
        }
    }

    private func toestemmingStaat(_ staat: NWBrowser.State) {
        guard actief else { return }
        switch staat {
        case .waiting(let fout):
            if NetwerkHulp.isGeweigerd(fout) { browserGeweigerd = true }
        case .failed(let fout):
            toestemmingBrowser?.cancel()
            toestemmingBrowser = nil
            if NetwerkHulp.isGeweigerd(fout) {
                browserGeweigerd = true
            } else {
                plantBrowserHerstel()
            }
        case .ready:
            browserGeweigerd = false
        default:
            break
        }
    }

    func stop() {
        actief = false
        herstelTaak?.cancel()
        herstelTaak = nil
        luisterVolgnummer += 1
        luisteraar?.cancel()
        luisteraar = nil
        browserHerstelTaak?.cancel()
        browserHerstelTaak = nil
        toestemmingBrowser?.cancel()
        toestemmingBrowser = nil
        luisterGeweigerd = false
        browserGeweigerd = false
        // Eerst leegmaken: de `cancelled`-meldingen vinden dan niets meer en roepen geen `weg` aan.
        let alle = verbindingen.values
        verbindingen = [:]
        buffers = [:]
        klaar = []
        for c in alle { c.cancel() }
    }

    func stuur(_ data: Data, naar verbinding: UUID) {
        verbindingen[verbinding]?.send(content: Frame.verpak(data), completion: .contentProcessed { _ in })
    }

    func stuurIedereen(_ data: Data) {
        let pakket = Frame.verpak(data)
        for (id, c) in verbindingen where klaar.contains(id) {
            c.send(content: pakket, completion: .contentProcessed { _ in })
        }
    }

    private func maakLuisteraar() {
        guard actief else { return }
        let l: NWListener
        do {
            l = try NWListener(using: NetwerkHulp.parameters())
        } catch {
            plantHerstel()
            return
        }
        l.service = NWListener.Service(name: NetwerkHulp.servicenaam(omschrijving), type: NetwerkHulp.type)
        luisterVolgnummer += 1
        let nummer = luisterVolgnummer
        l.stateUpdateHandler = { [weak self] staat in
            MainActor.assumeIsolated { self?.luisterStaat(staat, nummer: nummer) }
        }
        l.newConnectionHandler = { [weak self] c in
            MainActor.assumeIsolated { self?.nieuw(c, nummer: nummer) }
        }
        luisteraar = l
        l.start(queue: .main)
    }

    private func luisterStaat(_ staat: NWListener.State, nummer: Int) {
        guard nummer == luisterVolgnummer, actief else { return }
        switch staat {
        case .ready:
            luisterGeweigerd = false
        case .waiting(let fout):
            if NetwerkHulp.isGeweigerd(fout) { luisterGeweigerd = true }
        case .failed(let fout):
            if NetwerkHulp.isGeweigerd(fout) { luisterGeweigerd = true }
            luisteraar?.cancel()
            luisteraar = nil
            luisterVolgnummer += 1
            plantHerstel()
        default:
            break
        }
    }

    /// Na een mislukte luisteraar na 2 s opnieuw adverteren, zolang de leider actief is.
    private func plantHerstel() {
        herstelTaak?.cancel()
        herstelTaak = Task { @MainActor [weak self] in
            try? await Task.sleep(for: NetwerkHulp.wachtOpnieuw)
            guard let self, !Task.isCancelled else { return }
            self.herstelTaak = nil
            guard self.actief, self.luisteraar == nil else { return }
            self.maakLuisteraar()
        }
    }

    private func nieuw(_ c: NWConnection, nummer: Int) {
        guard nummer == luisterVolgnummer, actief else {
            c.cancel()
            return
        }
        let id = UUID()
        verbindingen[id] = c
        buffers[id] = Data()
        c.stateUpdateHandler = { [weak self] staat in
            MainActor.assumeIsolated { self?.verbindingStaat(staat, id: id) }
        }
        c.start(queue: .main)
    }

    private func verbindingStaat(_ staat: NWConnection.State, id: UUID) {
        switch staat {
        case .ready:
            klaar.insert(id)
            lees(id: id)
        case .failed, .cancelled:
            laatVallen(id)
        default:
            break
        }
    }

    private func lees(id: UUID) {
        guard let c = verbindingen[id] else { return }
        c.receive(minimumIncompleteLength: 1, maximumLength: 65_536) { [weak self] data, _, klaar, fout in
            MainActor.assumeIsolated {
                self?.binnen(id: id, data: data, klaar: klaar, fout: fout)
            }
        }
    }

    private func binnen(id: UUID, data: Data?, klaar: Bool, fout: NWError?) {
        guard verbindingen[id] != nil else { return }
        if let data, !data.isEmpty {
            var buffer = buffers[id] ?? Data()
            buffer.append(data)
            let berichten: [Data]
            do {
                berichten = try Frame.lees(&buffer)
            } catch {
                laatVallen(id)
                return
            }
            buffers[id] = buffer
            for bericht in berichten {
                // Een bericht kan de verbinding al hebben laten vallen.
                guard verbindingen[id] != nil else { return }
                ontvangen?(id, bericht)
            }
        }
        if fout != nil || klaar {
            laatVallen(id)
        } else {
            lees(id: id)
        }
    }

    /// Sluit één verbinding en meldt `weg` precies één keer.
    private func laatVallen(_ id: UUID) {
        guard let c = verbindingen.removeValue(forKey: id) else { return }
        buffers[id] = nil
        klaar.remove(id)
        c.cancel()
        weg?(id)
    }
}

// MARK: Deelnemer

/// Het browsen blijft aan zolang er gezocht wordt of er een doel is (`verbind`). Zo staat de
/// lijst klaar om na een verbroken verbinding meteen weer dezelfde service te vinden.
@MainActor
final class NetwerkDeelnemer: DeelnemerKanaal {
    var veranderd: (@MainActor () -> Void)?
    var ontvangen: (@MainActor (Data) -> Void)?
    private(set) var verbonden = false
    private(set) var gevonden: [GevondenToernooi] = []
    /// Waar toegang tot het lokale netwerk geweigerd is.
    private(set) var geweigerd = false

    private var zoekt = false
    private var doel: GevondenToernooi?
    private var browser: NWBrowser?
    private var browserVolgnummer = 0
    private var eindpunten: [String: NWEndpoint] = [:]
    private var verbinding: NWConnection?
    private var verbindingVolgnummer = 0
    private var buffer = Data()
    private var herstelTaak: Task<Void, Never>?

    init() {}

    isolated deinit {
        herstelTaak?.cancel()
        browser?.cancel()
        verbinding?.cancel()
    }

    func zoek() {
        zoekt = true
        startBrowser()
    }

    func stopZoeken() {
        zoekt = false
        stopBrowserAlsOverbodig()
    }

    func verbind(_ t: GevondenToernooi) {
        if doel?.id != t.id { sluit() }
        doel = t
        startBrowser()
        verbindNu()
    }

    func verbreek() {
        doel = nil
        herstelTaak?.cancel()
        herstelTaak = nil
        sluit()
        stopBrowserAlsOverbodig()
    }

    func stuur(_ data: Data) {
        guard verbonden else { return }
        verbinding?.send(content: Frame.verpak(data), completion: .contentProcessed { _ in })
    }

    // MARK: Zoeken

    private func startBrowser() {
        guard browser == nil else { return }
        let b = NWBrowser(for: .bonjour(type: NetwerkHulp.type, domain: nil), using: NetwerkHulp.parameters())
        browserVolgnummer += 1
        let nummer = browserVolgnummer
        b.stateUpdateHandler = { [weak self] staat in
            MainActor.assumeIsolated { self?.browserStaat(staat, nummer: nummer) }
        }
        b.browseResultsChangedHandler = { [weak self] resultaten, _ in
            MainActor.assumeIsolated { self?.resultaten(resultaten, nummer: nummer) }
        }
        browser = b
        b.start(queue: .main)
    }

    private func stopBrowserAlsOverbodig() {
        guard !zoekt, doel == nil, let b = browser else { return }
        browserVolgnummer += 1
        browser = nil
        b.cancel()
        eindpunten = [:]
        if !gevonden.isEmpty {
            gevonden = []
            veranderd?()
        }
    }

    private func browserStaat(_ staat: NWBrowser.State, nummer: Int) {
        guard nummer == browserVolgnummer else { return }
        switch staat {
        case .ready:
            if geweigerd {
                geweigerd = false
                veranderd?()
            }
        case .waiting(let fout):
            if NetwerkHulp.isGeweigerd(fout), !geweigerd {
                geweigerd = true
                veranderd?()
            }
        case .failed(let fout):
            if NetwerkHulp.isGeweigerd(fout) { geweigerd = true }
            browserVolgnummer += 1
            browser?.cancel()
            browser = nil
            eindpunten = [:]
            gevonden = []
            veranderd?()
            if zoekt || doel != nil { plantHerstel() }
        default:
            break
        }
    }

    private func resultaten(_ set: Set<NWBrowser.Result>, nummer: Int) {
        guard nummer == browserVolgnummer else { return }
        // Eén item per servicenaam, ook als dezelfde naam op meer netwerken verschijnt.
        var nieuw: [String: NWEndpoint] = [:]
        for r in set {
            if let naam = NetwerkHulp.naam(r.endpoint) { nieuw[naam] = r.endpoint }
        }
        let oud = doel.flatMap { eindpunten[$0.id] }
        eindpunten = nieuw
        gevonden = nieuw.keys.sorted().map { GevondenToernooi(id: $0, omschrijving: $0) }
        veranderd?()
        // Staat het doel weer in de lijst, dan verbinden: zonder verbinding of wachttijd meteen; met een
        // hangende poging (nog niet klaar) die poging vervangen als het eindpunt veranderd is.
        guard let doel, nieuw[doel.id] != nil else { return }
        if verbinding == nil {
            if herstelTaak == nil { verbindNu() }
        } else if !verbonden, oud != nieuw[doel.id] {
            sluit()
            verbindNu()
        }
    }

    // MARK: Verbinden

    private func verbindNu() {
        guard let doel, verbinding == nil, let eindpunt = eindpunten[doel.id] else { return }
        let c = NWConnection(to: eindpunt, using: NetwerkHulp.parameters())
        verbindingVolgnummer += 1
        let nummer = verbindingVolgnummer
        buffer = Data()
        c.stateUpdateHandler = { [weak self] staat in
            MainActor.assumeIsolated { self?.verbindingStaat(staat, nummer: nummer) }
        }
        verbinding = c
        c.start(queue: .main)
    }

    private func verbindingStaat(_ staat: NWConnection.State, nummer: Int) {
        guard nummer == verbindingVolgnummer, verbinding != nil else { return }
        switch staat {
        case .ready:
            geweigerd = false
            verbonden = true
            veranderd?()
            lees(nummer: nummer)
        case .waiting(let fout):
            if NetwerkHulp.isGeweigerd(fout), !geweigerd {
                geweigerd = true
                veranderd?()
            }
            // Geweigerd, time-out of niet te vinden: de poging opgeven en na 2 s opnieuw proberen.
            verloren()
        case .failed, .cancelled:
            verloren()
        default:
            break
        }
    }

    private func lees(nummer: Int) {
        guard nummer == verbindingVolgnummer, let c = verbinding else { return }
        c.receive(minimumIncompleteLength: 1, maximumLength: 65_536) { [weak self] data, _, klaar, fout in
            MainActor.assumeIsolated {
                self?.binnen(nummer: nummer, data: data, klaar: klaar, fout: fout)
            }
        }
    }

    private func binnen(nummer: Int, data: Data?, klaar: Bool, fout: NWError?) {
        guard nummer == verbindingVolgnummer, verbinding != nil else { return }
        if let data, !data.isEmpty {
            buffer.append(data)
            let berichten: [Data]
            do {
                berichten = try Frame.lees(&buffer)
            } catch {
                verloren()
                return
            }
            for bericht in berichten {
                guard nummer == verbindingVolgnummer, verbinding != nil else { return }
                ontvangen?(bericht)
            }
        }
        guard nummer == verbindingVolgnummer, verbinding != nil else { return }
        if fout != nil || klaar {
            verloren()
        } else {
            lees(nummer: nummer)
        }
    }

    /// Sluit zonder te melden en zonder opnieuw te verbinden (bij `verbreek` en een ander doel).
    private func sluit() {
        verbindingVolgnummer += 1
        let c = verbinding
        verbinding = nil
        buffer = Data()
        c?.cancel()
        if verbonden {
            verbonden = false
            veranderd?()
        }
    }

    /// De verbinding viel weg (of het bericht was kapot): melden, en na 2 s opnieuw proberen.
    private func verloren() {
        sluit()
        if doel != nil { plantHerstel() }
    }

    private func plantHerstel() {
        herstelTaak?.cancel()
        herstelTaak = Task { @MainActor [weak self] in
            try? await Task.sleep(for: NetwerkHulp.wachtOpnieuw)
            guard let self, !Task.isCancelled else { return }
            self.herstelTaak = nil
            guard self.zoekt || self.doel != nil else { return }
            self.startBrowser()
            if self.doel != nil { self.verbindNu() }
        }
    }
}
