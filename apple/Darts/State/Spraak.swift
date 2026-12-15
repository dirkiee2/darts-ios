import AVFoundation
import Combine
import Observation
import Speech

/// Geeft de opnamebuffers door aan de lopende herkenning. De audio-tap draait op een realtime-thread,
/// dus dit object is los van de hoofdthread en beschermt zijn enige veld met een slot.
private final class BufferDoel: @unchecked Sendable {
    private let slot = NSLock()
    private var request: SFSpeechAudioBufferRecognitionRequest?

    func zet(_ nieuw: SFSpeechAudioBufferRecognitionRequest?) {
        slot.lock()
        request = nieuw
        slot.unlock()
    }

    func voegToe(_ buffer: AVAudioPCMBuffer) {
        slot.lock()
        let huidig = request
        slot.unlock()
        huidig?.append(buffer)
    }
}

/// Luistert (op het toestel) naar de gezegde score. Zonder microfoon in proef- en testmodus.
@MainActor @Observable
final class Spraak {
    /// Staat spraakinvoer aan (onthouden in de voorkeuren).
    private(set) var aan = false
    /// Luistert de microfoon nu echt (niet tijdens pauze of als de stem praat).
    private(set) var luistert = false
    /// Wat er tot nu toe herkend is, voor de regel op het scherm.
    private(set) var tekst = ""
    /// Korte melding als spraak niet werkt of niet mag.
    private(set) var melding: String?

    /// Wordt aangeroepen met een herkende opdracht.
    @ObservationIgnored var opdracht: (@MainActor (SpraakOpdracht) -> Void)?
    /// De stem deelt de audio-sessie met ons zolang we luisteren.
    @ObservationIgnored weak var stem: Stem?

    @ObservationIgnored private let proef: Bool
    @ObservationIgnored private var voorkeurenOpslag: Voorkeuren?
    @ObservationIgnored private var herkennerOpslag: SFSpeechRecognizer?
    @ObservationIgnored private var engineOpslag: AVAudioEngine?
    @ObservationIgnored private let doel = BufferDoel()
    @ObservationIgnored private var taak: SFSpeechRecognitionTask?
    @ObservationIgnored private var request: SFSpeechAudioBufferRecognitionRequest?
    @ObservationIgnored private var stilteTaak: Task<Void, Never>?
    @ObservationIgnored private var herstartTaak: Task<Void, Never>?
    @ObservationIgnored private var stemTaak: Task<Void, Never>?
    @ObservationIgnored private var meldingTaak: Task<Void, Never>?
    @ObservationIgnored private var generatie = 0
    @ObservationIgnored private var draait = false
    @ObservationIgnored private var geblokkeerd = false
    @ObservationIgnored private var stemPraat = false
    @ObservationIgnored private var zichtbaar = false
    @ObservationIgnored private var actief = true
    @ObservationIgnored private var onderbroken = false
    /// Heeft deze Spraak de audio-sessie aangezet (en moet hij hem dus teruggeven)?
    @ObservationIgnored private var sessieVanMij = false

    /// Hoe lang de herkende tekst stil moet blijven voordat de zin als af geldt.
    private let stilte: Duration = .milliseconds(800)

    init(proef: Bool = Proef.modus != nil) {
        self.proef = proef
        if proef && UserDefaults.standard.bool(forKey: "dartsSpraak") {
            // Alleen voor schermafbeeldingen: toont "aan" zonder microfoon.
            aan = true
            luistert = true
        }
    }

    // De zware onderdelen pas maken als ze nodig zijn (het scherm bouwt dit object vaker dan het gebruikt wordt).
    private var voorkeuren: Voorkeuren {
        if let v = voorkeurenOpslag { return v }
        let nieuw = Voorkeuren()
        voorkeurenOpslag = nieuw
        return nieuw
    }

    private var herkenner: SFSpeechRecognizer? {
        if herkennerOpslag == nil { herkennerOpslag = SFSpeechRecognizer(locale: Locale(identifier: "nl-NL")) }
        return herkennerOpslag
    }

    private var engine: AVAudioEngine {
        if let e = engineOpslag { return e }
        let nieuw = AVAudioEngine()
        engineOpslag = nieuw
        return nieuw
    }

    // MARK: Aan en uit

    /// Zet luisteren aan of uit. Vraagt pas bij het aanzetten om toestemming.
    func zetAan(_ nieuw: Bool) async {
        if proef { return }
        guard nieuw else {
            aan = false
            voorkeuren.spraak = false
            eind()
            return
        }
        // Alleen herkenning op het toestel: audio gaat nooit naar een server.
        guard let herkenner, herkenner.supportsOnDeviceRecognition else {
            return weiger("Spraak werkt niet op deze iPhone zonder internet")
        }
        guard await Self.vraagSpraakToestemming() else {
            return weiger("Geef de app toegang tot spraakherkenning in Instellingen")
        }
        guard await AVAudioApplication.requestRecordPermission() else {
            return weiger("Geef de app toegang tot de microfoon in Instellingen")
        }
        guard herkenner.isAvailable else {
            // Tijdelijk (bijvoorbeeld de taal wordt nog geladen): de keuze blijft onthouden.
            toonMelding("Spraak is nu niet beschikbaar")
            return
        }
        aan = true
        voorkeuren.spraak = true
        bijwerken()
    }

    /// Bij het verschijnen van het spelscherm: weer luisteren als het eerder aan stond.
    func verschijn() async {
        zichtbaar = true
        if proef { return }
        if voorkeuren.spraak && !aan { await zetAan(true) } else { bijwerken() }
    }

    /// Bij het verdwijnen: stoppen met luisteren, de keuze blijft onthouden.
    func verdwijn() {
        zichtbaar = false
        eind(sessieSluiten: true)
    }

    func pauze() { geblokkeerd = true; bijwerken() }
    func hervat() { geblokkeerd = false; bijwerken() }

    /// De app is wel of niet meer actief (op de achtergrond luistert spraak niet).
    func zetActief(_ nieuw: Bool) { actief = nieuw; bijwerken() }

    /// Een telefoontje, Siri of wekker neemt de microfoon over, of geeft hem terug.
    func zetOnderbroken(_ nieuw: Bool) { onderbroken = nieuw; bijwerken() }

    /// De audio-route of de microfoon is veranderd (koptelefoon erin of eruit): opnieuw beginnen met het nieuwe formaat.
    func herstart() {
        guard draait else { return }
        eind(sessieSluiten: false)
        bijwerken()
    }

    /// Wordt doorgegeven als de stem begint of ophoudt met praten.
    func zetStemPraat(_ praat: Bool) {
        stemTaak?.cancel()
        if praat {
            stemPraat = true
            bijwerken()
            return
        }
        stemTaak = Task { [weak self] in
            do { try await Task.sleep(for: .milliseconds(300)) } catch { return }
            self?.stemPraat = false
            self?.bijwerken()
        }
    }

    /// Toestemming of ondersteuning ontbreekt: uit, ook voor de volgende keer.
    private func weiger(_ tekst: String) {
        aan = false
        voorkeuren.spraak = false
        eind()
        toonMelding(tekst)
    }

    /// Een tijdelijke storing (bijvoorbeeld tijdens een telefoontje): stoppen met luisteren, maar de keuze blijft.
    private func storing() {
        eind()
        toonMelding("Spraak werkt even niet")
    }

    private func toonMelding(_ nieuw: String) {
        melding = nieuw
        meldingTaak?.cancel()
        meldingTaak = Task { [weak self] in
            do { try await Task.sleep(for: .seconds(4)) } catch { return }
            self?.melding = nil
        }
    }

    private var stemPraatNu: Bool { stemPraat || stem?.praat == true }

    private var wilLuisteren: Bool { aan && zichtbaar && !geblokkeerd && actief && !onderbroken }

    /// Luisteren als het aan staat, het scherm in beeld is, niets openstaat en de stem zwijgt.
    private func bijwerken() {
        if proef { return }
        if wilLuisteren && !stemPraatNu {
            begin()
        } else {
            // Alleen als we na de stem weer gaan luisteren houden we de sessie vast; anders geven we hem terug.
            eind(sessieSluiten: !(wilLuisteren && stemPraatNu))
        }
    }

    // MARK: Microfoon en herkenning

    private func begin() {
        guard !draait, let herkenner else { return }
        guard herkenner.supportsOnDeviceRecognition else {
            return weiger("Spraak werkt niet op deze iPhone zonder internet")
        }
        let sessie = AVAudioSession.sharedInstance()
        do {
            try sessie.setCategory(.playAndRecord, mode: .default,
                                   options: [.defaultToSpeaker, .allowBluetoothA2DP, .duckOthers])
            try sessie.setActive(true)
        } catch {
            return storing()
        }
        sessieVanMij = true
        stem?.deeltSessie = true
        let invoer = engine.inputNode
        let formaat = invoer.outputFormat(forBus: 0)
        guard formaat.sampleRate > 0, formaat.channelCount > 0 else { return storing() }
        Self.zetTap(invoer, formaat: formaat, doel: doel)
        engine.prepare()
        do {
            try engine.start()
        } catch {
            invoer.removeTap(onBus: 0)
            return storing()
        }
        draait = true
        luistert = true
        nieuweHerkenning(herkenner)
    }

    private func eind(sessieSluiten: Bool = true) {
        stilteTaak?.cancel()
        herstartTaak?.cancel()
        luistert = false
        tekst = ""
        if draait {
            draait = false
            generatie += 1
            taak?.cancel()
            taak = nil
            request?.endAudio()
            request = nil
            doel.zet(nil)
            engine.inputNode.removeTap(onBus: 0)
            engine.stop()
        }
        guard sessieSluiten, sessieVanMij else { return }
        sessieVanMij = false
        stem?.deeltSessie = false
        // Praat de stem nog, dan zet Stem de sessie zelf uit zodra hij klaar is.
        if stem?.praat != true {
            try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        }
    }

    /// Een nieuwe herkenning; de microfoon blijft gewoon doorlopen.
    private func nieuweHerkenning(_ herkenner: SFSpeechRecognizer) {
        taak?.cancel()
        request?.endAudio()
        generatie += 1
        let nieuw = SFSpeechAudioBufferRecognitionRequest()
        nieuw.shouldReportPartialResults = true
        nieuw.requiresOnDeviceRecognition = true
        request = nieuw
        doel.zet(nieuw)
        tekst = ""
        let nummer = generatie
        taak = Self.startTaak(herkenner, nieuw, nummer) { [weak self] g, gehoord, klaar in
            Task { @MainActor in self?.ontvang(g, gehoord, klaar) }
        }
    }

    private func ontvang(_ nummer: Int, _ gehoord: String?, _ klaar: Bool) {
        guard draait, nummer == generatie, let herkenner else { return }
        let schoon = (gehoord ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        if klaar {
            stilteTaak?.cancel()
            if schoon.isEmpty {
                // Fout of lege zin: even wachten en opnieuw proberen.
                tekst = ""
                herstartTaak?.cancel()
                herstartTaak = Task { [weak self] in
                    do { try await Task.sleep(for: .milliseconds(500)) } catch { return }
                    guard let self, self.draait else { return }
                    self.nieuweHerkenning(herkenner)
                }
            } else {
                rondAf(schoon)
            }
            return
        }
        guard !schoon.isEmpty else { return }
        tekst = schoon
        stilteTaak?.cancel()
        let eigen = generatie
        stilteTaak = Task { [weak self] in
            do { try await Task.sleep(for: self?.stilte ?? .milliseconds(800)) } catch { return }
            guard let self, self.draait, eigen == self.generatie else { return }
            self.rondAf(schoon)
        }
    }

    private func rondAf(_ zin: String) {
        stilteTaak?.cancel()
        guard draait else { return }
        if let uitkomst = SpraakGetal.lees(zin) { opdracht?(uitkomst) }
        guard draait, let herkenner else { return }
        if stem?.praat == true {
            // De stem zegt nu de score: niet meeluisteren; zetStemPraat(false) hervat later.
            stemPraat = true
            eind(sessieSluiten: false)
        } else {
            nieuweHerkenning(herkenner)
        }
    }

    /// Onderbrekingen (telefoon, Siri): true als hij begint, false als hij voorbij is. De melding komt op een andere
    /// wachtrij binnen; het publiceren gebeurt hier nonisolated en de ontvanger krijgt alles op de hoofdwachtrij.
    nonisolated static func onderbrekingen() -> AnyPublisher<Bool, Never> {
        NotificationCenter.default.publisher(for: AVAudioSession.interruptionNotification)
            .map { melding -> Bool in
                guard let waarde = melding.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt else { return false }
                return AVAudioSession.InterruptionType(rawValue: waarde) == .began
            }
            .receive(on: DispatchQueue.main)
            .eraseToAnyPublisher()
    }

    /// De microfoon of audio-route is veranderd (bijvoorbeeld AirPods erin of eruit).
    nonisolated static func routeWissels() -> AnyPublisher<Void, Never> {
        NotificationCenter.default.publisher(for: .AVAudioEngineConfigurationChange)
            .map { _ in () }
            .receive(on: DispatchQueue.main)
            .eraseToAnyPublisher()
    }

    // MARK: Nonisolated hulpjes (callbacks komen van andere threads)

    /// De tap draait op een realtime-thread: hier geen toegang tot MainActor-staat, alleen de buffer doorgeven.
    nonisolated private static func zetTap(_ node: AVAudioInputNode, formaat: AVAudioFormat, doel: BufferDoel) {
        node.removeTap(onBus: 0)
        node.installTap(onBus: 0, bufferSize: 1024, format: formaat) { buffer, _ in
            doel.voegToe(buffer)
        }
    }

    /// De uitslag komt op een willekeurige wachtrij binnen; `uitkomst` is Sendable en springt zelf naar de hoofdthread.
    nonisolated private static func startTaak(_ herkenner: SFSpeechRecognizer,
                                              _ request: SFSpeechAudioBufferRecognitionRequest,
                                              _ nummer: Int,
                                              uitkomst: @escaping @Sendable (Int, String?, Bool) -> Void) -> SFSpeechRecognitionTask {
        herkenner.recognitionTask(with: request) { resultaat, fout in
            let gehoord = resultaat?.bestTranscription.formattedString
            let klaar = (resultaat?.isFinal ?? false) || fout != nil
            uitkomst(nummer, gehoord, klaar)
        }
    }

    nonisolated private static func vraagSpraakToestemming() async -> Bool {
        await withCheckedContinuation { vervolg in
            SFSpeechRecognizer.requestAuthorization { status in
                vervolg.resume(returning: status == .authorized)
            }
        }
    }
}
