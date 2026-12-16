import SwiftUI
import UIKit

/// Maakt van een vaste weergave één plaatje (op de main actor, drie keer zo scherp).
enum DeelPlaatje {
    @MainActor
    static func maak<V: View>(_ inhoud: V) -> Image? {
        let renderer = ImageRenderer(content: inhoud)
        renderer.scale = 3
        guard let beeld = renderer.uiImage else { return nil }
        return Image(uiImage: beeld)
    }
}

/// De deelknop "Deel uitslag": een deel-icoon voor in de werkbalk van een eindscherm. Het plaatje wordt één keer
/// gemaakt bij verschijnen; tot het klaar is staat er een uitgeschakelde knop.
struct DeelKnop<Plaatje: View>: View {
    let plaatje: Plaatje
    @State private var beeld: Image?

    var body: some View {
        knop
            .accessibilityLabel("Deel uitslag")
            .accessibilityIdentifier("deelUitslag")
            .task {
                guard beeld == nil else { return }
                // Even wachten, zodat het scherm eerst rustig opent.
                try? await Task.sleep(for: .milliseconds(350))
                beeld = DeelPlaatje.maak(plaatje)
            }
    }

    /// Altijd dezelfde `ShareLink`: tot het plaatje klaar is uitgeschakeld, zodat de knop niet verspringt.
    private var knop: some View {
        let item = beeld ?? Image(systemName: "square.and.arrow.up")
        return ShareLink(item: item, preview: SharePreview("Uitslag", image: item)) { label }
            .disabled(beeld == nil)
    }

    private var label: some View {
        Label("Deel uitslag", systemImage: "square.and.arrow.up")
            .labelStyle(.iconOnly)
    }
}

/// Vaste omlijsting van het plaatje: 390 pt breed, altijd lichte stand en gewone tekstgrootte.
struct DeelKader<Inhoud: View>: View {
    let titel: String
    let onderkop: String?
    let inhoud: Inhoud

    init(titel: String, onderkop: String? = nil, @ViewBuilder inhoud: () -> Inhoud) {
        self.titel = titel
        self.onderkop = onderkop
        self.inhoud = inhoud()
    }

    var body: some View {
        VStack(spacing: 16) {
            HStack {
                Text("Darts").font(.footnote.weight(.semibold))
                Spacer()
                Text(Opmaak.datum(Date())).font(.footnote)
            }
            .foregroundStyle(.secondary)
            Image(systemName: "trophy.fill")
                .font(.system(size: 56))
                .foregroundStyle(Color.goud)
            Text(titel)
                .font(.largeTitle.bold())
                .multilineTextAlignment(.center)
            kop
            inhoud
        }
        .padding(20)
        .frame(width: 390)
        .fixedSize(horizontal: false, vertical: true)
        .background(Color(UIColor.systemGroupedBackground))
        .environment(\.colorScheme, .light)
        .dynamicTypeSize(.large)
    }

    @ViewBuilder private var kop: some View {
        if let onderkop {
            Text(onderkop)
                .font(.title3)
                .monospacedDigit()
                .foregroundStyle(.secondary)
        }
    }
}

/// Plaatje van een X01- of Cricket-potje.
struct DeelPotje: View {
    let titel: String
    let stand: String?
    let namen: [String]
    let rijen: [CijferRij]

    var body: some View {
        DeelKader(titel: titel, onderkop: stand) {
            CijferKaart(namen: namen, rijen: rijen)
        }
    }
}

/// Plaatje van een afgelopen toernooi.
struct DeelToernooi: View {
    let titel: String
    let onderkop: String
    let namen: [String]
    let volgorde: [Int]
    let punten: Hoogtepunten

    var body: some View {
        DeelKader(titel: titel, onderkop: onderkop) {
            EindstandKaart(namen: namen, volgorde: volgorde)
            HoogtepuntenKaart(punten: punten)
        }
    }
}
