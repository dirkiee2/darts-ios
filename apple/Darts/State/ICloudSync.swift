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
    static let containerNaam = "iCloud.nl.dirkdarts.app"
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
        Task { await draai(lezen: true) }
    }

    func appActief() {
        guard actief, aan, context != nil else { return }
        Task { await draai(lezen: true) }
    }

    func appAchtergrond() {
        guard actief, aan, context != nil else { return }
        schrijfTaak?.cancel()
        schrijfTaak = nil
        #if canImport(UIKit)
        let taak = UIApplication.shared.beginBackgroundTask(expirationHandler: nil)
        Task {
            await draai(lezen: false)
            UIApplication.shared.endBackgroundTask(taak)
        }
        #else
        Task { await draai(lezen: false) }
        #endif
    }

    /// Er is iets bewaard: schrijf het eigen bestand over 3 seconden (meerdere keren achter elkaar telt als één).
    func gewijzigd() {
        guard actief, aan, context != nil else { return }
        schrijfTaak?.cancel()
        schrijfTaak = Task { [weak self] in
            try? await Task.sleep(for: .seconds(3))
            guard !Task.isCancelled, let self else { return }
            await self.draai(lezen: false)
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
            Task { await draai(lezen: true) }
        } else {
            schrijfTaak?.cancel()
            schrijfTaak = nil
            status = .uit
        }
    }

    /// Eén keer lezen en schrijven en wachten tot het klaar is (voor tests).
    func synchroniseerNu() async {
        guard actief, aan, context != nil else { return }
        await draai(lezen: true)
    }

    // MARK: - Werk

    /// Eén ronde tegelijk; een verzoek tijdens een ronde zorgt voor één ronde erna.
    private func draai(lezen: Bool) async {
        if bezig {
            wachtLezen = wachtLezen || lezen
            wachtSchrijven = true
            return
        }
        bezig = true
        var lees = lezen
        while true {
            await ronde(lezen: lees)
            guard aan, wachtLezen || wachtSchrijven else { break }
            lees = wachtLezen
            wachtLezen = false
            wachtSchrijven = false
        }
        bezig = false
    }

    private func ronde(lezen: Bool) async {
        guard let context else { return }
        if lezen { status = .bezig }
        let map = self.map
        let toestel = Gegevens.toestel(opslag)
        let eigenNaam = ICloudBestanden.bestandsnaam(toestel)

        let plek = await Task.detached { ICloudBestanden.zoekMap(map) }.value
        guard case .map(let url) = plek else {
            if case .fout(let s) = plek { status = s }
            return
        }

        if lezen {
            let anderen = await Task.detached { ICloudBestanden.leesAnderen(in: url, behalve: eigenNaam) }.value
            for daar in anderen {
                let hier = Gegevens.backup(context: context, opslag: opslag)
                let s = await Task.detached { Samenvoegen.sync(hier: hier, daar: daar) }.value
                guard Self.heeftWerk(s) else { continue }
                // Mislukt het toepassen, dan is er niets veranderd; dan gaat het met het volgende bestand verder.
                try? Gegevens.pasToe(s, context: context, opslag: opslag)
            }
        }

        let eigen = Gegevens.backup(context: context, opslag: opslag)
        let gelukt = await Task.detached { () -> Bool in
            do {
                let data = try BackupCodec.codeer(eigen)
                try ICloudBestanden.schrijf(data, naar: url.appendingPathComponent(eigenNaam))
                return true
            } catch {
                return false
            }
        }.value
        status = gelukt ? .bijgewerkt(.now) : .nietBereikbaar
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

    /// Alle `darts-*.json` van andere toestellen die al binnen zijn. Wat nog gedownload moet worden wordt
    /// aangevraagd en komt bij de volgende keer. Kapotte of vreemde bestanden worden overgeslagen.
    static func leesAnderen(in map: URL, behalve eigenNaam: String) -> [Backup] {
        let fm = FileManager.default
        let sleutels: [URLResourceKey] = [.ubiquitousItemDownloadingStatusKey]
        guard let namen = try? fm.contentsOfDirectory(at: map, includingPropertiesForKeys: sleutels, options: []) else {
            return []
        }
        var uit: [Backup] = []
        for url in namen.sorted(by: { $0.lastPathComponent < $1.lastPathComponent }) {
            var naam = url.lastPathComponent
            // Een bestand dat nog niet binnen is staat soms als ".naam.icloud".
            if naam.hasPrefix(".") && naam.hasSuffix(".icloud") {
                naam = String(naam.dropFirst().dropLast(".icloud".count))
                if naam.hasPrefix("darts-") && naam.hasSuffix(".json") {
                    try? fm.startDownloadingUbiquitousItem(at: map.appendingPathComponent(naam))
                }
                continue
            }
            guard naam.hasPrefix("darts-"), naam.hasSuffix(".json"), naam != eigenNaam else { continue }
            let status = (try? url.resourceValues(forKeys: Set(sleutels)))?.ubiquitousItemDownloadingStatus
            if let status, status != .current {
                try? fm.startDownloadingUbiquitousItem(at: url)
                continue
            }
            guard let data = leesGecoordineerd(url), let backup = try? BackupCodec.decodeer(data) else { continue }
            uit.append(backup)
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
