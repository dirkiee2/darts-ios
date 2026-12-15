import AVFoundation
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
    @ObservationIgnored private let voorkeuren: Voorkeuren
    @ObservationIgnored private let herkenner = SFSpeechRecognizer(locale: Locale(identifier: "nl-NL"))
    @ObservationIgnored private let engine = AVAudioEngine()
    @ObservationIgnored private let doel = BufferDoel()
    @ObservationIgnored private var taak: SFSpeechRecognitionTask?
    @ObservationIgnored private var request: SFSpeechAudioBufferRecognitionRequest?
    @ObservationIgnored private var stilteTaak: Task<Void, Never>?
    @ObservationIgnored private var herstartTaak: Task<Void, Never>?
    @ObservationIgnored private var meldingTaak: Task<Void, Never>?
    @ObservationIgnored private var generatie = 0
    @ObservationIgnored private var draait = false
    @ObservationIgnored private var geblokkeerd = false
    @ObservationIgnored private var stemPraat = false
    @ObservationIgnored private var zichtbaar = false

    /// Hoe lang de herkende tekst stil moet blijven voordat de zin als af geldt.
    private let stilte: Duration = .milliseconds(800)

    init(proef: Bool = Proef.modus != nil, voorkeuren: Voorkeuren = Voorkeuren()) {
        self.proef = proef
        self.voorkeuren = voorkeuren
        if proef && UserDefaults.standard.bool(forKey: "dartsSpraak") {
            // Alleen voor schermafbeeldingen: toont "aan" zonder microfoon.
            aan = true
            luistert = true
        }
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
        guard herkenner != nil else { return weiger("Spraak werkt niet op deze iPhone") }
        guard await Self.vraagSpraakToestemming() else { return weiger("Geef de app toegang tot de microfoon in Instellingen") }
        guard await AVAudioApplication.requestRecordPermission() else { return weiger("Geef de app toegang tot de microfoon in Instellingen") }
        guard herkenner?.isAvailable == true else { return weiger("Spraak werkt niet op deze iPhone") }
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
        bijwerken()
    }

    func pauze() { geblokkeerd = true; bijwerken() }
    func hervat() { geblokkeerd = false; bijwerken() }

    /// Wordt doorgegeven als de stem begint of ophoudt met praten.
    func zetStemPraat(_ praat: Bool) {
        herstartTaak?.cancel()
        if praat {
            stemPraat = true
            bijwerken()
            return
        }
        herstartTaak = Task { [weak self] in
            do { try await Task.sleep(for: .milliseconds(300)) } catch { return }
            self?.stemPraat = false
            self?.bijwerken()
        }
    }

    private func weiger(_ tekst: String) {
        aan = false
        voorkeuren.spraak = false
        eind()
        toonMelding(tekst)
    }

    private func toonMelding(_ nieuw: String) {
        melding = nieuw
        meldingTaak?.cancel()
        meldingTaak = Task { [weak self] in
            do { try await Task.sleep(for: .seconds(4)) } catch { return }
            self?.melding = nil
        }
    }

    /// Luisteren als het aan staat, het scherm in beeld is, niets openstaat en de stem zwijgt.
    private func bijwerken() {
        if proef { return }
        if aan && zichtbaar && !geblokkeerd && !stemPraat {
            begin()
        } else {
            // Praat de stem, dan houden we de audio-sessie vast: hij heeft hem net nodig.
            eind(sessieSluiten: !stemPraat)
        }
    }

    // MARK: Microfoon en herkenning

    private func begin() {
        guard !draait, let herkenner else { return }
        let sessie = AVAudioSession.sharedInstance()
        do {
            try sessie.setCategory(.playAndRecord, mode: .default,
                                   options: [.defaultToSpeaker, .allowBluetoothA2DP, .duckOthers])
            try sessie.setActive(true)
        } catch {
            return weiger("Spraak werkt niet op deze iPhone")
        }
        let invoer = engine.inputNode
        let formaat = invoer.outputFormat(forBus: 0)
        guard formaat.sampleRate > 0 else { return weiger("Spraak werkt niet op deze iPhone") }
        Self.zetTap(invoer, formaat: formaat, doel: doel)
        engine.prepare()
        do {
            try engine.start()
        } catch {
            invoer.removeTap(onBus: 0)
            return weiger("Spraak werkt niet op deze iPhone")
        }
        stem?.deeltSessie = true
        draait = true
        luistert = true
        nieuweHerkenning(herkenner)
    }

    private func eind(sessieSluiten: Bool = true) {
        stilteTaak?.cancel()
        herstartTaak?.cancel()
        guard draait else {
            luistert = false
            tekst = ""
            if sessieSluiten { stem?.deeltSessie = false }
            return
        }
        draait = false
        luistert = false
        tekst = ""
        generatie += 1
        taak?.cancel()
        taak = nil
        request?.endAudio()
        request = nil
        doel.zet(nil)
        engine.inputNode.removeTap(onBus: 0)
        engine.stop()
        guard sessieSluiten else { return }
        stem?.deeltSessie = false
        // De stem zet de sessie zelf weer goed bij zijn volgende zin.
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    /// Een nieuwe herkenning; de microfoon blijft gewoon doorlopen.
    private func nieuweHerkenning(_ herkenner: SFSpeechRecognizer) {
        taak?.cancel()
        request?.endAudio()
        generatie += 1
        let nieuw = SFSpeechAudioBufferRecognitionRequest()
        nieuw.shouldReportPartialResults = true
        if herkenner.supportsOnDeviceRecognition { nieuw.requiresOnDeviceRecognition = true }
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
        stilteTaak = Task { [weak self] in
            do { try await Task.sleep(for: self?.stilte ?? .milliseconds(800)) } catch { return }
            self?.rondAf(schoon)
        }
    }

    private func rondAf(_ zin: String) {
        stilteTaak?.cancel()
        let uitkomst = SpraakGetal.lees(zin)
        if let herkenner, draait { nieuweHerkenning(herkenner) }
        if let uitkomst { opdracht?(uitkomst) }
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
