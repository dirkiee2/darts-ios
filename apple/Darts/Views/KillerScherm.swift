import SwiftUI
import UIKit

/// Schermvullend tijdens een Killer-potje: de spelerkaarten zijn de knoppen ("dubbel van deze speler geraakt"),
/// daaronder de beurt en een brede knop Mis.
struct KillerScherm: View {
    @Environment(KillerModel.self) private var model
    @Environment(BordenModel.self) private var borden
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var minderBeweging

    @State private var vraagStop = false
    @State private var meldingTekst: String?
    @State private var meldingSymbool = "scope"

    var body: some View {
        NavigationStack {
            if let spel = model.spel {
                inhoud(spel)
            } else {
                Color.clear.dartsAchtergrond()
            }
        }
        .zonderStatusbalk()
        .onAppear { UIApplication.shared.isIdleTimerDisabled = true }
        .onDisappear { UIApplication.shared.isIdleTimerDisabled = borden.rol == .leider }
        .onChange(of: model.bezig) { _, bezig in
            if !bezig { dismiss() }
        }
    }

    private func inhoud(_ spel: KillerSpel) -> some View {
        let stand = spel.stand
        return GeometryReader { ruimte in
            bediening(spel, stand, hoogte: ruimte.size.height)
        }
        .padding(.horizontal)
        .padding(.bottom, 8)
        .dartsAchtergrond()
        .navigationTitle(stand.winnaar == nil ? "Killer" : "Afgelopen")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { werkbalk(spel) }
        .zonderStatusbalk()
        .confirmationDialog("Potje stoppen?", isPresented: $vraagStop, titleVisibility: .visible) {
            Button("Later verder") { dismiss() }
            Button("Potje beëindigen", role: .destructive) { model.stop() }
            Button("Annuleer", role: .cancel) {}
        } message: {
            Text("Bij later verder kun je het potje op het beginscherm weer oppakken.")
        }
        .sheet(isPresented: Binding(get: { stand.winnaar != nil }, set: { _ in })) {
            KillerEindeScherm(spel: spel, revanche: revanche, klaar: klaar, terug: { model.ongedaan() })
                .zachtInvloeien()
                .interactiveDismissDisabled()
        }
        .overlay(alignment: .top) { melding }
        .sensoryFeedback(.error, trigger: model.fouten)
        .sensoryFeedback(.success, trigger: model.meldingen)
        .sensoryFeedback(trigger: spel.pijlen.count) { oud, nieuw in
            // Eén tik per pijl: bij killer, leven kwijt, uit of winst geeft de eigen terugmelding al een tik.
            if nieuw < oud { return nil }
            switch stand.laatste {
            case .killer, .levenKwijt, .uit, .gewonnen: return nil
            default: return SensoryFeedback.selection
            }
        }
        .sensoryFeedback(.warning, trigger: stand.levens.reduce(0, +)) { oud, nieuw in nieuw < oud }
        .onChange(of: model.meldingen) { _, _ in toonMelding(spel) }
        .onChange(of: spel.pijlen.count) { oud, nieuw in
            // Een pijl teruggedraaid: de melding klopt niet meer.
            if nieuw < oud { withAnimation { meldingTekst = nil } }
        }
    }

    @ToolbarContentBuilder private func werkbalk(_ spel: KillerSpel) -> some ToolbarContent {
        ToolbarItem(placement: .topBarLeading) {
            Button("Stop", systemImage: "xmark") { vraagStop = true }
                .accessibilityIdentifier("stop")
        }
        ToolbarItem(placement: .topBarTrailing) {
            Button(model.stemAan ? "Stem aan" : "Stem uit",
                   systemImage: model.stemAan ? "speaker.wave.2.fill" : "speaker.slash.fill") {
                model.zetStem(!model.stemAan)
            }
            .accessibilityIdentifier("stem")
        }
        ToolbarItem(placement: .vastRechts) {
            Button("Laatste pijl terugdraaien", systemImage: "arrow.uturn.backward") { model.ongedaan() }
                .disabled(spel.pijlen.isEmpty)
                .accessibilityIdentifier("ongedaan")
        }
    }

    // MARK: Indeling

    private static let beurtHoogte: CGFloat = 40
    private static let misHoogte: CGFloat = 68
    private static let tussenruimte: CGFloat = 10
    private static let kaartRuimte: CGFloat = 8

    /// Kaarthoogte zodat alle rijen, de beurtregel en de Mis-knop zonder scrollen op het scherm passen.
    private func kaarthoogte(rijen: Int, hoogte: CGFloat) -> CGFloat {
        let vast = Self.beurtHoogte + Self.misHoogte + 2 * Self.tussenruimte
        let voorKaarten = hoogte - vast - Self.kaartRuimte * CGFloat(rijen - 1)
        return min(150, max(64, voorKaarten / CGFloat(rijen)))
    }

    private func bediening(_ spel: KillerSpel, _ stand: KillerStand, hoogte: CGFloat) -> some View {
        let aantal = spel.instellingen.spelers.count
        let rijen = (aantal + 1) / 2
        let h = kaarthoogte(rijen: rijen, hoogte: hoogte)
        return VStack(spacing: Self.tussenruimte) {
            kaartenRaster(spel, stand, rijen: rijen, hoogte: h)
            beurtRegel(spel, stand)
            misKnop
            Spacer(minLength: 0)
        }
    }

    private func kaartenRaster(_ spel: KillerSpel, _ stand: KillerStand, rijen: Int, hoogte: CGFloat) -> some View {
        let aantal = spel.instellingen.spelers.count
        return VStack(spacing: Self.kaartRuimte) {
            ForEach(0..<rijen, id: \.self) { rij in
                HStack(spacing: Self.kaartRuimte) {
                    ForEach(rij * 2..<min(rij * 2 + 2, aantal), id: \.self) { i in
                        kaart(spel, stand, i, hoogte: hoogte)
                    }
                    if rij * 2 + 1 >= aantal {
                        // Bij een oneven aantal houdt de laatste kaart de breedte van een halve rij.
                        Color.clear.frame(maxWidth: .infinity)
                    }
                }
            }
        }
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
    }

    private func kaart(_ spel: KillerSpel, _ stand: KillerStand, _ i: Int, hoogte: CGFloat) -> some View {
        KillerKaart(naam: spel.instellingen.spelers[i],
                    nummer: spel.instellingen.nummers[i],
                    levens: stand.levens[i],
                    maxLevens: spel.instellingen.levens,
                    killer: stand.killer[i],
                    aanBeurt: stand.aanBeurt == i && stand.winnaar == nil,
                    hoogte: hoogte) { model.gooi(i) }
            .accessibilityIdentifier("killerKaart\(i)")
    }

    // MARK: Beurt en Mis

    private func beurtRegel(_ spel: KillerSpel, _ stand: KillerStand) -> some View {
        let naam = spel.instellingen.spelers[stand.aanBeurt]
        let pijl = min(stand.pijlInBeurt + 1, 3)
        return HStack(spacing: 8) {
            Text(naam)
                .font(.subheadline.weight(.bold))
                .foregroundStyle(Color.accentColor)
                .lineLimit(1)
            Text("· pijl \(pijl) van 3")
                .font(.subheadline.weight(.semibold))
                .lineLimit(1)
                .fixedSize()
            Spacer(minLength: 8)
            Text(pijlenTekst(spel, stand))
                .font(.headline)
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .accessibilityIdentifier("killerPijlen")
        }
        .padding(.horizontal, 4)
        .frame(height: Self.beurtHoogte)
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
    }

    /// "D17 · Mis · –": wat er in deze beurt is gegooid, en een streepje voor wat nog komt.
    private func pijlenTekst(_ spel: KillerSpel, _ stand: KillerStand) -> String {
        let delen = (0..<3).map { k -> String in
            guard k < stand.beurt.count else { return "–" }
            guard let doel = stand.beurt[k] else { return "Mis" }
            return "D\(spel.instellingen.nummers[doel])"
        }
        return delen.joined(separator: " · ")
    }

    private var misKnop: some View {
        Button { model.gooi(nil) } label: {
            Text("Mis")
                .font(.system(size: 26, weight: .bold, design: .rounded))
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, minHeight: Self.misHoogte, maxHeight: Self.misHoogte)
                .background(Color.vlak, in: RoundedRectangle(cornerRadius: KaartHoek.binnen, style: .continuous))
                .contentShape(Rectangle())
        }
        .buttonStyle(DrukStijl())
        .accessibilityIdentifier("killerMis")
        .accessibilityLabel("Mis")
    }

    // MARK: Einde

    /// Een tweede tik tijdens het wegschuiven doet niets meer.
    private func revanche() {
        guard let spel = model.spel, spel.stand.winnaar != nil else { return }
        model.revanche()
    }

    private func klaar() {
        guard let spel = model.spel, spel.stand.winnaar != nil else { return }
        model.stop()
    }

    // MARK: Melding

    @ViewBuilder private var melding: some View {
        if let meldingTekst {
            Label(meldingTekst, systemImage: meldingSymbool)
                .foregroundStyle(Color.accentColor)
                .font(.headline)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .padding(.horizontal, 20)
                .padding(.vertical, 12)
                .glassEffect(.regular, in: .capsule)
                .padding(.top, 8)
                .allowsHitTesting(false)
                .transition(minderBeweging ? .opacity : .move(edge: .top).combined(with: .opacity))
        }
    }

    private func toonMelding(_ spel: KillerSpel) {
        let namen = spel.instellingen.spelers
        guard let g = model.melding else { return }
        let symbool: String
        switch g {
        case .killer: symbool = "scope"
        case .uit: symbool = "xmark.circle.fill"
        default: return
        }
        guard let tekst = Omroep.killer(g, namen: namen) else { return }
        meldingSymbool = symbool
        withAnimation(minderBeweging ? .easeOut : .spring(duration: 0.35)) { meldingTekst = tekst }
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(2))
            if meldingTekst == tekst { withAnimation { meldingTekst = nil } }
        }
    }
}

// MARK: Spelerkaart

/// Eén speler: naam, het getal om te raken, levens en of hij killer is. De hele kaart is de knop.
struct KillerKaart: View {
    let naam: String
    let nummer: Int
    let levens: Int
    let maxLevens: Int
    let killer: Bool
    let aanBeurt: Bool
    let hoogte: CGFloat
    let actie: () -> Void

    private var uit: Bool { levens == 0 }
    private var vorm: RoundedRectangle { RoundedRectangle(cornerRadius: KaartHoek.buiten, style: .continuous) }
    private var kleur: Color { killer ? Color.red : Color.accentColor }

    var body: some View {
        Button(action: actie) {
            inhoud
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(spreektekst)
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .frame(maxWidth: .infinity, minHeight: hoogte, maxHeight: hoogte, alignment: .topLeading)
                .background(Color.kaart, in: vorm)
                .overlay { vorm.fill(Color.accentColor.opacity(aanBeurt ? 0.11 : 0)) }
                .overlay { vorm.strokeBorder(Color.accentColor, lineWidth: aanBeurt ? 2.5 : 0) }
                .contentShape(vorm)
                .opacity(uit ? 0.45 : 1)
        }
        .buttonStyle(DrukStijl())
        .tint(.primary)
        .disabled(uit)
        .accessibilityAddTraits(aanBeurt ? .isSelected : [])
        .accessibilityAction(named: "Dubbel \(nummer) van \(naam) geraakt") {
            if !uit { actie() }
        }
    }

    private var inhoud: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 6) {
                if aanBeurt {
                    Image(systemName: "play.fill")
                        .font(.caption2).foregroundStyle(Color.accentColor)
                        .accessibilityHidden(true)
                }
                Text(naam)
                    .font(.headline)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .strikethrough(uit)
                Spacer(minLength: 0)
                if uit {
                    Text("Uit").font(.caption.weight(.bold)).foregroundStyle(.secondary)
                } else if killer {
                    Label("Killer", systemImage: "scope")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(Color.red)
                        .lineLimit(1)
                }
            }
            Spacer(minLength: 0)
            Text("D\(nummer)")
                .font(.system(size: min(44, max(26, hoogte * 0.34)), weight: .bold, design: .rounded))
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .strikethrough(uit)
            Spacer(minLength: 0)
            bolletjes
        }
    }

    private var bolletjes: some View {
        HStack(spacing: 5) {
            ForEach(0..<maxLevens, id: \.self) { i in
                Image(systemName: i < levens ? "circle.fill" : "circle")
                    .font(.system(size: 14))
                    .foregroundStyle(uit ? Color.secondary : kleur)
            }
        }
    }

    private var spreektekst: String {
        let levenTekst = levens == 1 ? "1 leven" : "\(levens) levens"
        if uit { return "\(naam), dubbel \(nummer), uit" }
        return "\(naam), dubbel \(nummer), \(levenTekst)" + (killer ? ", killer" : "")
    }
}
