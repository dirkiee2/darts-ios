import SwiftUI
import SwiftData
import UIKit

/// Schermvullend tijdens een Cricket-potje: bovenin het krijtbord, daaronder de invoer per pijl.
struct CricketScherm: View {
    @Environment(CricketModel.self) private var model
    @Environment(BordenModel.self) private var borden
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    @Environment(\.accessibilityReduceMotion) private var minderBeweging
    @State private var vraagStop = false
    /// "Later verder" is ingedrukt: Dartbot mag niet meer beginnen terwijl het scherm wegschuift.
    @State private var gaatWeg = false
    @State private var meldingTekst: String?
    @State private var bewaarMislukt = false

    var body: some View {
        NavigationStack {
            if let spel = model.spel {
                inhoud(spel)
            } else {
                Color.clear.dartsAchtergrond()
            }
        }
        .zonderStatusbalk()
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        .onAppear {
            UIApplication.shared.isIdleTimerDisabled = true
            model.hervatBot()
        }
        .onDisappear {
            UIApplication.shared.isIdleTimerDisabled = borden.rol == .leider
            model.pauzeBot()
        }
        .onChange(of: model.bezig) { _, bezig in
            if !bezig { dismiss() }
        }
    }

    private func inhoud(_ spel: CricketSpel) -> some View {
        let stand = spel.stand
        return VStack(spacing: 10) {
            CricketBord(spel: spel, stand: stand)
                .frame(maxHeight: .infinity)
            CricketPijlRegel(naam: spel.instellingen.spelers[stand.aanBeurt],
                             pijl: min(stand.pijlInBeurt + 1, 3), pijlen: stand.laatsteBeurt,
                             botDenkt: model.botDenkt, botBeurt: model.botBeurt)
            CricketInvoer(keer: model.keer, kiesKeer: { model.keer = $0 }, gooi: { model.gooi($0) })
                .disabled(model.botDenkt)
                .opacity(model.botDenkt ? 0.4 : 1)
        }
        .animation(.easeOut(duration: 0.2), value: model.botDenkt)
        .padding(.horizontal)
        .padding(.bottom, 8)
        .dartsAchtergrond()
        .navigationTitle(titel(spel, stand))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { werkbalk(spel) }
        .zonderStatusbalk()
        .onChange(of: vraagStop) { _, open in
            // Terwijl de vraag openstaat wacht Dartbot, zodat er niets onder de vraag verandert.
            if open { model.pauzeBot() } else if !gaatWeg { model.hervatBot() }
        }
        .confirmationDialog("Potje stoppen?", isPresented: $vraagStop, titleVisibility: .visible) {
            Button("Later verder") {
                gaatWeg = true
                dismiss()
            }
            Button("Potje beëindigen", role: .destructive) { model.stop() }
            Button("Annuleer", role: .cancel) {}
        } message: {
            Text("Bij later verder kun je het potje op het beginscherm weer oppakken.")
        }
        .sheet(isPresented: Binding(get: { stand.winnaar != nil }, set: { _ in })) {
            CricketEindeScherm(spel: spel, revanche: revanche, klaar: klaar, terug: { model.ongedaan() })
                .bewaarMislukt($bewaarMislukt)
                .zachtInvloeien()
                .interactiveDismissDisabled()
        }
        .overlay(alignment: .top) { legmelding }
        .sensoryFeedback(.error, trigger: model.fouten)
        .sensoryFeedback(.success, trigger: model.successen)
        .sensoryFeedback(.selection, trigger: model.eigenPijlen)
        .onChange(of: model.meldingen) { _, _ in toonMelding(spel) }
        .onChange(of: spel.pijlen.count) { oud, nieuw in
            // Een pijl teruggedraaid: de melding over de gewonnen leg klopt niet meer.
            if nieuw < oud { withAnimation { meldingTekst = nil } }
        }
    }

    @ToolbarContentBuilder private func werkbalk(_ spel: CricketSpel) -> some ToolbarContent {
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
            Button(spel.instellingen.dartbot == nil ? "Laatste pijl terugdraaien" : "Jouw laatste pijl terugdraaien",
                   systemImage: "arrow.uturn.backward") { model.ongedaan() }
                .disabled(!model.kanOngedaan)
                .accessibilityIdentifier("ongedaan")
        }
    }

    private func titel(_ spel: CricketSpel, _ stand: CricketStand) -> String {
        if stand.winnaar != nil { return "Afgelopen" }
        if spel.instellingen.legs > 1 { return "Cricket · Leg \(stand.legNummer + 1)" }
        return "Cricket"
    }

    // MARK: Einde

    /// Revanche: de uitslag bewaren en opnieuw beginnen. Een tweede tik tijdens het wegschuiven doet niets meer.
    private func revanche() {
        guard let spel = model.spel, spel.stand.winnaar != nil, bewaarUitslag(spel) else { return }
        model.revanche()
    }

    /// Klaar: de uitslag bewaren en het potje sluiten (ook maar één keer).
    private func klaar() {
        guard let spel = model.spel, spel.stand.winnaar != nil, bewaarUitslag(spel) else { return }
        model.stop()
    }

    /// Lukt bewaren niet, dan blijft het potje open en komt de melding.
    private func bewaarUitslag(_ spel: CricketSpel) -> Bool {
        guard let u = Uitslag.van(spel) else { return true }
        let gelukt = Bewaren.voer(context, bijFout: .terugdraaien) { context.insert(u) }
        if !gelukt { bewaarMislukt = true }
        return gelukt
    }

    // MARK: Melding

    @ViewBuilder private var legmelding: some View {
        if let meldingTekst {
            Label(meldingTekst, systemImage: "checkmark.circle.fill")
                .foregroundStyle(Color.accentColor)
                .font(.headline)
                .padding(.horizontal, 20)
                .padding(.vertical, 12)
                .glassEffect(.regular, in: .capsule)
                .padding(.top, 8)
                .allowsHitTesting(false)
                .transition(minderBeweging ? .opacity : .move(edge: .top).combined(with: .opacity))
        }
    }

    private func toonMelding(_ spel: CricketSpel) {
        guard case .legGewonnen(let i) = model.melding, spel.instellingen.spelers.indices.contains(i) else { return }
        let tekst = "\(spel.instellingen.spelers[i]) wint de leg"
        withAnimation(minderBeweging ? .easeOut : .spring(duration: 0.35)) { meldingTekst = tekst }
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(2))
            if meldingTekst == tekst { withAnimation { meldingTekst = nil } }
        }
    }
}

// MARK: Pijlregel

/// "Jan · pijl 2 van 3" links, de pijlen van deze beurt rechts ("T20 · 19 · –").
struct CricketPijlRegel: View {
    let naam: String
    /// 1 tot 3 (na de beslissende pijl kan het 3 zijn).
    let pijl: Int
    let pijlen: [CricketPijl]
    /// Dartbot gooit: dan staat er "Dartbot gooit…" met een klein voortgangsteken.
    var botDenkt = false
    /// De pijlen van Dartbots laatste beurt, kort in beeld zodra Jan weer aan de beurt is.
    var botBeurt: [CricketPijl]?

    var body: some View {
        HStack(spacing: 8) {
            if botDenkt {
                botTekst
            } else {
                spelerTekst
            }
            Spacer(minLength: 8)
            if let botTekst = botBeurtTekst {
                Text(botTekst)
                    .font(.subheadline.weight(.semibold))
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .accessibilityIdentifier("cricketBotBeurt")
            } else {
                Text(pijlenTekst)
                    .font(.headline)
                    .monospacedDigit()
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .accessibilityIdentifier("cricketPijlen")
            }
        }
        .padding(.horizontal, 4)
    }

    @ViewBuilder private var spelerTekst: some View {
        Text(naam)
            .font(.subheadline.weight(.bold))
            .foregroundStyle(Color.accentColor)
            .lineLimit(1)
            .accessibilityIdentifier("cricketAanBeurt")
        Text("· pijl \(pijl) van 3")
            .font(.subheadline.weight(.semibold))
            .lineLimit(1)
            .fixedSize()
    }

    @ViewBuilder private var botTekst: some View {
        ProgressView().controlSize(.small)
        Text("Dartbot gooit…")
            .font(.subheadline.weight(.bold))
            .foregroundStyle(.secondary)
            .lineLimit(1)
            .accessibilityIdentifier("cricketAanBeurt")
    }

    /// "Dartbot: T20 · 19 · mis", alleen terwijl jij nog niet gegooid hebt.
    private var botBeurtTekst: String? {
        guard !botDenkt, pijl == 1, pijlen.isEmpty, let botBeurt, !botBeurt.isEmpty else { return nil }
        return "Dartbot: " + botBeurt.map(Opmaak.cricketPijl).joined(separator: " · ")
    }

    private var pijlenTekst: String {
        let delen = (0..<3).map { k in k < pijlen.count ? Opmaak.cricketPijl(pijlen[k]) : "–" }
        return delen.joined(separator: " · ")
    }
}

// MARK: Invoer

/// Enkel, dubbel of treble, en daaronder een raster van grote knoppen (minstens 64 pt hoog).
struct CricketInvoer: View {
    let keer: Int
    let kiesKeer: (Int) -> Void
    let gooi: (Int?) -> Void

    static let knopHoogte: CGFloat = 72
    private struct Keuze: Identifiable {
        let keer: Int
        let titel: String
        var id: Int { keer }
    }

    private static let keuzes = [Keuze(keer: 1, titel: "Enkel"), Keuze(keer: 2, titel: "Dubbel"),
                                 Keuze(keer: 3, titel: "Treble")]

    var body: some View {
        VStack(spacing: 10) {
            keerKiezer
            VStack(spacing: 8) {
                HStack(spacing: 8) { ForEach([20, 19, 18, 17], id: \.self) { knop($0) } }
                HStack(spacing: 8) {
                    knop(16)
                    knop(15)
                    bullKnop
                    misKnop
                }
            }
        }
    }

    // MARK: Enkel / Dubbel / Treble

    private var keerKiezer: some View {
        HStack(spacing: 4) {
            ForEach(Self.keuzes) { keuze in
                keerKnop(keuze.keer, keuze.titel)
            }
        }
        .padding(4)
        .background(Color.kaart, in: RoundedRectangle(cornerRadius: KaartHoek.binnen + 2, style: .continuous))
    }

    private func keerKnop(_ waarde: Int, _ titel: String) -> some View {
        let gekozen = keer == waarde
        return Button { kiesKeer(waarde) } label: {
            Text(titel)
                .font(.headline)
                .lineLimit(1)
                .foregroundStyle(gekozen ? Color.white : Color.primary)
                .frame(maxWidth: .infinity, minHeight: 48)
                .background(gekozen ? Color.knopGroen : Color.clear,
                            in: RoundedRectangle(cornerRadius: KaartHoek.binnen - 2, style: .continuous))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("cricketKeer-\(titel)")
        .accessibilityAddTraits(gekozen ? .isSelected : [])
    }

    // MARK: Doelknoppen

    private func knop(_ doel: Int) -> some View {
        Button { gooi(doel) } label: {
            Text(voorvoegsel + "\(doel)")
                .font(.system(size: 32, weight: .bold, design: .rounded))
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .foregroundStyle(.primary)
                .frame(maxWidth: .infinity, minHeight: Self.knopHoogte, maxHeight: Self.knopHoogte)
                .background(Color.kaart, in: RoundedRectangle(cornerRadius: KaartHoek.binnen, style: .continuous))
        }
        .buttonStyle(DrukStijl())
        .accessibilityIdentifier("cricketKnop-\(doel)")
        .accessibilityLabel("\(keerNaam) \(doel)")
    }

    private var bullKnop: some View {
        Button { gooi(25) } label: {
            Text(keer == 2 ? "D-Bull" : "Bull")
                .font(.system(size: 30, weight: .bold, design: .rounded))
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .foregroundStyle(.primary)
                .frame(maxWidth: .infinity, minHeight: Self.knopHoogte, maxHeight: Self.knopHoogte)
                .background(Color.kaart, in: RoundedRectangle(cornerRadius: KaartHoek.binnen, style: .continuous))
        }
        .buttonStyle(DrukStijl())
        .disabled(keer == 3)
        .opacity(keer == 3 ? 0.35 : 1)
        .accessibilityIdentifier("cricketKnop-Bull")
        .accessibilityLabel(keer == 2 ? "Dubbel bull" : "Bull")
    }

    private var misKnop: some View {
        Button { gooi(nil) } label: {
            Text("Mis")
                .font(.system(size: 26, weight: .bold, design: .rounded))
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, minHeight: Self.knopHoogte, maxHeight: Self.knopHoogte)
                .background(Color.vlak, in: RoundedRectangle(cornerRadius: KaartHoek.binnen, style: .continuous))
        }
        .buttonStyle(DrukStijl())
        .accessibilityIdentifier("cricketKnop-Mis")
        .accessibilityLabel("Mis")
    }

    private var voorvoegsel: String {
        keer == 3 ? "T" : (keer == 2 ? "D" : "")
    }

    private var keerNaam: String {
        keer == 3 ? "Treble" : (keer == 2 ? "Dubbel" : "Enkel")
    }
}
