import SwiftUI
import SwiftData
import UIKit

/// Schermvullend tijdens een potje: spelers naast elkaar, daaronder het cijferblok.
struct SpelScherm: View {
    @Environment(SpelModel.self) private var model
    @Environment(ToernooiModel.self) private var toernooiModel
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
        .onAppear {
            UIApplication.shared.isIdleTimerDisabled = true
            model.hervatBot()
        }
        .onDisappear {
            UIApplication.shared.isIdleTimerDisabled = false
            model.pauzeBot()
        }
        .onChange(of: model.bezig) { _, bezig in
            if !bezig { dismiss() }
        }
    }

    private func inhoud(_ spel: Spel) -> some View {
        let stand = spel.stand
        let metSets = spel.instellingen.sets > 1
        return VStack(spacing: 12) {
            if spel.aantal > 2 {
                kaartenRaster(spel, stand, metSets: metSets)
            } else {
                HStack(alignment: .top, spacing: 12) {
                    ForEach(0..<spel.aantal, id: \.self) { i in
                        kaart(spel, stand, i, metSets: metSets, compact: false)
                    }
                }
            }
            invoerRegel(naam: spel.instellingen.spelers[stand.aanBeurt])
            SnelKnoppen { model.snel($0) }
                .disabled(model.botDenkt)
                .opacity(model.botDenkt ? 0.4 : 1)
            Cijferblok(okLabel: model.invoer.isEmpty ? "0" : "OK",
                       tik: { model.tik($0) },
                       wis: { model.wis() },
                       ok: { model.bevestig() })
                .disabled(model.botDenkt)
                .opacity(model.botDenkt ? 0.4 : 1)
        }
        .animation(.easeOut(duration: 0.2), value: model.botDenkt)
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
                Button(model.stemAan ? "Stem aan" : "Stem uit",
                       systemImage: model.stemAan ? "speaker.wave.2.fill" : "speaker.slash.fill") {
                    model.zetStem(!model.stemAan)
                }
                .accessibilityIdentifier("stem")
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button("Ongedaan maken", systemImage: "arrow.uturn.backward") { model.ongedaan() }
                    .disabled(!model.kanOngedaan)
                    .accessibilityIdentifier("ongedaan")
            }
        }
        .onChange(of: vraagStop) { _, open in
            // Terwijl de vraag openstaat wacht Dartbot, zodat er niets onder de vraag verandert.
            if open { model.pauzeBot() } else { model.hervatBot() }
        }
        .confirmationDialog("Potje stoppen?", isPresented: $vraagStop, titleVisibility: .visible) {
            Button("Later verder") { dismiss() }
            Button("Potje beëindigen", role: .destructive) { model.stop() }
            Button("Annuleer", role: .cancel) {}
        } message: {
            Text(model.toernooiWedstrijd == nil
                 ? "Bij later verder kun je het potje op het beginscherm weer oppakken."
                 : "Beëindigen: het potje staat daarna weer klaar in het toernooi en begint opnieuw.")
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
                        toernooi: model.toernooiWedstrijd != nil,
                        revanche: { bewaarUitslag(spel); model.revanche() },
                        klaar: { bewaarUitslag(spel); model.stop() },
                        terug: { model.ongedaan() },
                        terugTekst: spel.instellingen.dartbot == nil
                            ? "Laatste beurt terugdraaien" : "Jouw laatste beurt terugdraaien",
                        naarToernooi: { terugNaarToernooi(spel) })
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
        .sensoryFeedback(.success, trigger: model.successen)
        .sensoryFeedback(.selection, trigger: model.invoer)
        .onChange(of: model.meldingen) { _, _ in toonMelding(spel) }
        .onChange(of: model.fouten) { _, _ in toonFout() }
    }

    /// Eén kaart; bij 3 of 4 spelers kleiner (compact).
    private func kaart(_ spel: Spel, _ stand: Stand, _ i: Int, metSets: Bool, compact: Bool) -> some View {
        SpelerKaart(naam: spel.instellingen.spelers[i],
                    rest: stand.rest[i],
                    standTekst: Opmaak.legsEnSets(legs: stand.legs[i], sets: stand.sets[i], metSets: metSets),
                    gemiddelde: spel.gemiddelde(i),
                    laatste: spel.laatste(i),
                    aanBeurt: i == stand.aanBeurt && stand.winnaar == nil,
                    smal: spel.aantal > 1,
                    isIn: i < stand.isIn.count ? stand.isIn[i] : true,
                    compact: compact,
                    bot: botStatus(spel, i))
            .accessibilityIdentifier("kaart\(i)")
    }

    /// Wat de kaart van Dartbot onder de rest laat zien; `nil` voor een gewone speler.
    private func botStatus(_ spel: Spel, _ i: Int) -> BotStatus? {
        guard spel.instellingen.dartbot != nil, i == 1 else { return nil }
        if let pijlen = model.botPijlen {
            return .pijlen(pijlen, score: model.botScore, bust: model.botBust)
        }
        return model.botDenkt ? .denkt : .leeg
    }

    /// 2 kolommen; bij 3 spelers twee boven en één onder.
    private func kaartenRaster(_ spel: Spel, _ stand: Stand, metSets: Bool) -> some View {
        // De kaarten hebben een vaste hoogte, dus de tekst groeit hier niet mee (anders loopt hij over de rand).
        Grid(horizontalSpacing: 12, verticalSpacing: 12) {
            ForEach(0..<((spel.aantal + 1) / 2), id: \.self) { rij in
                GridRow {
                    ForEach(0..<2, id: \.self) { kol in
                        let i = rij * 2 + kol
                        if i < spel.aantal {
                            kaart(spel, stand, i, metSets: metSets, compact: true)
                        } else {
                            Color.clear
                        }
                    }
                }
            }
        }
        .dynamicTypeSize(...DynamicTypeSize.large)
    }

    private func invoerRegel(naam: String) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text(model.botDenkt ? "Even wachten…" : "\(naam) gooit")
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
                .opacity(model.botDenkt ? 0 : 1)
                .accessibilityIdentifier("invoer")
        }
        .padding(.horizontal, 4)
    }

    private func titel(_ spel: Spel, _ stand: Stand) -> String {
        if stand.winnaar != nil { return "Afgelopen" }
        let leg = stand.legs.reduce(0, +) + 1
        let i = spel.instellingen
        let vorm = i.doubleIn ? "\(i.startScore) double-in" : "\(i.startScore)"
        let voorop = (i.startScore != 501 || i.doubleIn) ? "\(vorm) · " : ""
        if i.sets > 1 { return "\(voorop)Set \(stand.setNummer + 1) · Leg \(leg)" }
        return "\(voorop)Leg \(stand.legNummer + 1)"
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

    /// Bewaart het potje bij het toernooi en gaat terug naar het toernooischerm.
    private func terugNaarToernooi(_ spel: Spel) {
        if let id = model.toernooiWedstrijd, let t = toernooiModel.toernooi {
            if let u = Uitslag.van(spel, toernooi: t.id, wedstrijd: id) {
                context.insert(u)
                try? context.save()
            }
            toernooiModel.verwerk(id, spel)
        }
        model.stop()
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
    var isIn: Bool = true
    /// Kleinere kaart voor 3 of 4 spelers.
    var compact: Bool = false
    /// Alleen voor Dartbot: zijn laatste pijlen of "Dartbot gooit…" in plaats van de uitgooi-tip.
    var bot: BotStatus?

    var body: some View {
        VStack(alignment: .leading, spacing: compact ? 2 : 6) {
            HStack(spacing: 6) {
                Circle()
                    .fill(aanBeurt ? Color.accentColor : Color.clear)
                    .frame(width: 8, height: 8)
                Text(naam).font(.headline).lineLimit(1)
            }
            Text(standTekst)
                .font(compact ? .footnote : .subheadline)
                .monospacedDigit()
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            Text("\(rest)")
                .font(.system(size: restGrootte, weight: .bold, design: .rounded))
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .contentTransition(.numericText(value: Double(rest)))
                .animation(.snappy, value: rest)
                .frame(maxWidth: .infinity, alignment: .leading)
            gemiddeldeRegel
            if let bot { botRegel(bot) } else if !compact || aanBeurt { tip }
        }
        .padding(compact ? 12 : 16)
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .frame(height: compact ? 164 : nil, alignment: .top)
        .background(Color.kaart, in: RoundedRectangle(cornerRadius: KaartHoek.buiten, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: KaartHoek.buiten, style: .continuous)
                .strokeBorder(Color.accentColor, lineWidth: aanBeurt ? 3 : 0)
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(aanBeurt ? .isSelected : [])
    }

    private var restGrootte: CGFloat {
        if compact { return 48 }
        return smal ? 64 : 88
    }

    private var gemiddeldeRegel: some View {
        HStack {
            Text("gem. \(Opmaak.gemiddelde(gemiddelde))")
            Spacer(minLength: 4)
            if let laatste, !compact {
                Text(laatste.bust ? "bust" : "vorige \(laatste.score)")
            }
        }
        .font(.footnote)
        .monospacedDigit()
        .foregroundStyle(.secondary)
        .lineLimit(1)
    }

    @ViewBuilder private func botRegel(_ status: BotStatus) -> some View {
        switch status {
        case .denkt:
            HStack(spacing: 8) {
                ProgressView().controlSize(.small)
                Text("Dartbot gooit…")
            }
            .font(.callout.weight(.semibold))
            .foregroundStyle(.secondary)
            .padding(.vertical, 4)
            .lineLimit(1)
        case .pijlen(let pijlen, let score, let bust):
            // Rustiger dan de uitgooi-tip: dit is geschiedenis, geen advies.
            Text(BotStatus.tekst(pijlen, score: score, bust: bust))
                .font(.callout.weight(.semibold))
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .padding(.horizontal, 10)
                .padding(.vertical, 4)
                .overlay(Capsule().strokeBorder(Color.secondary.opacity(0.35), lineWidth: 1))
                .foregroundStyle(.secondary)
                .accessibilityLabel("Dartbot gooide \(pijlen.joined(separator: ", ")): \(bust ? "bust" : "\(score)")")
        case .leeg:
            // Houdt de hoogte gelijk, zodat de kaart niet verspringt.
            Text(" ").font(.callout.weight(.semibold)).padding(.vertical, 4)
        }
    }

    @ViewBuilder private var tip: some View {
        let route = isIn ? Uitgooi.route(rest) : nil
        let tekst = isIn ? (route?.joined(separator: " ") ?? "–") : "Nog niet in"
        Text(tekst)
            .font(compact ? .footnote.weight(.semibold) : .callout.weight(.semibold))
            .monospacedDigit()
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .padding(.horizontal, 10)
            .padding(.vertical, compact ? 3 : 4)
            .background(Color.accentColor.opacity(0.15), in: Capsule())
            .foregroundStyle(Color.accentColor)
            .opacity(isIn && route == nil ? 0 : 1)
            .accessibilityLabel(isIn ? (route == nil ? "" : "Uitgooi: \(route!.joined(separator: ", "))") : "Nog niet in")
    }
}

/// Wat de kaart van Dartbot laat zien.
enum BotStatus: Equatable {
    case denkt
    case pijlen([String], score: Int, bust: Bool)
    case leeg

    /// "T20 · 20 · 5 = 85", of "20 · 20 · 20 = bust".
    static func tekst(_ pijlen: [String], score: Int, bust: Bool) -> String {
        pijlen.joined(separator: " · ") + " = " + (bust ? "bust" : "\(score)")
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
