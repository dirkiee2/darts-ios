import Foundation

/// De tekst over de spelvorm van een potje, op één plek zodat kaart, eindscherm en uitslagenlijst hetzelfde zeggen.
/// "301 · eerst tot 1 leg", "501 double-in · eerst tot 3 legs", "Cricket · eerst tot 3 legs".
enum Spelvorm {
    /// "1 leg", "3 legs".
    static func legs(_ n: Int) -> String { n == 1 ? "1 leg" : "\(n) legs" }

    /// "1 set", "3 sets".
    static func sets(_ n: Int) -> String { n == 1 ? "1 set" : "\(n) sets" }

    /// `legsPerSet` is het aantal legs dat nodig is (per set); `sets` het aantal sets dat nodig is.
    static func x01(startScore: Int, doubleIn: Bool, sets: Int, legsPerSet: Int) -> String {
        let start = "\(startScore)" + (doubleIn ? " double-in" : "")
        return start + " · " + winnen(sets: sets, legsPerSet: legsPerSet)
    }

    static func cricket(legs: Int) -> String {
        "Cricket · eerst tot " + Self.legs(legs)
    }

    /// Bij een toernooi staat "best of N" voor het hele potje; hier "eerst tot (N + 1) / 2 legs".
    static func nodigVoorBestOf(_ bestOf: Int) -> String {
        "eerst tot " + legs((bestOf + 1) / 2)
    }

    private static func winnen(sets: Int, legsPerSet: Int) -> String {
        if sets > 1 { return "eerst tot " + Self.sets(sets) + " · per set eerst tot " + legs(legsPerSet) }
        return "eerst tot " + legs(legsPerSet)
    }
}
