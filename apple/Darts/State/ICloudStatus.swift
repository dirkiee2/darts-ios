import Foundation

/// Wat het scherm Back-up en iCloud over iCloud vertelt. De echte waarde komt van `ICloudSync`.
enum ICloudStatus: Equatable {
    case uit
    case nietIngelogd
    case nietBereikbaar
    case bijgewerkt(Date)
    case bezig

    /// De regel onder de schakelaar; `nil` = geen regel.
    var tekst: String? {
        switch self {
        case .uit: return nil
        case .nietIngelogd: return "Log in bij iCloud en zet iCloud Drive aan in Instellingen om dit te gebruiken"
        case .nietBereikbaar: return "iCloud is nu niet bereikbaar"
        case .bijgewerkt(let d): return "Bijgewerkt om \(Opmaak.tijd(d))"
        case .bezig: return "Bezig met bijwerken…"
        }
    }
}
