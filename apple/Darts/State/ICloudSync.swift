import Foundation
import Observation
import SwiftData
#if canImport(UIKit)
import UIKit
#endif

/// Bewaart per toestel een back-upbestand in de iCloud-container van de app en neemt de bestanden van andere
/// toestellen over. Alles wat met bestanden te maken heeft gebeurt buiten de hoofdlijn (`ICloudBestanden`);
/// alleen het werk met de opslag (`ModelContext`) blijft op de hoofdlijn. Problemen met iCloud worden alleen
/// als rustige regel getoond: nooit een melding, nooit een crash.
@MainActor
@Observable
final class ICloudSync {
    nonisolated static let containerNaam = "iCloud.nl.dirkdarts.app"
    static let sleutelAan = "darts.icloud"

    /// Wat het scherm laat zien.
    private(set) var status: ICloudStatus
    /// De schakelaar `darts.icloud` (standaard aan als de sleutel ontbreekt).
    private(set) var aan: Bool

    @ObservationIgnored private let opslag: UserDefaults
    @ObservationIgnored private let actief: Bool
    @ObservationIgnored private let map: (@Sendable () -> URL?)?
    @ObservationIgnored private var context: ModelContext?
    @ObservationIgnored private var bezig = false
    @ObservationIgnored private var wachtLezen = false
    @ObservationIgnored private var wachtSchrijven = false
    @ObservationIgnored private var schrijfTaak: Task<Void, Never>?
    @ObservationIgnored private var waarnemer: NSObjectProtocol?
    @ObservationIgnored private var rondeTaak: Task<Void, Never>?
    @ObservationIgnored private var vervolgTaak: Task<Void, Never>?
    @ObservationIgnored private var laatsteLeesStart: Date?
    /// De laatst geschreven inhoud (zonder `gemaakt`), om onveranderd schrijven over te slaan.
    @ObservationIgnored private var laatsteInhoud: Data?
    #if canImport(UIKit)
    @ObservationIgnored private var achtergrondTaak = UIBackgroundTaskIdentifier.invalid
    #endif

    /// `actief: false` (proefmodus): doet niets en laat de status op "niet ingelogd" staan.
    /// `map` (alleen tests): de map waarin de bestanden staan, in plaats van de iCloud-container.
    init(opslag: UserDefaults, actief: Bool, map: (@Sendable () -> URL?)? = nil) {
        self.opslag = opslag
        self.actief = actief
        self.map = map
        let aan = opslag.object(forKey: Self.sleutelAan) as? Bool ?? true
        self.aan = aan
        status = !actief ? .nietIngelogd : (aan ? .bezig : .uit)
    }

    /// Koppelt de opslag (zonder iets te lezen of te schrijven).
    func koppel(context: ModelContext) {
        self.context = context
    }

    /// Bij het starten van de app: opslag koppelen, meeluisteren naar bewaren en meteen bijwerken.
    func start(context: ModelContext) {
        guard actief else { return }
        koppel(context: context)
        if waarnemer == nil {
            waarnemer = NotificationCenter.default.addObserver(
                forName: ModelContext.didSave, object: nil, queue: .main
            ) { [weak self] _ in
                MainActor.assumeIsolated { self?.gewijzigd() }
            }
        }
        guard aan else { return }
        _ = plan(lezen: true)
    }

    func appActief() {
        guard actief, aan, context != nil else { return }
        // Bij het starten komt dit vlak na `start`: een tweede keer lezen is dan niet nodig.
        if let laatste = laatsteLeesStart, Date.now.timeIntervalSince(laatste) < 5 { return }
        _ = plan(lezen: true)
    }

    func appAchtergrond() {
        schrijfTaak?.cancel()
        schrijfTaak = nil
        vervolgTaak?.cancel()
        vervolgTaak = nil
        guard actief, aan, context != nil else { return }
        let ronde = plan(lezen: false)
        #if canImport(UIKit)
        // De achtergrondtijd blijft lopen tot de ronde (ook een die al bezig was) klaar is.
        let taak = UIApplication.shared.beginBackgroundTask(expirationHandler: { [weak self] in
            MainActor.assumeIsolated { self?.eindeAchtergrond() }
        })
        // Een eerdere achtergrondtaak (snel weer naar voren en terug) eerst netjes afsluiten.
        eindeAchtergrond()
        achtergrondTaak = taak
        Task {
            await ronde.value
            eindeAchtergrond()
        }
        #endif
    }

    #if canImport(UIKit)
    private func eindeAchtergrond() {
        guard achtergrondTaak != .invalid else { return }
        UIApplication.shared.endBackgroundTask(achtergrondTaak)
        achtergrondTaak = .invalid
    }
    #endif

    /// Er is iets bewaard: schrijf het eigen bestand over 3 seconden (meerdere keren achter elkaar telt als één).
    func gewijzigd() {
        guard actief, aan, context != nil else { return }
        schrijfTaak?.cancel()
        schrijfTaak = Task { [weak self] in
            try? await Task.sleep(for: .seconds(3))
            guard !Task.isCancelled, let self else { return }
            await self.plan(lezen: false).value
        }
    }

    /// De schakelaar op het scherm.
    func zetAan(_ nieuw: Bool) {
        guard nieuw != aan else { return }
        aan = nieuw
        opslag.set(nieuw, forKey: Self.sleutelAan)
        guard actief else { return }
        if nieuw {
            status = .bezig
            _ = plan(lezen: true)
        } else {
            schrijfTaak?.cancel()
            schrijfTaak = nil
            vervolgTaak?.cancel()
            vervolgTaak = nil
            status = .uit
        }
    }

    /// Eén keer lezen en schrijven en wachten tot het klaar is (voor tests).
    func synchroniseerNu() async {
        guard actief, aan, context != nil else { return }
        await plan(lezen: true).value
    }

    // MARK: - Werk

    /// Eén ronde tegelijk; een verzoek tijdens een ronde zorgt voor één ronde erna.
    /// Geeft de taak terug die tot het eind van de lopende reeks rondes doorloopt.
    @discardableResult
    private func plan(lezen: Bool, vervolg: Bool = false) -> Task<Void, Never> {
        if bezig, let lopend = rondeTaak {
            wachtLezen = wachtLezen || lezen
            wachtSchrijven = true
            return lopend
        }
        bezig = true
        let taak = Task { await self.draaiRondes(lezen: lezen, vervolg: vervolg) }
        rondeTaak = taak
        return taak
    }

    private func draaiRondes(lezen: Bool, vervolg: Bool) async {
        var lees = lezen
        var isVervolg = vervolg
        while true {
            await ronde(lezen: lees, vervolg: isVervolg)
            guard aan, wachtLezen || wachtSchrijven else { break }
            lees = wachtLezen
            isVervolg = false
            wachtLezen = false
            wachtSchrijven = false
        }
        bezig = false
        rondeTaak = nil
    }

    private func ronde(lezen: Bool, vervolg: Bool) async {
        guard let context else { return }
        if lezen {
            laatsteLeesStart = .now
            status = .bezig
        }
        let map = self.map
        let toestel = Gegevens.toestel(opslag)
        let eigenNaam = ICloudBestanden.bestandsnaam(toestel)

        let plek = await Task.detached { ICloudBestanden.zoekMap(map) }.value
        guard case .map(let url) = plek else {
            if case .fout(let s) = plek, aan { status = s }
            return
        }

        var toepassenMislukt = false
        if lezen {
            let gelezen = await Task.detached { ICloudBestanden.leesAnderen(in: url, behalve: eigenNaam) }.value
            guard aan else { return }
            for daar in gelezen.backups {
                // Geen await tussen `hier`, de samenvoeging en het toepassen: anders kan het resultaat verouderd zijn.
                // Niet te lezen? Dan niet samenvoegen en niets schrijven.
                guard let hier = try? Gegevens.backup(context: context, opslag: opslag) else {
                    status = .nietGelezen
                    return
                }
                let s = Samenvoegen.sync(hier: hier, daar: daar)
                guard Self.heeftWerk(s) else { continue }
                // Mislukt het toepassen, dan is er niets veranderd; dan gaat het met het volgende bestand verder.
                do {
                    try Gegevens.pasToe(s, context: context, opslag: opslag)
                } catch {
                    toepassenMislukt = true
                }
            }
            // Nog niet binnen: over 10 seconden nog één keer kijken (niet nog een keer na een vervolgronde).
            if gelezen.downloadAangevraagd, !vervolg { plantVervolg() }
        }

        guard aan else { return }
        guard let eigen = try? Gegevens.backup(context: context, opslag: opslag) else {
            status = .nietGelezen
            return
        }
        let vorige = laatsteInhoud
        let uitkomst = await Task.detached { () -> (gelukt: Bool, inhoud: Data?) in
            do {
                // Zonder `gemaakt` vergelijken: is er niets veranderd, dan hoeft het bestand niet opnieuw.
                var zonderTijd = eigen
                zonderTijd.gemaakt = Date(timeIntervalSince1970: 0)
                let inhoud = try BackupCodec.codeer(zonderTijd)
                let doel = url.appendingPathComponent(eigenNaam)
                if inhoud == vorige && FileManager.default.fileExists(atPath: doel.path) { return (true, inhoud) }
                try ICloudBestanden.schrijf(try BackupCodec.codeer(eigen), naar: doel)
                return (true, inhoud)
            } catch {
                return (false, nil)
            }
        }.value
        guard aan else { return }
        laatsteInhoud = uitkomst.inhoud
        status = uitkomst.gelukt && !toepassenMislukt ? .bijgewerkt(.now) : .nietBereikbaar
    }

    private func plantVervolg() {
        vervolgTaak?.cancel()
        vervolgTaak = Task { [weak self] in
            try? await Task.sleep(for: .seconds(10))
            guard !Task.isCancelled, let self, self.aan else { return }
            self.plan(lezen: true, vervolg: true)
        }
    }

    private static func heeftWerk(_ s: Samenvoeging) -> Bool {
        !(s.nieuweUitslagen.isEmpty && s.vervangUitslagen.isEmpty && s.weg.isEmpty && s.nieuweToernooien.isEmpty
          && s.nieuweOefeningen.isEmpty && s.nieuweVerwijderingen.isEmpty && s.vergeten.isEmpty
          && s.nieuweTeruggezet.isEmpty)
    }
}

/// Het werk met bestanden, los van de hoofdlijn.
enum ICloudBestanden {
    enum Plek: Sendable {
        case map(URL)
        case fout(ICloudStatus)
    }

    static func bestandsnaam(_ toestel: UUID) -> String {
        "darts-\(toestel.uuidString).json"
    }

    /// De map met de bestanden: de iCloud-container (of de map van een test).
    static func zoekMap(_ inject: (@Sendable () -> URL?)?) -> Plek {
        if let inject {
            guard let url = inject() else { return .fout(.nietBereikbaar) }
            return .map(url)
        }
        guard FileManager.default.ubiquityIdentityToken != nil else { return .fout(.nietIngelogd) }
        guard let container = FileManager.default.url(forUbiquityContainerIdentifier: ICloudSync.containerNaam) else {
            return .fout(.nietBereikbaar)
        }
        let documenten = container.appendingPathComponent("Documents", isDirectory: true)
        do {
            try FileManager.default.createDirectory(at: documenten, withIntermediateDirectories: true)
        } catch {
            return .fout(.nietBereikbaar)
        }
        return .map(documenten)
    }

    struct Gelezen: Sendable {
        var backups: [Backup] = []
        /// Er is een download aangevraagd: het bestand is er straks.
        var downloadAangevraagd = false
    }

    /// Alle `darts-*.json` van andere toestellen die al binnen zijn. Wat nog gedownload moet worden wordt
    /// aangevraagd en komt bij de volgende keer. Kapotte of vreemde bestanden worden overgeslagen.
    static func leesAnderen(in map: URL, behalve eigenNaam: String) -> Gelezen {
        let fm = FileManager.default
        let sleutels: [URLResourceKey] = [.ubiquitousItemDownloadingStatusKey]
        guard let namen = try? fm.contentsOfDirectory(at: map, includingPropertiesForKeys: sleutels, options: []) else {
            return Gelezen()
        }
        var uit = Gelezen()
        for url in namen.sorted(by: { $0.lastPathComponent < $1.lastPathComponent }) {
            var naam = url.lastPathComponent
            // Een bestand dat nog niet binnen is staat soms als ".naam.icloud".
            if naam.hasPrefix(".") && naam.hasSuffix(".icloud") {
                naam = String(naam.dropFirst().dropLast(".icloud".count))
                if naam.hasPrefix("darts-") && naam.hasSuffix(".json") {
                    try? fm.startDownloadingUbiquitousItem(at: map.appendingPathComponent(naam))
                    uit.downloadAangevraagd = true
                }
                continue
            }
            guard naam.hasPrefix("darts-"), naam.hasSuffix(".json"), naam != eigenNaam else { continue }
            let status = (try? url.resourceValues(forKeys: Set(sleutels)))?.ubiquitousItemDownloadingStatus
            if let status, status != .current {
                try? fm.startDownloadingUbiquitousItem(at: url)
                uit.downloadAangevraagd = true
                continue
            }
            // Een kapotte rij wordt overgeslagen, niet het hele bestand.
            guard let data = leesGecoordineerd(url),
                  let backup = try? BackupCodec.decodeer(data, streng: false) else { continue }
            uit.backups.append(backup)
        }
        return uit
    }

    private static func leesGecoordineerd(_ url: URL) -> Data? {
        var fout: NSError?
        var data: Data?
        NSFileCoordinator(filePresenter: nil).coordinate(readingItemAt: url, options: [], error: &fout) { gelezen in
            data = try? Data(contentsOf: gelezen)
        }
        return fout == nil ? data : nil
    }

    static func schrijf(_ data: Data, naar url: URL) throws {
        var coordinatieFout: NSError?
        var schrijfFout: Error?
        NSFileCoordinator(filePresenter: nil).coordinate(writingItemAt: url, options: .forReplacing,
                                                         error: &coordinatieFout) { doel in
            do {
                try data.write(to: doel, options: .atomic)
            } catch {
                schrijfFout = error
            }
        }
        if let coordinatieFout { throw coordinatieFout }
        if let schrijfFout { throw schrijfFout }
    }
}
