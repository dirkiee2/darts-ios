import SwiftUI
import SwiftData
import UIKit

struct StartScherm: View {
    @Environment(SpelModel.self) private var model
    @Environment(CricketModel.self) private var cricketModel
    @Environment(KillerModel.self) private var killerModel
    @Environment(ToernooiModel.self) private var toernooiModel
    @Environment(BordenModel.self) private var borden
    @Environment(BordenUitslagBewaarder.self) private var bordenBewaarder
    @Environment(\.modelContext) private var context
    @Environment(\.opslagWerkt) private var opslagWerkt
    @Query(StartVragen.uitslagen) private var uitslagen: [Uitslag]
    @Query(StartVragen.toernooien) private var toernooien: [ToernooiUitslag]
    let voorkeuren: Voorkeuren

    @State private var toonNieuw = false
    @State private var vraagOpenPotje = false
    @State private var startNaVenster = false
    @State private var toonSpel = false
    @State private var toonCricket = false
    @State private var toonKiller = false
    @State private var toonNieuwKiller = false
    @State private var killerNaVenster = false
    @State private var killerVolgt = false
    @State private var cricketNaVenster = false
    @State private var toonProefUitslag = false
    @State private var proefUitslagCricket = true
    @State private var toonUitslagen = false
    @State private var teVerwijderen: UitslagItem?
    @State private var toonStatistieken = false
    @State private var toonGegevens = false
    @State private var toonOver = false
    @State private var proefPrivacy = false
    @State private var toonToernooi = false
    @State private var toonNieuwToernooi = false
    @State private var toernooiNaVenster = false
    @State private var eindToernooi: Toernooi?
    @State private var toonMeedoen = false
    @State private var meedoenNaVenster = false
    @State private var vraagEigenToernooi = false
    @State private var toonOefenen = false
    @State private var proefOefening: String?
    @State private var statistiekNaam: String?
    @State private var toernooiBewaarMislukt = false
    /// Een nieuw potje (of meedoen) ging niet door omdat het vorige niet bewaard kon worden.
    @State private var startBewaarMislukt = false
    @State private var meldNaVenster = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    let vorige = vorigPotje
                    HStack {
                        Text("Darts").font(.largeTitle.bold()).accessibilityAddTraits(.isHeader)
                        Spacer()
                        if openPotje != nil || toernooi != nil || !uitslagen.isEmpty || !toernooien.isEmpty {
                            Dartbord().frame(width: 40, height: 40)
                        }
                    }
                    if !opslagWerkt { GeenOpslagKaart() }
                    if BewaarMelding.gedeeld.wacht {
                        WachtendeUitslagKaart { Bewaren.probeerOpnieuw(context) }
                    }
                    if let spel = model.spel {
                        let stand = spel.stand
                        let vorm = "\(spel.instellingen.startScore)" + (spel.instellingen.doubleIn ? " double-in" : "")
                        VerderKaart(spelvorm: "\(vorm) · Leg \(stand.legNummer + 1)",
                                    namen: spel.instellingen.spelers, scores: stand.rest,
                                    aanBeurt: stand.aanBeurt, winnaar: stand.winnaar) { toonSpel = true }
                    }
                    if let cricket = cricketModel.spel {
                        let stand = cricket.stand
                        VerderKaart(spelvorm: "Cricket · Leg \(stand.legs.reduce(0, +) + 1)",
                                    namen: cricket.instellingen.spelers, scores: stand.punten,
                                    aanBeurt: stand.aanBeurt, winnaar: stand.winnaar) { toonCricket = true }
                    }
                    if let killer = killerModel.spel {
                        let stand = killer.stand
                        VerderKaart(spelvorm: "Killer",
                                    namen: killer.instellingen.spelers, scores: stand.levens,
                                    aanBeurt: stand.aanBeurt, winnaar: stand.winnaar) { toonKiller = true }
                    }
                    if let t = toernooi {
                        VerderToernooiKaart(toernooi: t, meedoen: borden.rol == .deelnemer,
                                            klaar: borden.toernooiKlaar(t)) {
                            if borden.toernooiKlaar(t) { eindToernooi = t } else { openToernooi() }
                        }
                    } else if borden.rol == .deelnemer {
                        // Net meegedaan: de leider heeft de toestand nog niet gestuurd.
                        VerderToernooiKaart(toernooi: nil, meedoen: true) { openToernooi() }
                    } else if let eind = borden.laatsteEindstand {
                        VerderToernooiKaart(toernooi: eind, meedoen: true) { eindToernooi = eind }
                    }
                    if let vorige {
                        NogEenKeerKaart(potje: vorige) { nogEenKeer(vorige) }
                    }
                    if openPotje == nil && toernooi == nil && borden.rol == .geen && borden.laatsteEindstand == nil && vorige == nil {
                        nieuwPotje.buttonStyle(.borderedProminent).tint(Color.knopGroen)
                    } else {
                        nieuwPotje.buttonStyle(.bordered)
                    }
                    if borden.rol == .geen { meedoenKnop }

                    StartTegels(tegels: [
                        StartTegel(titel: "Toernooi", symbool: "trophy",
                                   id: "tegelToernooi") { openToernooi() },
                        StartTegel(titel: "Killer", symbool: "scope",
                                   id: "tegelKiller") { nieuwKiller() },
                        StartTegel(titel: "Oefenen", symbool: "target",
                                   id: "tegelOefenen") { toonOefenen = true },
                        StartTegel(titel: "Statistieken", symbool: "chart.line.uptrend.xyaxis",
                                   id: "tegelStatistieken") { toonStatistieken = true },
                    ])

                    laatsteUitslagen
                        .modifier(VerwijderUitslag(keuze: $teVerwijderen))
                    gegevensRij
                }
                .padding()
            }
            .dartsAchtergrond()
            .navigationTitle("Darts")
            .toolbarVisibility(.hidden, for: .navigationBar)
            .openPotjeVraag(isPresented: $vraagOpenPotje, open: openPotje) {
                // Het oude potje blijft bewaard tot het nieuwe echt start (Annuleer in het venster houdt het).
                if killerVolgt { toonNieuwKiller = true } else { toonNieuw = true }
            }
            .navigationDestination(for: UitslagItem.self) { UitslagBestemming(item: $0) }
            .navigationDestination(isPresented: $toonUitslagen) { UitslagenScherm() }
            .navigationDestination(isPresented: $toonProefUitslag) { ProefUitslag(cricket: proefUitslagCricket) }
            .navigationDestination(isPresented: $toonGegevens) { GegevensScherm() }
            .navigationDestination(isPresented: $toonOver) { OverScherm(proefPrivacy: proefPrivacy) }
            .navigationDestination(isPresented: $toonStatistieken) { StatistiekenScherm(naam: statistiekNaam) }
            .navigationDestination(isPresented: $toonOefenen) {
                OefenenScherm(voorkeuren: voorkeuren, proefRoute: proefOefening)
            }
            .navigationDestination(isPresented: $toonToernooi) {
                ToernooiScherm(openSpel: { toonSpel = true }, toonEinde: { eindToernooi = toernooi })
            }
            .sheet(isPresented: $toonNieuwToernooi, onDismiss: {
                if toernooiNaVenster {
                    toernooiNaVenster = false
                    toonToernooi = true
                }
            }) {
                NieuwToernooiScherm(voorkeuren: voorkeuren) { t, opBorden in
                    if opBorden { borden.begin(t) } else { toernooiModel.begin(t); borden.wisEindstand() }
                    toernooiNaVenster = true
                }
            }
            .sheet(item: $eindToernooi) { t in
                ToernooiEindeScherm(toernooi: t, klaar: { rondAf(t) }, terug: { eindToernooi = nil })
                    .bewaarMislukt($toernooiBewaarMislukt)
            }
            .sheet(isPresented: $toonNieuw, onDismiss: {
                if startNaVenster {
                    startNaVenster = false
                    toonSpel = true
                }
                if cricketNaVenster {
                    cricketNaVenster = false
                    toonCricket = true
                }
                meldNaStart()
            }) {
                NieuwPotjeScherm(voorkeuren: voorkeuren, start: { instellingen in
                    let gestart = OpenPotje.startX01(instellingen, x01: model, cricket: cricketModel, killer: killerModel,
                                                     toernooi: toernooiModel, context: context, borden: borden)
                    guard gestart else {
                        meldNaVenster = true
                        return
                    }
                    voorkeuren.bewaarLaatste(instellingen)
                    startNaVenster = true
                }, startCricket: { instellingen in
                    let gestart = OpenPotje.startCricket(instellingen, x01: model, cricket: cricketModel, killer: killerModel,
                                                         toernooi: toernooiModel, context: context, borden: borden)
                    guard gestart else {
                        meldNaVenster = true
                        return
                    }
                    voorkeuren.bewaarLaatste(instellingen)
                    cricketNaVenster = true
                })
            }
            .sheet(isPresented: $toonNieuwKiller, onDismiss: {
                if killerNaVenster {
                    killerNaVenster = false
                    toonKiller = true
                }
                meldNaStart()
            }) {
                NieuwKillerScherm(voorkeuren: voorkeuren) { instellingen in
                    let gestart = OpenPotje.startKiller(instellingen, x01: model, cricket: cricketModel,
                                                        killer: killerModel, toernooi: toernooiModel,
                                                        context: context, borden: borden)
                    if gestart { killerNaVenster = true } else { meldNaVenster = true }
                }
            }
            .fullScreenCover(isPresented: $toonCricket) {
                CricketScherm()
            }
            .fullScreenCover(isPresented: $toonKiller) {
                KillerScherm()
            }
            .fullScreenCover(isPresented: $toonSpel, onDismiss: {
                // Was dit de laatste wedstrijd van het toernooi? Dan meteen de eindstand.
                if let t = toernooi, borden.toernooiKlaar(t) { eindToernooi = t }
            }) {
                SpelScherm()
            }
            .task { opstartScherm() }
        }
        .modifier(MeedoenBlad(toon: $toonMeedoen, naVenster: $meedoenNaVenster, openToernooi: { toonToernooi = true }))
        .bordenMelding(borden)
        .bewaarMislukt($startBewaarMislukt)
        .confirmationDialog("Je eigen toernooi stoppen?", isPresented: $vraagEigenToernooi, titleVisibility: .visible) {
            Button("Stoppen en meedoen", role: .destructive) { stopEigenEnMeedoen() }
                .accessibilityIdentifier("stoppenEnMeedoen")
            Button("Annuleer", role: .cancel) {}
        } message: {
            Text("Om mee te doen stopt het toernooi op deze telefoon. Gespeelde potjes blijven in je statistieken.")
        }
        .onChange(of: borden.toestand?.volgnummer, initial: true) { _, _ in bewaarBordenUitslagen() }
        .onChange(of: borden.rol, initial: true) { oud, nieuw in houdSchermAan(oud, nieuw) }
    }

    /// Ging het nieuwe potje niet door, dan pas melden als het venster dicht is.
    private func meldNaStart() {
        guard meldNaVenster else { return }
        meldNaVenster = false
        startBewaarMislukt = true
    }

    /// Het toernooi dat getoond wordt: bij meedoen op een ander bord komt het van de leider.
    private var toernooi: Toernooi? { borden.schermToernooi(toernooiModel.toernooi) }

    /// De leider bewaart de potjes van alle borden, zodat zijn statistieken kloppen.
    private func bewaarBordenUitslagen() {
        guard borden.rol == .leider, let echt = borden.toestand?.toernooi else { return }
        bordenBewaarder.bewaar(echt, in: context)
    }

    /// Een eigen (gewoon) toernooi gaat eerst dicht; een afgelopen toernooi wordt bewaard zoals bij Klaar.
    private func stopEigenEnMeedoen() {
        guard Afronden.bewaarAfgerondPotje(x01: model, cricket: cricketModel, toernooi: toernooiModel,
                                           context: context, borden: borden) else {
            meldNaVraag()
            return
        }
        if let t = toernooiModel.toernooi {
            if t.klaar, let u = ToernooiUitslag.van(t),
               !Bewaren.voer(context, bijFout: .terugdraaien, { context.insert(u) }) {
                // Niets kwijtraken: het toernooi blijft staan.
                meldNaVraag()
                return
            }
            if model.toernooiWedstrijd != nil { model.stop() }
            toernooiModel.stop()
        }
        // De vraag moet eerst weg zijn voordat het blad kan verschijnen.
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(450))
            toonMeedoen = true
        }
    }

    /// De vraag moet eerst weg zijn voordat de melding kan verschijnen.
    private func meldNaVraag() {
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(450))
            startBewaarMislukt = true
        }
    }

    /// Onderaan: naar de schermen Back-up en iCloud en Over Darts, samen in één kaart.
    private var gegevensRij: some View {
        VStack(spacing: 0) {
            onderRij("Back-up en iCloud", symbool: "icloud", id: "gegevensKnop") { toonGegevens = true }
            Divider().padding(.leading, 58)
            onderRij("Over Darts", symbool: "info.circle", id: "overKnop") {
                proefPrivacy = false
                toonOver = true
            }
        }
        .background(Color.kaart, in: RoundedRectangle(cornerRadius: KaartHoek.buiten, style: .continuous))
    }

    private func onderRij(_ titel: String, symbool: String, id: String, actie: @escaping () -> Void) -> some View {
        Button(action: actie) {
            HStack(spacing: 14) {
                Image(systemName: symbool)
                    .font(.title3)
                    .foregroundStyle(Color.accentColor)
                    .frame(width: 28)
                    .accessibilityHidden(true)
                Text(titel).font(.headline)
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.tertiary)
                    .accessibilityHidden(true)
            }
            .foregroundStyle(.primary)
            .padding(16)
            .contentShape(Rectangle())
        }
        .buttonStyle(DrukStijl())
        .accessibilityIdentifier(id)
    }

    private var meedoenKnop: some View {
        Button {
            if toernooiModel.toernooi != nil { vraagEigenToernooi = true } else { toonMeedoen = true }
        } label: {
            Label("Meedoen met een toernooi", systemImage: "person.2.wave.2")
                .font(.headline)
                .frame(maxWidth: .infinity)
        }
        .buttonStyle(.bordered)
        .buttonBorderShape(.capsule)
        .controlSize(.large)
        .accessibilityIdentifier("meedoenToernooi")
    }

    /// De leider van een toernooi op meerdere borden houdt zijn scherm aan, zodat hij bereikbaar blijft.
    private func houdSchermAan(_ oud: BordRol, _ nieuw: BordRol) {
        if nieuw == .leider {
            UIApplication.shared.isIdleTimerDisabled = true
        } else if oud == .leider {
            UIApplication.shared.isIdleTimerDisabled = false
        }
    }

    private var nieuwPotje: some View {
        Button {
            killerVolgt = false
            stopAfgelopenKiller()
            if openPotje != nil { vraagOpenPotje = true } else { toonNieuw = true }
        } label: {
            Label("Nieuw potje", systemImage: "plus")
                .font(.headline)
                .frame(maxWidth: .infinity)
        }
        .buttonBorderShape(.capsule)
        .controlSize(.large)
        .accessibilityIdentifier("nieuwPotje")
    }

    /// Het potje dat nu openstaat (X01 of Cricket), voor de vraag of dat gestopt mag worden.
    private var openPotje: OpenPotje? {
        OpenPotje.huidig(x01: model.spel, cricket: cricketModel.spel, killer: killerModel.spel)
    }

    /// Het vorige gewone potje, alleen als er niets openstaat (dan staat bovenaan "Nog een keer").
    private var vorigPotje: LaatstePotje? {
        guard openPotje == nil, toernooi == nil, borden.rol == .geen else { return nil }
        return voorkeuren.laatstePotje
    }

    /// Begint met één tik hetzelfde potje; de beginner schuift een speler op en wordt zo ook bewaard.
    private func nogEenKeer(_ vorige: LaatstePotje) {
        switch vorige.volgende {
        case .x01(let i):
            guard OpenPotje.startX01(i, x01: model, cricket: cricketModel, killer: killerModel,
                                     toernooi: toernooiModel, context: context, borden: borden) else {
                startBewaarMislukt = true
                return
            }
            voorkeuren.bewaarLaatste(i)
            toonSpel = true
        case .cricket(let i):
            guard OpenPotje.startCricket(i, x01: model, cricket: cricketModel, killer: killerModel,
                                         toernooi: toernooiModel, context: context, borden: borden) else {
                startBewaarMislukt = true
                return
            }
            voorkeuren.bewaarLaatste(i)
            toonCricket = true
        }
    }

    /// Een afgelopen Killer-potje bewaart niets en hoeft dus geen vraag: gewoon opruimen.
    private func stopAfgelopenKiller() {
        guard let k = killerModel.spel, k.stand.winnaar != nil else { return }
        guard model.spel == nil, cricketModel.spel == nil else { return }
        killerModel.stop()
    }

    /// Het venster om een Killer-potje in te stellen; staat er nog een potje open, dan eerst de vraag.
    private func nieuwKiller() {
        killerVolgt = true
        stopAfgelopenKiller()
        if openPotje != nil { vraagOpenPotje = true } else { toonNieuwKiller = true }
    }

    /// Het toernooi dat loopt, of het venster om er een te beginnen.
    private func openToernooi() {
        if toernooi != nil || borden.rol != .geen { toonToernooi = true } else { toonNieuwToernooi = true }
    }

    /// "Klaar" op het eindscherm: de uitslag bewaren en het toernooi sluiten.
    private func rondAf(_ t: Toernooi) {
        // Een tweede tik tijdens het wegschuiven mag niets meer doen.
        guard toernooi?.id == t.id else {
            // Het toernooi is al weg (de leider sloot het): alleen dit scherm sluiten.
            eindToernooi = nil
            toonToernooi = false
            borden.wisEindstand()
            return
        }
        if borden.rol == .deelnemer {
            // Alleen de leider bewaart de uitslag.
            eindToernooi = nil
            toonToernooi = false
            borden.verlaat()
            return
        }
        if let u = ToernooiUitslag.van(t),
           !Bewaren.voer(context, bijFout: .terugdraaien, { context.insert(u) }) {
            // Niets kwijtraken: het toernooi blijft open op het eindscherm.
            toernooiBewaarMislukt = true
            return
        }
        eindToernooi = nil
        toonToernooi = false
        if borden.rol == .leider, let echt = borden.toestand?.toernooi { bordenBewaarder.bewaar(echt, in: context) }
        // Eerst de borden stoppen: anders haalt de volgende start van de app het toernooi weer terug.
        borden.stopToernooi()
        toernooiModel.stop()
    }

    private var laatsteUitslagen: some View {
        let items = UitslagItem.lijst(uitslagen, toernooien, lopend: toernooi?.id)
        return VStack(alignment: .leading, spacing: 16) {
            if items.isEmpty {
                if openPotje == nil && toernooi == nil {
                    VStack(spacing: 10) {
                        Dartbord()
                            .frame(width: 138, height: 138)
                            .padding(.bottom, 12)
                        Text("Klaar voor je eerste potje?").font(.title3.bold())
                        Text("Speel alleen, met vrienden of tegen Dartbot. Je uitslagen verschijnen hier.")
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: 290)
                    }
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
                    .padding(.top, 40)
                }
            } else {
                HStack(alignment: .firstTextBaseline) {
                    Bovenkop("Laatste uitslagen")
                    Spacer()
                    Button("Alles") { toonUitslagen = true }
                }
                .padding(.top, 8)
                VStack(spacing: 0) {
                    ForEach(Array(items.prefix(5).enumerated()), id: \.element.id) { i, item in
                        if i > 0 { Divider().padding(.leading, 16) }
                        NavigationLink(value: item) {
                            UitslagItemRij(item: item).padding(.horizontal, 16).padding(.vertical, 12)
                        }
                        .buttonStyle(DrukStijl())
                        .accessibilityIdentifier("laatsteUitslag\(i)")
                        .contextMenu {
                            Button(role: .destructive) {
                                teVerwijderen = item
                            } label: {
                                Label("Verwijderen", systemImage: "trash")
                            }
                        }
                    }
                }
                .background(Color.kaart, in: RoundedRectangle(cornerRadius: KaartHoek.buiten, style: .continuous))
            }
        }
    }

    /// Voor tests en schermafbeeldingen: `-dartsScherm spel|cricket|killer|killer-nieuw|nieuw|nieuw-bot|nieuw-vier|nieuw-cricket|nieuw-cricket-bot|uitslag|uitslag-cricket|uitslagen|statistieken|statistieken-cricket|gegevens|over|privacy|toernooi|toernooinieuw|toernooieinde|meedoen|meedoen-leeg|oefenen|oefen-bobs27|oefen-shanghai|oefen-halveit`.
    private func opstartScherm() {
        switch UserDefaults.standard.string(forKey: "dartsScherm") {
        case "spel": toonSpel = model.spel != nil
        case "cricket": toonCricket = cricketModel.bezig
        case "killer": toonKiller = killerModel.bezig
        case "killer-nieuw": toonNieuwKiller = true
        case "nieuw-cricket": toonNieuw = true
        case "uitslag-cricket": toonProefUitslag = true
        case "uitslag":
            proefUitslagCricket = false
            toonProefUitslag = true
        case "nieuw", "nieuw-bot", "nieuw-vier", "nieuw-cricket-bot": toonNieuw = true
        case "uitslagen": toonUitslagen = true
        case "statistieken": toonStatistieken = true
        case "gegevens": toonGegevens = true
        case "over": toonOver = true
        case "privacy":
            proefPrivacy = true
            toonOver = true
        case "toernooi": toonToernooi = toernooi != nil
        case "meedoen", "meedoen-leeg": toonMeedoen = true
        case "toernooinieuw": toonNieuwToernooi = true
        case "toernooieinde": eindToernooi = toernooi
        case "oefenen": toonOefenen = true
        case "statistieken-cricket":
            statistiekNaam = "Klaas"
            toonStatistieken = true
        case "statistieken-oefenen":
            statistiekNaam = "Wim"
            toonStatistieken = true
        case let route? where route.hasPrefix("oefen-"):
            proefOefening = route
            toonOefenen = true
        default: break
        }
    }
}

/// Lichte vragen voor het beginscherm: alleen de nieuwste uitslagen, niet alles.
/// Toernooipotjes staan niet in de lijst, daarom 60 potjes voor de 5 regels.
enum StartVragen {
    static var uitslagen: FetchDescriptor<Uitslag> {
        var vraag = FetchDescriptor<Uitslag>(sortBy: [SortDescriptor(\Uitslag.datum, order: .reverse)])
        vraag.fetchLimit = 60
        return vraag
    }

    static var toernooien: FetchDescriptor<ToernooiUitslag> {
        var vraag = FetchDescriptor<ToernooiUitslag>(sortBy: [SortDescriptor(\ToernooiUitslag.datum, order: .reverse)])
        vraag.fetchLimit = 6
        return vraag
    }
}

/// Kaart bovenaan als er niets openstaat: hetzelfde potje als de vorige keer, met één tik.
private struct NogEenKeerKaart: View {
    let potje: LaatstePotje
    let actie: () -> Void

    var body: some View {
        VStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Vorig potje")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.secondary)
                Text(potje.spelers.joined(separator: " – "))
                    .font(.headline)
                    .lineLimit(2)
                Text(potje.spelvorm)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
            Button(action: actie) {
                Label("Nog een keer", systemImage: "arrow.clockwise")
                    .font(.headline)
                    .frame(maxWidth: .infinity, minHeight: 48)
                    .foregroundStyle(Color.white)
                    .background(Color.knopGroen, in: Capsule())
                    .contentShape(Capsule())
            }
            .buttonStyle(DrukStijl())
            .accessibilityLabel("Nog een keer")
            .accessibilityIdentifier("nogEenKeerStart")
        }
        .kaartStijl()
        .accessibilityElement(children: .contain)
    }
}

/// Eén hervatknop met de actuele stand, ook voor Cricket en Killer (daar zijn de scores de levens).
private struct VerderKaart: View {
    let spelvorm: String
    let namen: [String]
    let scores: [Int]
    let aanBeurt: Int
    let winnaar: Int?
    let actie: () -> Void
    @Environment(\.dynamicTypeSize) private var tekstgrootte

    var body: some View {
        Button(action: actie) {
            VStack(spacing: 14) {
                HStack {
                    Text(spelvorm).foregroundStyle(.secondary)
                    Spacer()
                    Text(winnaar.map { "\(namen[$0]) wint" } ?? "\(namen[aanBeurt]) gooit")
                        .foregroundStyle(Color.accentColor)
                }
                .font(.subheadline.weight(.semibold))
                if winnaar == nil {
                    spelers
                }
                Label(winnaar == nil ? "Verder spelen" : "Bekijk uitslag",
                      systemImage: winnaar == nil ? "play.fill" : "trophy.fill")
                    .font(.headline)
                    .frame(maxWidth: .infinity, minHeight: 48)
                    .foregroundStyle(Color.white)
                    .background(Color.knopGroen, in: Capsule())
            }
            .kaartStijl()
            .contentShape(Rectangle())
        }
        .buttonStyle(DrukStijl())
        .accessibilityIdentifier("verderSpelen")
    }

    @ViewBuilder private var spelers: some View {
        if namen.count > 4 {
            compacteSpelers
        } else {
            gewoneSpelers
        }
    }

    /// Vanaf 5 spelers: twee kolommen met naam en score, zodat de kaart laag blijft.
    private var compacteSpelers: some View {
        let kolommen = [GridItem(.flexible(), spacing: 16), GridItem(.flexible(), spacing: 16)]
        return LazyVGrid(columns: kolommen, spacing: 6) {
            ForEach(namen.indices, id: \.self) { i in
                HStack {
                    Text(namen[i]).font(.subheadline.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.75)
                    Spacer(minLength: 4)
                    Text("\(scores[i])")
                        .font(.system(size: 20, weight: .bold, design: .rounded))
                        .monospacedDigit()
                }
                .foregroundStyle(i == aanBeurt ? Color.accentColor : Color.primary)
            }
        }
    }

    private var gewoneSpelers: some View {
        let naastElkaar = namen.count == 2 && tekstgrootte < .xxLarge
        let layout = naastElkaar ? AnyLayout(HStackLayout(spacing: 12)) : AnyLayout(VStackLayout(spacing: 6))
        return layout {
            ForEach(namen.indices, id: \.self) { i in
                let kolom = naastElkaar ? AnyLayout(VStackLayout(spacing: 2)) : AnyLayout(HStackLayout())
                kolom {
                    Text(namen[i]).font(.headline).lineLimit(1).minimumScaleFactor(0.75)
                    if !naastElkaar { Spacer() }
                    Text("\(scores[i])")
                        .font(.system(size: naastElkaar ? 48 : 30, weight: .bold, design: .rounded))
                        .monospacedDigit()
                }
                .frame(maxWidth: .infinity)
                .foregroundStyle(i == aanBeurt ? Color.accentColor : Color.primary)
            }
        }
    }
}

/// Kaart onder "Verder spelen" als er een toernooi loopt.
struct VerderToernooiKaart: View {
    /// Nil: net meegedaan, de leider heeft de stand nog niet gestuurd.
    let toernooi: Toernooi?
    /// Deze telefoon doet mee aan het toernooi van een andere telefoon.
    var meedoen = false
    /// Afgelopen; standaard zoals het toernooi zelf (bij meerdere borden pas als er niets meer gespeeld wordt).
    var klaar: Bool?
    let actie: () -> Void

    var body: some View {
        Button(action: actie) {
            VStack(spacing: 14) {
                HStack(spacing: 12) {
                    Image(systemName: "trophy").font(.title2).foregroundStyle(Color.accentColor)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(titel).font(.headline)
                        Text(ondertitel).font(.subheadline).foregroundStyle(.secondary).lineLimit(1)
                        Text(voortgang).font(.footnote).foregroundStyle(.secondary)
                    }
                    Spacer(minLength: 8)
                }
                Label(afgelopen ? "Bekijk uitslag" : "Verder spelen",
                      systemImage: afgelopen ? "trophy.fill" : "play.fill")
                    .font(.headline)
                    .frame(maxWidth: .infinity, minHeight: 48)
                    .foregroundStyle(Color.white)
                    .background(Color.knopGroen, in: Capsule())
            }
            .kaartStijl()
            .contentShape(Rectangle())
        }
        .buttonStyle(DrukStijl())
        .tint(.primary)
        .accessibilityIdentifier("verderToernooi")
    }

    private var afgelopen: Bool { klaar ?? toernooi?.klaar ?? false }

    private var titel: String {
        if afgelopen { return "Toernooi afgelopen" }
        return meedoen ? "Toernooi (meedoen)" : "Toernooi"
    }

    private var ondertitel: String {
        if afgelopen { return "Afgelopen – bekijk de eindstand" }
        guard let toernooi else { return "Verbinden met het toernooi…" }
        guard let w = toernooi.volgende else { return "" }
        return "Volgende: " + ToernooiTekst.namen(toernooi, w)
    }

    private var voortgang: String {
        guard let toernooi else { return "" }
        let poule = toernooi.wedstrijden.filter { $0.fase == .poule }
        let gespeeld = poule.filter(\.gespeeld).count
        return "\(gespeeld) van \(poule.count) poulepotjes gespeeld"
    }
}

/// Welk potje er openstaat, voor de vraag of dat gestopt mag worden.
struct OpenPotje {
    enum Soort { case x01, cricket, killer }

    let namen: [String]
    let soort: Soort

    var cricket: Bool { soort == .cricket }

    /// Er staat hooguit één potje open: een nieuw potje vervangt de andere soorten.
    /// Kan het vorige afgelopen potje niet bewaard worden, dan blijft het staan en begint er niets (`false`).
    /// Killer komt niet in de uitslagen, dus `Afronden` hoeft er niets voor te bewaren.
    @MainActor @discardableResult
    static func startX01(_ i: Instellingen, x01: SpelModel, cricket: CricketModel, killer: KillerModel,
                         toernooi: ToernooiModel, context: ModelContext, borden: BordenModel? = nil) -> Bool {
        guard Afronden.bewaarAfgerondPotje(x01: x01, cricket: cricket, toernooi: toernooi, context: context,
                                           borden: borden) else { return false }
        cricket.stop()
        killer.stop()
        x01.start(i)
        return true
    }

    @MainActor @discardableResult
    static func startCricket(_ i: CricketInstellingen, x01: SpelModel, cricket: CricketModel, killer: KillerModel,
                             toernooi: ToernooiModel, context: ModelContext, borden: BordenModel? = nil) -> Bool {
        guard Afronden.bewaarAfgerondPotje(x01: x01, cricket: cricket, toernooi: toernooi, context: context,
                                           borden: borden) else { return false }
        x01.stop()
        killer.stop()
        cricket.start(i)
        return true
    }

    @MainActor @discardableResult
    static func startKiller(_ i: KillerInstellingen, x01: SpelModel, cricket: CricketModel, killer: KillerModel,
                            toernooi: ToernooiModel, context: ModelContext, borden: BordenModel? = nil) -> Bool {
        guard Afronden.bewaarAfgerondPotje(x01: x01, cricket: cricket, toernooi: toernooi, context: context,
                                           borden: borden) else { return false }
        x01.stop()
        cricket.stop()
        killer.start(i)
        return true
    }

    static func huidig(x01: Spel?, cricket: CricketSpel?, killer: KillerSpel?) -> OpenPotje? {
        if let x01 { return OpenPotje(namen: x01.instellingen.spelers, soort: .x01) }
        if let cricket { return OpenPotje(namen: cricket.instellingen.spelers, soort: .cricket) }
        if let killer { return OpenPotje(namen: killer.instellingen.spelers, soort: .killer) }
        return nil
    }
}

/// "Er staat nog een potje open": vraagt of dat potje gestopt mag worden voordat er een nieuw begint.
struct OpenPotjeVraag: ViewModifier {
    @Binding var isPresented: Bool
    let open: OpenPotje?
    let stoppen: () -> Void

    func body(content: Content) -> some View {
        content.confirmationDialog("Er staat nog een potje open", isPresented: $isPresented, titleVisibility: .visible) {
            Button("Stoppen en beginnen", role: .destructive, action: stoppen)
                .accessibilityIdentifier("stoppenEnBeginnen")
            Button("Annuleer", role: .cancel) {}
        } message: {
            Text(bericht)
        }
    }

    private var bericht: String {
        let tekst = "\(namen) – dat potje stoppen?"
        switch open?.soort {
        case .cricket: return "Cricket met " + tekst
        case .killer: return "Killer met " + tekst
        default: return tekst
        }
    }

    private var namen: String {
        let lijst = open?.namen ?? []
        guard let laatste = lijst.last, lijst.count > 1 else { return lijst.first ?? "Het potje" }
        return lijst.dropLast().joined(separator: ", ") + " en " + laatste
    }
}

extension View {
    func openPotjeVraag(isPresented: Binding<Bool>, open: OpenPotje?, stoppen: @escaping () -> Void) -> some View {
        modifier(OpenPotjeVraag(isPresented: isPresented, open: open, stoppen: stoppen))
    }
}
