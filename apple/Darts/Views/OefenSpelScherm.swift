import SwiftUI
import SwiftData
import UIKit

/// Schermvullend tijdens een oefening: bovenin het doel groot, onderin grote knoppen.
struct OefenSpelScherm: View {
    @Environment(SpelModel.self) private var spelModel
    @Environment(BordenModel.self) private var borden
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var minderBeweging
    @State private var model: OefenModel
    @State private var einde: OefenEinde?
    @State private var recordTik = 0
    @State private var vraagStop = false
    @State private var foutTekst: String?
    @State private var feestTekst: String?
    @State private var bewaarMislukt = false

    init(start: OefenStart) {
        _model = State(initialValue: OefenModel(soort: start.soort, naam: start.naam, bereik: start.bereik,
                                                eerder: start.eerder, spel: start.proef))
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 12) {
                OefenDoelKaart(model: model)
                invoer
            }
            .padding(.horizontal)
            .padding(.bottom, 8)
            .dartsAchtergrond()
            .navigationTitle(model.soort.naam)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { werkbalk }
            .zonderStatusbalk()
            .confirmationDialog("Oefening stoppen?", isPresented: $vraagStop, titleVisibility: .visible) {
                Button("Stoppen", role: .destructive) { dismiss() }
                Button("Doorgaan", role: .cancel) {}
            } message: {
                Text("Hij wordt niet bewaard.")
            }
            .sheet(item: $einde) { e in
                OefenEindeScherm(einde: e, opnieuw: nogEenKeer, klaar: rondAf, ongedaan: laatsteOngedaan)
                    .bewaarMislukt($bewaarMislukt)
                    .zachtInvloeien()
                    .interactiveDismissDisabled()
            }
            .overlay(alignment: .top) { feest }
            .sensoryFeedback(.error, trigger: model.fouten) { oud, nieuw in nieuw > oud }
            .sensoryFeedback(.success, trigger: model.shanghais) { oud, nieuw in nieuw > oud }
            .sensoryFeedback(.success, trigger: recordTik)
            .onChange(of: model.fouten) { oud, nieuw in if nieuw > oud { toonFout() } }
            .onChange(of: model.shanghais) { oud, nieuw in if nieuw > oud { toonFeest() } }
            .onChange(of: model.klaar) { _, klaar in if klaar { toonEinde() } }
            .task { await proefEinde() }
        }
        .zonderStatusbalk()
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        .onAppear { UIApplication.shared.isIdleTimerDisabled = true }
        .onDisappear { UIApplication.shared.isIdleTimerDisabled = borden.rol == .leider }
    }

    @ToolbarContentBuilder private var werkbalk: some ToolbarContent {
        ToolbarItem(placement: .topBarLeading) {
            Button("Stop", systemImage: "xmark") { vraagStop = true }
                .accessibilityIdentifier("stop")
        }
        ToolbarItem(placement: .topBarTrailing) {
            Button(spelModel.stemAan ? "Stem aan" : "Stem uit",
                   systemImage: spelModel.stemAan ? "speaker.wave.2.fill" : "speaker.slash.fill") {
                spelModel.zetStem(!spelModel.stemAan)
            }
            .accessibilityIdentifier("stem")
        }
        ToolbarItem(placement: .vastRechts) {
            Button(model.soort.terugdraaien, systemImage: "arrow.uturn.backward") { model.ongedaan() }
                .disabled(model.spel.aantalInvoeren == 0)
                .accessibilityIdentifier("ongedaan")
        }
    }

    // MARK: Einde

    private func toonEinde() {
        einde = model.einde
        if model.moetFeesten() {
            recordTik += 1
            spelModel.zeg("Nieuw record!")
        }
    }

    /// Een proefoefening die al af is (schermafbeelding): laat het resultaatvenster vanzelf zien.
    private func proefEinde() async {
        guard model.klaar else { return }
        try? await Task.sleep(for: .milliseconds(600))
        if einde == nil { toonEinde() }
    }

    /// Bewaart de score (één keer) en begint opnieuw met dezelfde naam.
    private func nogEenKeer() {
        // Een tweede tik tijdens het wegschuiven van het venster mag geen nieuw spel starten.
        guard einde != nil, model.klaar else { return }
        guard bewaard() else { return }
        einde = nil
        model = model.opnieuw()
        foutTekst = nil
    }

    private func rondAf() {
        // Een tik tijdens het wegschuiven (na terugdraaien of "Nog een keer") doet niets.
        guard einde != nil, model.klaar, bewaard() else { return }
        dismiss()
    }

    /// Bewaart de score als dat nog niet gebeurd is; lukt het niet, dan komt de melding.
    private func bewaard() -> Bool {
        model.bewaar(in: context)
        if !model.opgeslagen { bewaarMislukt = true }
        return model.opgeslagen
    }

    /// De laatste invoer was een vergissing: het venster sluit, er wordt niets bewaard.
    private func laatsteOngedaan() {
        einde = nil
        model.ongedaan()
    }

    // MARK: Invoer per spel

    @ViewBuilder private var invoer: some View {
        switch model.soort {
        case .bobs27:
            VStack(spacing: 8) {
                Text("Hoe vaak raak?").font(.subheadline).foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 4)
                KnoppenRaster(kolommen: 2, knoppen: (0...3).map { n in
                    OefenKnopData(titel: "\(n)×") { model.bobs27(n) }
                })
            }
            .frame(maxHeight: .infinity)
        case .rondDeKlok:
            KnoppenRaster(kolommen: 1, knoppen: [
                OefenKnopData(titel: "Mis") { model.rondDeKlok(raak: false) },
                OefenKnopData(titel: "Raak", opvallend: true) { model.rondDeKlok(raak: true) },
            ])
        case .uitgooi:
            KnoppenRaster(kolommen: 1, knoppen: [
                OefenKnopData(titel: "Niet uit") { model.uitgooi(gelukt: false) },
                OefenKnopData(titel: "Uitgegooid") { model.uitgooi(gelukt: true) },
            ])
        case .shanghai:
            KnoppenRaster(kolommen: 2, knoppen: [
                OefenKnopData(titel: "Mis") { model.shanghai(0) },
                OefenKnopData(titel: "Enkel") { model.shanghai(1) },
                OefenKnopData(titel: "Dubbel") { model.shanghai(2) },
                OefenKnopData(titel: "Treble") { model.shanghai(3) },
            ])
        case .halveIt:
            halveItInvoer
        }
    }

    private var halveItInvoer: some View {
        VStack(spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                if let foutTekst {
                    Text(foutTekst).font(.subheadline.weight(.semibold)).foregroundStyle(.red)
                        .lineLimit(1).minimumScaleFactor(0.8)
                } else {
                    Text("Punten op dit doel").font(.subheadline).foregroundStyle(.secondary).lineLimit(1)
                }
                Spacer()
                Text(model.invoer.isEmpty ? "0" : model.invoer)
                    .font(.system(size: 40, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(model.invoer.isEmpty ? HierarchicalShapeStyle.tertiary : HierarchicalShapeStyle.primary)
                    .accessibilityIdentifier("invoer")
            }
            .padding(.horizontal, 4)
            Cijferblok(okLabel: model.invoer.isEmpty ? "0 punten" : "OK",
                       okNeutraal: model.invoer.isEmpty,
                       tik: { model.tik($0) }, wis: { model.wis() }, ok: { model.bevestig() })
        }
        .sensoryFeedback(.selection, trigger: model.invoer)
        .frame(maxHeight: .infinity)
    }

    // MARK: Meldingen

    private func toonFout() {
        let tekst = "Dat kan niet op dit doel"
        foutTekst = tekst
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(2))
            if foutTekst == tekst { foutTekst = nil }
        }
    }

    private func toonFeest() {
        let tekst = "Shanghai! +100 punten"
        withAnimation(minderBeweging ? .easeOut : .spring(duration: 0.35)) { feestTekst = tekst }
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(2))
            if feestTekst == tekst { withAnimation { feestTekst = nil } }
        }
    }

    @ViewBuilder private var feest: some View {
        if let feestTekst {
            Text(feestTekst)
                .font(.headline)
                .padding(.horizontal, 20)
                .padding(.vertical, 12)
                .glassEffect(.regular, in: .capsule)
                .padding(.top, 8)
                .transition(minderBeweging ? .opacity : .move(edge: .top).combined(with: .opacity))
        }
    }
}

/// Bovenin: voortgang en score klein, het doel groot genoeg om vanaf twee meter te lezen.
private struct OefenDoelKaart: View {
    let model: OefenModel
    @Environment(\.accessibilityReduceMotion) private var minderBeweging

    var body: some View {
        VStack(spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Text(model.voortgangTekst).font(.subheadline).foregroundStyle(.secondary).lineLimit(1)
                Spacer(minLength: 8)
                scoreTekst
            }
            Text(model.spel.doelTekst)
                .font(.system(size: 104, weight: .bold, design: .rounded))
                .lineLimit(1)
                .minimumScaleFactor(0.35)
                .frame(maxWidth: .infinity)
                .accessibilityIdentifier("oefenDoel")
            tip
        }
        .kaartStijl()
    }

    private var scoreTekst: some View {
        let label = model.soort == .rondDeKlok ? "Pijlen" : "Score"
        return Text("\(label) \(model.score)")
            .font(.title3.weight(.semibold))
            .monospacedDigit()
            .lineLimit(1)
            .contentTransition(minderBeweging ? .opacity : .numericText(value: Double(model.score)))
            .animation(minderBeweging ? nil : .snappy, value: model.score)
            .accessibilityIdentifier("oefenScore")
    }

    @ViewBuilder private var tip: some View {
        if let tip = model.tip {
            Text(tip)
                .font(.title3.weight(.semibold))
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .padding(.horizontal, 14)
                .padding(.vertical, 6)
                .background(Color.accentColor.opacity(0.15), in: Capsule())
                .foregroundStyle(Color.accentColor)
                .accessibilityLabel("Uitgooi: \(tip)")
        }
    }
}

struct OefenKnopData: Identifiable {
    let titel: String
    var opvallend = false
    let actie: () -> Void
    var id: String { titel }
}

/// Grote knoppen, gelijk verdeeld over de ruimte onder het doel.
private struct KnoppenRaster: View {
    let kolommen: Int
    let knoppen: [OefenKnopData]

    var body: some View {
        VStack(spacing: 12) {
            ForEach(rijen.indices, id: \.self) { r in
                HStack(spacing: 12) {
                    ForEach(rijen[r]) { OefenKnop(data: $0) }
                }
            }
        }
        .frame(maxHeight: .infinity)
    }

    private var rijen: [[OefenKnopData]] {
        stride(from: 0, to: knoppen.count, by: kolommen).map {
            Array(knoppen[$0..<min($0 + kolommen, knoppen.count)])
        }
    }
}

private struct OefenKnop: View {
    let data: OefenKnopData

    var body: some View {
        Button(action: data.actie) {
            Text(data.titel)
                .font(.system(size: 34, weight: .bold, design: .rounded))
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .foregroundStyle(data.opvallend ? Color.white : Color.primary)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(data.opvallend ? Color.knopGroen : Color.kaart,
                            in: RoundedRectangle(cornerRadius: KaartHoek.binnen, style: .continuous))
        }
        .buttonStyle(DrukStijl())
        .frame(minHeight: 64)
        .accessibilityIdentifier("oefenKnop-\(data.titel)")
    }
}
