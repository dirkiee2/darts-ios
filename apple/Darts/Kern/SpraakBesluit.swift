import Foundation

/// Beslist wat er met een herkende opdracht gebeurt. Zonder SwiftUI, dus op Linux te testen.
enum SpraakBesluit {
    /// Een score gaat alleen de beurt in als de invoer niet per pijl gaat (`totaal`: Totaal of Alleen bij finish
    /// op een gewone beurt), terwijl niets anders wacht;
    /// "terug" alleen als er iets terug te draaien valt. `nil` = niets doen.
    static func uitvoer(_ opdracht: SpraakOpdracht, totaal: Bool, perPijl: Bool, botDenkt: Bool,
                        vraagOpen: Bool, kanOngedaan: Bool) -> SpraakOpdracht? {
        if botDenkt || vraagOpen { return nil }
        switch opdracht {
        case .score:
            return (totaal && !perPijl) ? opdracht : nil
        case .terug:
            return kanOngedaan ? opdracht : nil
        }
    }
}
