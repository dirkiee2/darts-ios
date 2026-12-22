import SwiftUI

// Kleine verfijningen die alleen op iOS 27 bestaan. Op iOS 26 blijft alles zoals het was.

extension View {
    /// Schermvullende spelschermen: op iOS 27 zonder klok bovenin, zodat er meer ruimte is voor de kaarten.
    @ViewBuilder func zonderStatusbalk() -> some View {
        if #available(iOS 27.0, *) {
            self.toolbarVisibility(.hidden, for: .statusBar)
        } else {
            self
        }
    }

    /// Een ondertitel in de navigatiebalk, alleen als er een is (een lege ondertitel kan toch ruimte innemen).
    @ViewBuilder func metOndertitel(_ tekst: String?) -> some View {
        if let tekst {
            self.navigationSubtitle(tekst)
        } else {
            self
        }
    }

    /// Eindschermen die als blad komen: op iOS 27 zacht invloeien in plaats van schuiven.
    @ViewBuilder func zachtInvloeien() -> some View {
        if #available(iOS 27.0, *) {
            self.navigationTransition(.crossFade)
        } else {
            self
        }
    }
}

extension ToolbarItemPlacement {
    /// Vaste plek rechtsboven (voor de knop ongedaan): op iOS 27 vastgezet, anders gewoon rechtsboven.
    static var vastRechts: ToolbarItemPlacement {
        if #available(iOS 27.0, *) { return .topBarPinnedTrailing }
        return .topBarTrailing
    }
}
