import SwiftUI
import SwiftData
import UIKit

/// Schermvullend tijdens een potje: spelers naast elkaar, daaronder het cijferblok.
struct SpelScherm: View {
    @Environment(SpelModel.self) private var model
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    @State private var vraagStop = false
    @State private var vraagPijlen = false
    @State private var meldingTekst: String?
    @State private var foutTekst: String?

    var body: some View {
        NavigationStack {
            if let spel = model.spel {
                inhoud(spel)
            } else {
                Color.clear.dartsAchtergrond()
            }
        }
        .onAppear { UIApplication.shared.isIdleTimerDisabled = true }
        .onDisappear { UIApplication.shared.isIdleTimerDisabled = false }
        .onChange(of: model.bezig) { _, bezig in
            if !bezig { dismiss() }
        }
    }

    private func inhoud(_ spel: Spel) -> some View {
        let stand = spel.stand
        let metSets = spel.instellingen.sets > 1
        return VStack(spacing: 12) {
            HStack(alignment: .top, spacing: 12) {
                ForEach(0..<spel.aantal, id: \.self) { i in
                    SpelerKaart(naam: spel.instellingen.spelers[i],
                                rest: stand.rest[i],
                                standTekst: Opmaak.legsEnSets(legs: stand.legs[i], sets: stand.sets[i], metSets: metSets),
                                gemiddelde: spel.gemiddelde(i),
                                laatste: spel.laatste(i),
                                aanBeurt: i == stand.aanBeurt && stand.winnaar == nil,
                                smal: spel.aantal > 1)
                }
            }
            invoerRegel(naam: spel.instellingen.spelers[stand.aanBeurt])
            SnelKnoppen { model.snel($0) }
            Cijferblok(okLabel: model.invoer.isEmpty ? "0" : "OK",
                       tik: { model.tik($0) },
                       wis: { model.wis() },
                       ok: { model.bevestig() })
        }
        .padding(.horizontal)
        .padding(.bottom, 8)
        .dartsAchtergrond()
        .navigationTitle(titel(spel, stand))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Button("Stop", systemImage: "xmark") { vraagStop = true }
                    .accessibilityIdentifier("stop")
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button("Ongedaan maken", systemImage: "arrow.uturn.backward") { model.ongedaan() }
                    .disabled(spel.beurten.isEmpty)
                    .accessibilityIdentifier("ongedaan")
            }
        }
        .confirmationDialog("Potje stoppen?", isPresented: $vraagStop, titleVisibility: .visible) {
            Button("Later verder") { dismiss() }
            Button("Potje beëindigen", role: .destructive) { model.stop() }
            Button("Annuleer", role: .cancel) {}
        } message: {
            Text("Bij later verder kun je het potje op het beginscherm weer oppakken.")
        }
        .confirmationDialog("Met hoeveel pijlen uitgegooid?", isPresented: $vraagPijlen, titleVisibility: .visible) {
            ForEach(Array((model.vraagPijlen?.minst ?? 1)...3), id: \.self) { n in
                Button(n == 1 ? "1 pijl" : "\(n) pijlen") { model.uitgegooid(pijlen: n) }
            }
            Button("Annuleer", role: .cancel) { model.uitgegooid(pijlen: nil) }
        }
        .onChange(of: model.vraagPijlen != nil) { _, open in
            if open { vraagPijlen = true }
        }
        .onChange(of: vraagPijlen) { _, open in
            // Weggetikt zonder keuze: de vraag vervalt (de knoppen hebben dan al gekozen).
            if !open {
                Task { @MainActor in
                    if model.vraagPijlen != nil { model.uitgegooid(pijlen: nil) }
                }
            }
        }
        .sheet(isPresented: Binding(get: { stand.winnaar != nil }, set: { _ in })) {
            EindeScherm(spel: spel,
                        revanche: { bewaarUitslag(spel); model.revanche() },
                        klaar: { bewaarUitslag(spel); model.stop() },
                        terug: { model.ongedaan() })
                .interactiveDismissDisabled()
        }
        .overlay(alignment: .top) {
            if let meldingTekst {
                Text(meldingTekst)
                    .font(.headline)
                    .padding(.horizontal, 20)
                    .padding(.vertical, 12)
                    .glassEffect(.regular, in: .capsule)
                    .padding(.top, 8)
                    .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .sensoryFeedback(.error, trigger: model.fouten)
        .sensoryFeedback(.success, trigger: model.meldingen)
        .sensoryFeedback(.selection, trigger: model.invoer)
        .onChange(of: model.meldingen) { _, _ in toonMelding(spel) }
        .onChange(of: model.fouten) { _, _ in toonFout() }
    }

    private func invoerRegel(naam: String) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text("\(naam) gooit")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .lineLimit(1)
            Spacer()
            if let foutTekst {
                Text(foutTekst).font(.subheadline.weight(.semibold)).foregroundStyle(.red)
            }
            Text(model.invoer.isEmpty ? "0" : model.invoer)
                .font(.system(size: 40, weight: .semibold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(model.invoer.isEmpty ? HierarchicalShapeStyle.tertiary : HierarchicalShapeStyle.primary)
                .accessibilityIdentifier("invoer")
        }
        .padding(.horizontal, 4)
    }

    private func titel(_ spel: Spel, _ stand: Stand) -> String {
        if stand.winnaar != nil { return "Afgelopen" }
        let leg = stand.legs.reduce(0, +) + 1
        if spel.instellingen.sets > 1 { return "Set \(stand.setNummer + 1) · Leg \(leg)" }
        return "Leg \(stand.legNummer + 1)"
    }

    private func toonMelding(_ spel: Spel) {
        guard let m = model.melding else { return }
        let namen = spel.instellingen.spelers
        let tekst: String
        switch m {
        case .legGewonnen(let i): tekst = "\(namen[i]) wint de leg"
        case .setGewonnen(let i): tekst = "\(namen[i]) wint de set"
        default: return
        }
        withAnimation(.spring(duration: 0.35)) { meldingTekst = tekst }
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(2))
            if meldingTekst == tekst { withAnimation { meldingTekst = nil } }
        }
    }

    private func toonFout() {
        let tekst: String
        switch model.laatsteFout {
        case .teHoog: tekst = "Max. 180"
        case .onmogelijk: tekst = "Kan niet"
        case .uitgooiOnmogelijk: tekst = "Niet uit te gooien"
        default: tekst = "Kan niet"
        }
        foutTekst = tekst
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(2))
            if foutTekst == tekst { foutTekst = nil }
        }
    }

    private func bewaarUitslag(_ spel: Spel) {
        if let u = Uitslag.van(spel) {
            context.insert(u)
            try? context.save()
        }
    }
}

/// Eén speler: naam, stand, wat hij nog over heeft, gemiddelde en uitgooi-tip.
struct SpelerKaart: View {
    let naam: String
    let rest: Int
    let standTekst: String
    let gemiddelde: Double
    let laatste: Beurt?
    let aanBeurt: Bool
    let smal: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Circle()
                    .fill(aanBeurt ? Color.accentColor : Color.clear)
                    .frame(width: 8, height: 8)
                Text(naam).font(.headline).lineLimit(1)
            }
            Text(standTekst).font(.subheadline).monospacedDigit().foregroundStyle(.secondary)
            Text("\(rest)")
                .font(.system(size: smal ? 64 : 88, weight: .bold, design: .rounded))
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .contentTransition(.numericText(value: Double(rest)))
                .animation(.snappy, value: rest)
                .frame(maxWidth: .infinity, alignment: .leading)
            HStack {
                Text("gem. \(Opmaak.gemiddelde(gemiddelde))")
                Spacer(minLength: 4)
                if let laatste {
                    Text(laatste.bust ? "bust" : "vorige \(laatste.score)")
                }
            }
            .font(.footnote)
            .monospacedDigit()
            .foregroundStyle(.secondary)
            .lineLimit(1)
            tip
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.kaart, in: RoundedRectangle(cornerRadius: KaartHoek.buiten, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: KaartHoek.buiten, style: .continuous)
                .strokeBorder(Color.accentColor, lineWidth: aanBeurt ? 3 : 0)
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(aanBeurt ? .isSelected : [])
    }

    @ViewBuilder private var tip: some View {
        let route = Uitgooi.route(rest)
        Text(route?.joined(separator: " ") ?? "–")
            .font(.callout.weight(.semibold))
            .monospacedDigit()
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .background(Color.accentColor.opacity(0.15), in: Capsule())
            .foregroundStyle(Color.accentColor)
            .opacity(route == nil ? 0 : 1)
            .accessibilityLabel(route == nil ? "" : "Uitgooi: \(route!.joined(separator: ", "))")
    }
}

/// Veelgegooide totalen, één tik.
struct SnelKnoppen: View {
    static let totalen = [26, 41, 45, 60, 81, 85, 100, 140, 180]
    let kies: (Int) -> Void

    var body: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 8) {
                ForEach(SnelKnoppen.totalen, id: \.self) { t in
                    Button("\(t)") { kies(t) }
                        .buttonStyle(.bordered)
                        .buttonBorderShape(.capsule)
                        .monospacedDigit()
                        .accessibilityIdentifier("snel\(t)")
                }
            }
        }
        .scrollIndicators(.hidden)
    }
}

/// Groot cijferblok dat de rest van het scherm vult.
struct Cijferblok: View {
    let okLabel: String
    let tik: (Int) -> Void
    let wis: () -> Void
    let ok: () -> Void

    var body: some View {
        VStack(spacing: 8) {
            ForEach([[1, 2, 3], [4, 5, 6], [7, 8, 9]], id: \.self) { rij in
                HStack(spacing: 8) {
                    ForEach(rij, id: \.self) { n in
                        toets(Text("\(n)"), id: "toets\(n)") { tik(n) }
                    }
                }
            }
            HStack(spacing: 8) {
                toets(Image(systemName: "delete.left"), id: "toetsWis", label: "Wis") { wis() }
                toets(Text("0"), id: "toets0") { tik(0) }
                Button(action: ok) {
                    Text("OK")
                        .font(.system(size: 26, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .background(Color.accentColor, in: RoundedRectangle(cornerRadius: KaartHoek.binnen, style: .continuous))
                }
                .buttonStyle(DrukStijl())
                .accessibilityIdentifier("toetsOK")
                .accessibilityLabel(okLabel == "0" ? "Nul gooien" : "Bevestig")
            }
        }
        .frame(maxHeight: .infinity)
    }

    private func toets(_ inhoud: some View, id: String, label: String? = nil, actie: @escaping () -> Void) -> some View {
        Button(action: actie) {
            inhoud
                .font(.system(size: 30, weight: .semibold, design: .rounded))
                .foregroundStyle(.primary)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Color.kaart, in: RoundedRectangle(cornerRadius: KaartHoek.binnen, style: .continuous))
        }
        .buttonStyle(DrukStijl())
        .frame(minHeight: 48)
        .accessibilityIdentifier(id)
        .modifier(OptioneelLabel(label: label))
    }
}

private struct OptioneelLabel: ViewModifier {
    let label: String?
    func body(content: Content) -> some View {
        if let label { content.accessibilityLabel(label) } else { content }
    }
}
