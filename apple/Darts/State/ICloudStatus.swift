import Foundation

/// Wat het scherm Back-up en iCloud over iCloud vertelt. De echte waarde komt van `ICloudSync`.
enum ICloudStatus: Equatable {
    case uit
    case nietIngelogd
    case nietBereikbaar
    /// De eigen opslag liet zich niet lezen; aan iCloud ligt het dan niet.
    case nietGelezen
    case bijgewerkt(Date)
    case bezig

    /// De regel onder de schakelaar; `nil` = geen regel.
    var tekst: String? {
        switch self {
        case .uit: return nil
        case .nietIngelogd: return "Log in bij iCloud en zet iCloud Drive aan in Instellingen om dit te gebruiken"
        case .nietBereikbaar: return "iCloud is nu niet bereikbaar"
        case .nietGelezen: return "Je uitslagen konden nu niet worden gelezen"
        case .bijgewerkt(let d): return "Bijgewerkt om \(Opmaak.tijd(d))"
        case .bezig: return "Bezig met bijwerken…"
        }
    }

    /// Klein icoon voor de statusregel (SF Symbol).
    var icoon: String {
        switch self {
        case .uit: return "icloud.slash"
        case .nietIngelogd, .nietBereikbaar, .nietGelezen: return "exclamationmark.icloud"
        case .bijgewerkt: return "checkmark.icloud"
        case .bezig: return "arrow.triangle.2.circlepath.icloud"
        }
    }

    /// Of het goed staat (groen icoon); anders een rustig grijs icoon.
    var goed: Bool {
        if case .bijgewerkt = self { return true }
        return false
    }
}
