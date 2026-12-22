import AVFoundation
import Combine
import SwiftUI
import SwiftData
import UIKit

/// Schermvullend tijdens een potje: spelers naast elkaar, daaronder het cijferblok.
struct SpelScherm: View {
    @Environment(SpelModel.self) private var model
    @Environment(ToernooiModel.self) private var toernooiModel
    @Environment(BordenModel.self) private var borden
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    @Environment(\.accessibilityReduceMotion) private var minderBeweging
    @Environment(\.scenePhase) private var fase
    @State private var vraagStop = false
    /// "Later verder" is ingedrukt: Dartbot mag niet meer beginnen terwijl het scherm wegschuift.
    @State private var gaatWeg = false
    @State private var vraagPijlen = false
    @State private var bewaarMislukt = false
    @State private var meldingTekst: String?
    @State private var foutTekst: String?
    @State private var spraak = Spraak()

    var body: some View {
        NavigationStack {
            if let spel = model.spel {
                inhoud(spel)
            } else {
                Color.clear.dartsAchtergrond()
            }
        }
        .zonderStatusbalk()
        // Ook hier te zien: bijvoorbeeld "Het toernooi is gestopt" tijdens een toernooipotje.
        .bordenMelding(borden, actief: model.toernooiWedstrijd != nil)
        .onAppear {
            UIApplication.shared.isIdleTimerDisabled = true
            model.hervatBot()
            spraak.stem = model.stemObject
            spraak.opdracht = { [model] in SpelScherm.geefDoor($0, model: model) }
        }
        .task { await spraak.verschijn() }
        .onDisappear {
            // De leider van een toernooi op meerdere borden houdt zijn scherm aan.
            UIApplication.shared.isIdleTimerDisabled = borden.rol == .leider
            model.pauzeBot()
            spraak.verdwijn()
        }
        .onChange(of: model.praat) { _, praat in spraak.zetStemPraat(praat) }
        .onChange(of: fase) { _, nieuw in spraak.zetActief(nieuw == .active) }
        .onReceive(Spraak.onderbrekingen()) { begint in spraak.zetOnderbroken(begint) }
        .onReceive(Spraak.routeWissels()) { _ in spraak.herstart() }
        .onChange(of: model.bezig) { _, bezig in
            if !bezig { dismiss() }
        }
    }

    private func inhoud(_ spel: Spel) -> some View {
        let stand = spel.stand
        return GeometryReader { ruimte in
            bediening(spel, stand, hoogte: ruimte.size.height)
        }
        .animation(.easeOut(duration: 0.2), value: model.botDenkt)
        .padding(.horizontal)
        .padding(.bottom, 8)
        .dartsAchtergrond()
        .navigationTitle(titel(spel, stand))
        .metOndertitel(spelvorm(spel))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Button("Stop", systemImage: "xmark") { vraagStop = true }
                    .accessibilityIdentifier("stop")
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button("Spraak", systemImage: spraak.aan ? "mic.fill" : "mic.slash") {
                    let nieuw = !spraak.aan
                    Task { await spraak.zetAan(nieuw) }
                }
                .accessibilityValue(spraak.aan ? "aan" : "uit")
                .accessibilityIdentifier("spraak")
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button(model.stemAan ? "Stem aan" : "Stem uit",
                       systemImage: model.stemAan ? "speaker.wave.2.fill" : "speaker.slash.fill") {
                    model.zetStem(!model.stemAan)
                }
                .accessibilityIdentifier("stem")
            }
            ToolbarItem(placement: .vastRechts) {
                Button(model.corrigeertPijl ? "Laatste pijl terugdraaien" : "Laatste beurt terugdraaien", systemImage: "arrow.uturn.backward") { model.ongedaan() }
                    .disabled(!model.kanOngedaan)
                    .accessibilityIdentifier("ongedaan")
            }
        }
        .zonderStatusbalk()
        .onChange(of: spraakGeblokkeerd(stand), initial: true) { _, dicht in
            if dicht { spraak.pauze() } else { spraak.hervat() }
        }
        .onChange(of: vraagStop) { _, open in
            // Terwijl de vraag openstaat wacht Dartbot, zodat er niets onder de vraag verandert.
            if open { model.pauzeBot() } else if !gaatWeg { model.hervatBot() }
        }
        .confirmationDialog("Potje stoppen?", isPresented: $vraagStop, titleVisibility: .visible) {
            Button("Later verder") {
                gaatWeg = true
                dismiss()
            }
            Button("Potje beëindigen", role: .destructive) { beeindig() }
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
                        revanche: revanche,
                        klaar: klaar,
                        terug: { model.ongedaan() },
                        terugTekst: terugTekst(spel),
                        naarToernooi: terugNaarToernooi)
                .bewaarMislukt($bewaarMislukt)
                .zachtInvloeien()
                .interactiveDismissDisabled()
        }
        .overlay(alignment: .top) {
            if let meldingTekst {
                let symbool = meldingTekst == "180!" ? "bolt.fill" : "checkmark.circle.fill"
                Label(meldingTekst, systemImage: meldingTekst == "Bust" ? "xmark.circle.fill" : symbool)
                    .lineLimit(1).minimumScaleFactor(0.7)
                    .font(meldingTekst == "180!" ? .title.bold() : .headline)
                    .foregroundStyle(meldingTekst == "Bust" ? Color.red : Color.accentColor)
                    .padding(.horizontal, 20)
                    .padding(.vertical, 12)
                    .glassEffect(.regular, in: .capsule)
                    .padding(.top, 8)
                    .allowsHitTesting(false)
                    .transition(minderBeweging ? .opacity : .move(edge: .top).combined(with: .opacity))
            }
        }
        .sensoryFeedback(.error, trigger: model.fouten)
        .sensoryFeedback(.success, trigger: model.successen)
        .sensoryFeedback(.selection, trigger: model.invoer)
        .onChange(of: spel.beurten.count) { oud, nieuw in
            foutTekst = nil
            meldTussenstand(spel)
            guard nieuw > oud, let beurt = spel.beurten.last else {
                meldingTekst = nil
                return
            }
            if beurt.uit {
                toonMelding(spel)
            } else if beurt.bust && beurt.worpen != nil {
                withAnimation { meldingTekst = "Bust" }
            } else if beurt.score == 180 {
                withAnimation(minderBeweging ? .easeOut : .spring(duration: 0.3)) { meldingTekst = "180!" }
            } else if beurt.worpen != nil {
                let naam = spel.instellingen.spelers[beurt.speler]
                withAnimation { meldingTekst = "\(naam) · \(beurt.score) punten" }
            } else {
                meldingTekst = nil
            }
        }
        .onChange(of: spel.worpen) { _, nieuw in
            if !nieuw.isEmpty { meldingTekst = nil }
        }
        .task(id: spel.beurten.count) {
            do { try await Task.sleep(for: .milliseconds(1500)) } catch { return }
            withAnimation(.easeOut(duration: 0.18)) { meldingTekst = nil }
        }
        .onChange(of: model.invoer) { _, _ in foutTekst = nil }
        .onChange(of: model.fouten) { _, _ in toonFout() }
    }

    /// Staat er iets open (stoppen, pijlenvraag, eindscherm)? Dan luistert spraak niet mee.
    private func spraakGeblokkeerd(_ stand: Stand) -> Bool {
        vraagStop || vraagPijlen || model.vraagPijlen != nil || stand.winnaar != nil
    }

    /// Een herkende opdracht gaat de beurt in, precies als de snelknop of de terugknop.
    /// Open dialogen zijn al afgevangen doordat spraak dan pauzeert.
    @MainActor private static func geefDoor(_ opdracht: SpraakOpdracht, model: SpelModel) {
        let uitvoer = SpraakBesluit.uitvoer(opdracht, totaal: model.scoreInvoer != .perPijl, perPijl: model.perPijl,
                                            botDenkt: model.botDenkt, vraagOpen: model.vraagPijlen != nil,
                                            kanOngedaan: model.kanOngedaan)
        switch uitvoer {
        case .score(let n): model.snel(n)
        case .terug: model.ongedaan()
        case nil: break
        }
    }

    private func terugTekst(_ spel: Spel) -> String {
        if model.corrigeertPijl {
            return spel.instellingen.dartbot == nil ? "Laatste pijl terugdraaien" : "Jouw laatste pijl terugdraaien"
        }
        return spel.instellingen.dartbot == nil ? "Laatste beurt terugdraaien" : "Jouw laatste beurt terugdraaien"
    }

    private func bediening(_ spel: Spel, _ stand: Stand, hoogte: CGFloat) -> some View {
        let metSets = spel.instellingen.sets > 1
        // Vier spelers delen de hoogte die overblijft boven de invoer.
        let ruimte: CGFloat = model.perPijl ? 404 : 398
        let kaarthoogte = min(148, max(98, (hoogte - ruimte) / 2))
        return VStack(spacing: 8) {
            if spel.aantal > 2 {
                kaartenRaster(spel, stand, metSets: metSets, hoogte: kaarthoogte)
            } else {
                HStack(alignment: .top, spacing: 10) {
                    ForEach(0..<spel.aantal, id: \.self) { i in
                        kaart(spel, stand, i, metSets: metSets, hoogte: nil)
                    }
                }
                .dynamicTypeSize(...DynamicTypeSize.xLarge)
            }
            HStack(spacing: 6) {
                if model.perPijl {
                    pijlRegel(spel, stand)
                } else {
                    invoerRegel(spel, stand)
                }
                InvoerKeuze()
                    .onChange(of: model.scoreInvoer) { _, _ in foutTekst = nil }
            }
            .frame(height: 46)
            if model.perPijl {
                PijlInvoer(spel: spel)
            } else {
                SnelKnoppen { model.snel($0) }
                    .disabled(model.botDenkt)
                    .opacity(model.botDenkt ? 0.4 : 1)
                Cijferblok(okLabel: okTekst,
                           okNeutraal: model.invoer.isEmpty,
                           terugActief: model.invoer.isEmpty && model.kanOngedaan && !model.wisBlok,
                           wisGedimd: model.invoer.isEmpty && model.wisBlok && model.kanOngedaan,
                           terugLabel: terugTekst(spel),
                           tik: { model.tik($0) },
                           wis: { model.wis() },
                           terug: { model.ongedaan() },
                           ok: { model.bevestig() })
                    .disabled(model.botDenkt)
                    .opacity(model.botDenkt ? 0.4 : 1)
            }
        }
        .frame(height: hoogte)
    }

    /// "0 punten" bij lege invoer, anders "60 punten" (een ongeldig getal blijft gewoon "… punten").
    private var okTekst: String {
        if model.invoer.isEmpty { return "0 punten" }
        return "\(Int(model.invoer) ?? 0) punten"
    }

    private func pijlRegel(_ spel: Spel, _ stand: Stand) -> some View {
        let naam = spel.instellingen.spelers[stand.aanBeurt]
        return HStack(spacing: 5) {
            if model.botDenkt {
                ProgressView().controlSize(.small)
                Text("Dartbot gooit…").foregroundStyle(.secondary)
            } else if spraak.aan {
                Text(naam).foregroundStyle(Color.accentColor)
                Text("· Spraak werkt bij Totaal").foregroundStyle(.secondary).layoutPriority(1)
            } else {
                Text(naam).foregroundStyle(Color.accentColor)
                Text("· pijl \(spel.worpen.count + 1) van 3").layoutPriority(1)
            }
            Spacer(minLength: 0)
        }
        .font(.headline)
        .lineLimit(1).minimumScaleFactor(0.7)
        .padding(.leading, 4)
    }

    /// Eén kaart; bij 3 of 4 spelers kleiner (compact).
    private func kaart(_ spel: Spel, _ stand: Stand, _ i: Int, metSets: Bool, hoogte: CGFloat?) -> some View {
        SpelerKaart(naam: spel.instellingen.spelers[i],
                    rest: stand.rest[i],
                    standTekst: Opmaak.legsEnSets(legs: stand.legs[i], sets: stand.sets[i], metSets: metSets),
                    gemiddelde: spel.gemiddelde(i),
                    laatste: spel.laatste(i),
                    aanBeurt: i == stand.aanBeurt && stand.winnaar == nil,
                    smal: spel.aantal > 1,
                    isIn: i < stand.isIn.count ? stand.isIn[i] : true,
                    hoogte: hoogte,
                    resterendePijlen: i == stand.aanBeurt ? 3 - spel.worpen.count : 3,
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
    private func kaartenRaster(_ spel: Spel, _ stand: Stand, metSets: Bool, hoogte: CGFloat) -> some View {
        // De kaarten hebben een vaste hoogte, dus de tekst groeit hier niet mee (anders loopt hij over de rand).
        Grid(horizontalSpacing: 10, verticalSpacing: 8) {
            ForEach(0..<((spel.aantal + 1) / 2), id: \.self) { rij in
                GridRow {
                    ForEach(0..<2, id: \.self) { kol in
                        let i = rij * 2 + kol
                        if i < spel.aantal {
                            kaart(spel, stand, i, metSets: metSets, hoogte: hoogte)
                        } else {
                            Color.clear
                        }
                    }
                }
            }
        }
        .dynamicTypeSize(...DynamicTypeSize.large)
    }

    private func invoerRegel(_ spel: Spel, _ stand: Stand) -> some View {
        let naam = spel.instellingen.spelers[stand.aanBeurt]
        let rest = stand.rest[stand.aanBeurt]
        return HStack(spacing: 8) {
            if let foutTekst {
                Text(foutTekst).foregroundStyle(.red)
            } else if let score = Int(model.invoer), !model.botDenkt {
                voorbeeld(spel.voorbeeld(score), rest: rest)
                    .accessibilityIdentifier("voorbeeld")
            } else if let melding = spraak.melding, !model.botDenkt {
                Text(melding).foregroundStyle(.red)
            } else if spraak.aan && !model.botDenkt {
                luisterRegel
            } else {
                if model.botDenkt {
                    ProgressView().controlSize(.small)
                    Text("Dartbot gooit…").foregroundStyle(.secondary)
                } else {
                    Text("\(naam) gooit").foregroundStyle(Color.accentColor)
                }
            }
            Spacer(minLength: 0)
            Text(model.invoer.isEmpty ? "0" : model.invoer)
                .font(.system(size: 36, weight: .bold, design: .rounded))
                .foregroundStyle(model.invoer.isEmpty ? Color.secondary : Color.primary)
                .opacity(model.botDenkt ? 0 : 1)
                .accessibilityIdentifier("invoer")
        }
        .font(.headline)
        .monospacedDigit()
        .lineLimit(1)
        .minimumScaleFactor(0.7)
        .frame(height: 46)
        .padding(.horizontal, 8)
    }

    private var luisterRegel: some View {
        HStack(spacing: 6) {
            Image(systemName: "waveform")
                .symbolEffect(.variableColor.iterative, isActive: spraak.luistert && !minderBeweging)
            Text(spraak.tekst.isEmpty ? "Zeg je score" : spraak.tekst)
        }
        .foregroundStyle(Color.accentColor)
        .accessibilityIdentifier("luister")
    }

    @ViewBuilder private func voorbeeld(_ uitkomst: Spel.Voorbeeld, rest: Int) -> some View {
        switch uitkomst {
        case .rest(let na):
            Text("\(rest) → \(na)").foregroundStyle(Color.accentColor)
                .accessibilityLabel("Van \(rest) naar \(na)")
        case .uit: Text("Uit!").foregroundStyle(Color.accentColor)
        case .bust: Text("Bust · \(rest) blijft").foregroundStyle(.red)
        case .ongeldig: Text("Kan niet").foregroundStyle(.red)
        }
    }

    private func titel(_ spel: Spel, _ stand: Stand) -> String {
        if stand.winnaar != nil { return "Afgelopen" }
        let leg = stand.legs.reduce(0, +) + 1
        if spel.instellingen.sets > 1 { return "Set \(stand.setNummer + 1) · Leg \(leg)" }
        return "Leg \(stand.legNummer + 1)"
    }

    /// De spelvorm als ondertitel, alleen als het niet gewoon 501 is ("301", "701", "501 double-in"); anders nil.
    private func spelvorm(_ spel: Spel) -> String? {
        let i = spel.instellingen
        if i.doubleIn { return "\(i.startScore) double-in" }
        return i.startScore == 501 ? nil : "\(i.startScore)"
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
        withAnimation(minderBeweging ? .easeOut : .spring(duration: 0.35)) { meldingTekst = tekst }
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
    /// Alleen de leider bewaart de uitslag; een meedoende telefoon stuurt hem naar de leider.
    private func terugNaarToernooi() {
        // Een tweede tik tijdens het wegschuiven doet niets meer.
        guard let spel = model.spel, spel.stand.winnaar != nil else { return }
        if let id = model.toernooiWedstrijd {
            if borden.rol == .deelnemer {
                borden.potjeKlaar(id, spel)
            } else if let t = toernooiModel.toernooi {
                guard Uitslag.bewaarToernooipotje(spel, toernooi: t.id, wedstrijd: id, in: context,
                                                  bijFout: .terugdraaien) else {
                    bewaarMislukt = true
                    return
                }
                toernooiModel.verwerk(id, spel)
                if borden.rol == .leider { borden.potjeKlaar(id, spel) }
            }
        }
        model.stop()
    }

    /// Op meerdere borden: na elke beurt gaat de stand naar de andere telefoons.
    private func meldTussenstand(_ spel: Spel) {
        guard borden.rol != .geen, let id = model.toernooiWedstrijd else { return }
        borden.tussenstand(id, spel)
    }

    /// "Potje beëindigen": het potje staat daarna weer vrij, ook op de andere borden.
    private func beeindig() {
        if borden.rol != .geen, let id = model.toernooiWedstrijd { borden.stopPotje(id) }
        model.stop()
    }

    /// Revanche: de uitslag bewaren en opnieuw beginnen. Een tweede tik doet niets meer.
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
    private func bewaarUitslag(_ spel: Spel) -> Bool {
        guard let u = Uitslag.van(spel) else { return true }
        let gelukt = Bewaren.voer(context, bijFout: .terugdraaien) { context.insert(u) }
        if !gelukt { bewaarMislukt = true }
        return gelukt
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
    var hoogte: CGFloat?
    let resterendePijlen: Int
    private var compact: Bool { hoogte != nil }
    private var klein: Bool { (hoogte ?? 200) < 136 }
    @Environment(\.accessibilityReduceMotion) private var minderBeweging
    /// Alleen voor Dartbot: zijn laatste pijlen of "Dartbot gooit…" in plaats van de uitgooi-tip.
    var bot: BotStatus?

    var body: some View {
        let vorm = RoundedRectangle(cornerRadius: KaartHoek.buiten, style: .continuous)
        VStack(alignment: .leading, spacing: compact ? 1 : 5) {
            HStack(spacing: 5) {
                if aanBeurt {
                    Image(systemName: "play.fill")
                        .font(.caption2).foregroundStyle(Color.accentColor)
                        .accessibilityHidden(true)
                }
                Text(naam).font(compact ? .subheadline.bold() : .headline)
                    .lineLimit(1).minimumScaleFactor(0.75)
            }
            Text(standTekst)
                .font(compact ? .caption : .subheadline)
                .monospacedDigit()
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
            Text("\(rest)")
                .font(.system(size: restGrootte, weight: .bold, design: .rounded))
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.55)
                .contentTransition(.numericText(value: Double(rest)))
                .animation(minderBeweging ? nil : .snappy, value: rest)
                .frame(maxWidth: .infinity, alignment: .leading)
            if !klein { gemiddeldeRegel }
            if let bot { botRegel(bot) } else if !compact || aanBeurt { tip }
        }
        .padding(.horizontal, compact ? 12 : 14)
        .padding(.vertical, klein ? 5 : (compact ? 8 : 13))
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .frame(height: hoogte, alignment: .top)
        .background {
            vorm.fill(Color.kaart)
                .overlay { vorm.fill(Color.accentColor.opacity(aanBeurt ? 0.11 : 0)) }
                .overlay { vorm.strokeBorder(Color.accentColor, lineWidth: aanBeurt ? 2.5 : 0) }
                .animation(minderBeweging ? nil : .easeInOut(duration: 0.18), value: aanBeurt)
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(aanBeurt ? .isSelected : [])
    }

    private var restGrootte: CGFloat {
        if compact { return klein ? 32 : 46 }
        return smal ? 74 : 92
    }

    private var gemiddeldeRegel: some View {
        HStack {
            Text("gem. \(Opmaak.gemiddelde(gemiddelde))")
            Spacer(minLength: 4)
            if let laatste, !compact {
                Text(laatste.bust ? "bust" : "vorige \(laatste.score)")
                    .foregroundStyle(laatste.bust ? Color.red : Color.secondary)
            }
        }
        .font(.footnote.weight(.medium))
        .minimumScaleFactor(0.8)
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
                .overlay { Capsule().strokeBorder(Color.secondary.opacity(0.35), lineWidth: 1) }
                .foregroundStyle(.secondary)
                .accessibilityLabel("Dartbot gooide \(pijlen.joined(separator: ", ")): \(bust ? "bust" : "\(score)")")
        case .leeg:
            // Houdt de hoogte gelijk, zodat de kaart niet verspringt.
            Text(" ").font(.callout.weight(.semibold)).padding(.vertical, 4)
        }
    }

    /// De lettergroottes die de tip-rij kan krijgen, van groot naar klein. De hele rij krijgt er één (`ViewThatFits`).
    private var tipFonts: [Font] {
        if !aanBeurt { return compact ? [.caption.bold()] : [.callout.bold(), .caption.bold()] }
        if klein { return [.footnote.weight(.semibold)] }
        if compact { return [.headline.weight(.semibold), .subheadline.weight(.semibold), .footnote.weight(.semibold)] }
        return [.title3.weight(.semibold), .headline.weight(.semibold), .callout.weight(.semibold)]
    }

    /// Vaste hoogte van de tip-rij, voor de actieve en de andere kaart even hoog.
    private var tipHoogte: CGFloat {
        if klein { return 24 }
        return compact ? 30 : 38
    }

    private func tipRij(_ pijlen: [String], font: Font) -> some View {
        HStack(spacing: 4) {
            ForEach(pijlen.indices, id: \.self) { index in
                Text(pijlen[index])
                    .font(font)
                    .monospacedDigit()
                    .lineLimit(1)
                    .fixedSize()
                    .padding(.horizontal, aanBeurt ? 8 : 6)
                    .padding(.vertical, aanBeurt ? (compact ? 3 : 6) : (compact ? 2 : 4))
                    .background(Color.accentColor.opacity(0.12), in: RoundedRectangle(cornerRadius: 7))
            }
        }
    }

    private var tip: some View {
        let advies = isIn ? Uitgooi.advies(rest, over: resterendePijlen) : nil
        let pijlen = advies?.vakjes ?? [isIn ? "–" : "Nog niet in"]
        let fonts = tipFonts
        return ViewThatFits(in: .horizontal) {
            tipRij(pijlen, font: fonts[0])
            tipRij(pijlen, font: fonts[min(1, fonts.count - 1)])
            tipRij(pijlen, font: fonts[min(2, fonts.count - 1)])
        }
        .frame(maxWidth: .infinity, minHeight: tipHoogte, maxHeight: tipHoogte, alignment: .leading)
        .foregroundStyle(aanBeurt ? Color.primary : Color.secondary)
        .padding(.top, compact ? 1 : 3)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(advies?.omschrijving ?? "Nog niet in")
        .opacity(isIn && advies == nil ? 0 : 1)
        .accessibilityHidden(isIn && advies == nil)
    }
}

private extension Uitgooi.Advies {
    var vakjes: [String] {
        switch self {
        case .finish(let route): return route
        case .klaarzetten(let pijl, let over): return ["\(pijl) → \(over)"]
        }
    }

    var omschrijving: String {
        switch self {
        case .finish(let route): return "Uitgooi: \(route.joined(separator: ", "))"
        case .klaarzetten(let pijl, let over): return "Klaarzetten met \(pijl), dan blijft \(over) over"
        }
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
    let kies: (Int) -> Void

    var body: some View {
        VStack(spacing: 4) {
            rij([26, 41, 45, 60, 81])
            rij([85, 100, 140, 180])
        }
    }

    private func rij(_ scores: [Int]) -> some View {
        HStack(spacing: 6) {
            ForEach(scores, id: \.self) { t in
                Button {
                    kies(t)
                } label: {
                    Text("\(t)")
                        .font(.headline).monospacedDigit()
                        .lineLimit(1).minimumScaleFactor(0.7)
                        .frame(maxWidth: .infinity, minHeight: 44, maxHeight: 44)
                        .background(Color.vlak, in: RoundedRectangle(cornerRadius: KaartHoek.binnen))
                }
                .foregroundStyle(.primary)
                .buttonStyle(DrukStijl())
                .accessibilityLabel("\(t) punten gooien")
                .accessibilityIdentifier("snel\(t)")
            }
        }
    }
}

/// Groot cijferblok dat de rest van het scherm vult.
struct Cijferblok: View {
    let okLabel: String
    /// Bij een lege invoer is OK neutraal (geen groen), zodat een misklik minder opvalt.
    var okNeutraal = false
    /// Is de invoer leeg en kan er iets terug, dan is de wis-toets een terug-toets.
    var terugActief = false
    /// De wis-toets is nog in rust (na het laatste cijfer, OK of ongedaan): hij doet niets en staat gedimd.
    var wisGedimd = false
    var terugLabel = "Laatste beurt terugdraaien"
    let tik: (Int) -> Void
    let wis: () -> Void
    var terug: () -> Void = {}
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
                if terugActief {
                    terugToets
                } else {
                    toets(Image(systemName: "delete.left"), id: "toetsWis", label: "Wis") { wis() }
                        .opacity(wisGedimd ? 0.4 : 1)
                }
                toets(Text("0"), id: "toets0") { tik(0) }
                Button(action: ok) {
                    Text(okLabel)
                        .font(.system(size: okLabel == "OK" ? 26 : 20, weight: .bold, design: .rounded))
                        .lineLimit(1).minimumScaleFactor(0.5)
                        .padding(.horizontal, 4)
                        .foregroundStyle(okNeutraal ? Color.primary : Color.white)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .background(okNeutraal ? Color.kaart : Color.knopGroen,
                                    in: RoundedRectangle(cornerRadius: KaartHoek.binnen, style: .continuous))
                        .overlay { okRand }
                }
                .buttonStyle(DrukStijl())
                .accessibilityIdentifier("toetsOK")
                .accessibilityLabel(okNeutraal ? "Nul gooien" : "Bevestig")
            }
        }
        .frame(maxHeight: .infinity)
    }

    /// Een fijne groene rand zolang OK neutraal is, zodat hij niet op een cijfertoets lijkt.
    @ViewBuilder private var okRand: some View {
        if okNeutraal {
            RoundedRectangle(cornerRadius: KaartHoek.binnen, style: .continuous)
                .strokeBorder(Color.knopGroen.opacity(0.5), lineWidth: 1.5)
        }
    }

    /// De terug-toets ziet er duidelijk anders uit dan wis: een gekleurd pijltje met het woord "Terug".
    private var terugToets: some View {
        Button(action: terug) {
            VStack(spacing: 2) {
                Image(systemName: "arrow.uturn.backward")
                    .font(.system(size: 26, weight: .semibold, design: .rounded))
                Text("Terug")
                    .font(.system(size: 13, weight: .semibold, design: .rounded))
            }
            .foregroundStyle(Color.knopGroen)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color.kaart, in: RoundedRectangle(cornerRadius: KaartHoek.binnen, style: .continuous))
        }
        .buttonStyle(DrukStijl())
        .frame(minHeight: 48)
        .accessibilityIdentifier("toetsTerug")
        .accessibilityLabel(terugLabel)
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
