import AVFoundation
import Observation

/// Laat de iPhone-stem de score omroepen. Een nieuwe zin onderbreekt een lopende,
/// muziek op de achtergrond gaat zachter tijdens het praten.
@MainActor @Observable
final class Stem: NSObject, AVSpeechSynthesizerDelegate {
    var aan: Bool {
        didSet { if !aan { synthesizer.stopSpeaking(at: .immediate) } }
    }

    /// Praat de stem nu? De spraakinvoer luistert dan niet mee (anders hoort hij zichzelf).
    private(set) var praat = false
    /// Staat de spraakinvoer aan, dan beheert die de audio-sessie (afspelen én opnemen); de stem blijft er vanaf.
    var deeltSessie = false

    @ObservationIgnored private let synthesizer = AVSpeechSynthesizer()
    @ObservationIgnored private let stemKeuze = AVSpeechSynthesisVoice(language: "nl-NL")

    init(aan: Bool) {
        self.aan = aan
        super.init()
        synthesizer.delegate = self
    }

    func zeg(_ tekst: String) {
        guard aan, !tekst.isEmpty else { return }
        if synthesizer.isSpeaking { synthesizer.stopSpeaking(at: .immediate) }
        if !deeltSessie {
            let sessie = AVAudioSession.sharedInstance()
            try? sessie.setCategory(.playback, mode: .default, options: [.duckOthers, .mixWithOthers])
            try? sessie.setActive(true)
        }
        praat = true
        let zin = AVSpeechUtterance(string: tekst)
        zin.voice = stemKeuze
        synthesizer.speak(zin)
    }

    /// Stopt meteen wat er nog wordt uitgesproken (bij ongedaan maken en stoppen).
    func stil() {
        synthesizer.stopSpeaking(at: .immediate)
        praat = false
    }

    private func klaar() {
        // Na stopSpeaking komt er een didCancel voor de afgebroken zin; dan praat de nieuwe al.
        guard !synthesizer.isSpeaking else { return }
        praat = false
        guard !deeltSessie else { return }
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        Task { @MainActor in self.klaar() }
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
        Task { @MainActor in self.klaar() }
    }
}
