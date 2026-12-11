import Foundation
import Observation

/// Het lopende toernooi voor de schermen; na elke wijziging bewaard op het toestel.
@MainActor @Observable
final class ToernooiModel {
    static let sleutel = "darts.toernooi"

    private(set) var toernooi: Toernooi?

    @ObservationIgnored private let opslag: UserDefaults

    init(opslag: UserDefaults = .standard) {
        self.opslag = opslag
        if let data = opslag.data(forKey: ToernooiModel.sleutel) {
            toernooi = try? JSONDecoder().decode(Toernooi.self, from: data)
        }
    }

    /// Begint een nieuw toernooi; een bestaand toernooi wordt vervangen.
    func begin(_ t: Toernooi) {
        toernooi = t
        bewaar()
    }

    func stop() {
        toernooi = nil
        bewaar()
    }

    func verwerk(_ id: Int, _ spel: Spel) {
        guard var t = toernooi else { return }
        t.verwerk(id, spel)
        toernooi = t
        bewaar()
    }

    func heropen(_ id: Int) -> Spel? {
        guard var t = toernooi else { return nil }
        let spel = t.heropen(id)
        toernooi = t
        bewaar()
        return spel
    }

    private func bewaar() {
        if let toernooi, let data = try? JSONEncoder().encode(toernooi) {
            opslag.set(data, forKey: ToernooiModel.sleutel)
        } else {
            opslag.removeObject(forKey: ToernooiModel.sleutel)
        }
    }
}
