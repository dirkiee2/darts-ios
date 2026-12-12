import SwiftUI
import SwiftData

struct StartScherm: View {
    @Environment(SpelModel.self) private var model
    @Environment(CricketModel.self) private var cricketModel
    @Environment(ToernooiModel.self) private var toernooiModel
    @Environment(\.modelContext) private var context
    @Query(sort: \Uitslag.datum, order: .reverse) private var uitslagen: [Uitslag]
    @Query(sort: \ToernooiUitslag.datum, order: .reverse) private var toernooien: [ToernooiUitslag]
    let voorkeuren: Voorkeuren

    @State private var toonNieuw = false
    @State private var vraagOpenPotje = false
    @State private var startNaVenster = false
    @State private var toonSpel = false
    @State private var toonCricket = false
    @State private var cricketNaVenster = false
    @State private var toonProefUitslag = false
    @State private var proefUitslagCricket = true
    @State private var toonUitslagen = false
    @State private var toonStatistieken = false
    @State private var toonToernooi = false
    @State private var toonNieuwToernooi = false
    @State private var toernooiNaVenster = false
    @State private var eindToernooi: Toernooi?
    @State private var toonOefenen = false
    @State private var proefOefening: String?
    @State private var statistiekNaam: String?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    if let spel = model.spel {
                        VerderKaart(spel: spel) { toonSpel = true }
                    }
                    if let cricket = cricketModel.spel {
                        VerderCricketKaart(spel: cricket) { toonCricket = true }
                    }
                    if let t = toernooiModel.toernooi {
                        VerderToernooiKaart(toernooi: t) {
                            if t.klaar { eindToernooi = t } else { openToernooi() }
                        }
                    }
                    Button {
                        if openPotje != nil { vraagOpenPotje = true } else { toonNieuw = true }
                    } label: {
                        Label("Nieuw potje", systemImage: "plus")
                            .font(.headline)
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .buttonBorderShape(.capsule)
                    .controlSize(.large)
                    .accessibilityIdentifier("nieuwPotje")

                    StartTegels(tegels: [
                        StartTegel(titel: "Toernooi", symbool: "trophy",
                                   id: "tegelToernooi") { openToernooi() },
                        StartTegel(titel: "Oefenen", symbool: "target",
                                   id: "tegelOefenen") { toonOefenen = true },
                        StartTegel(titel: "Statistieken", symbool: "chart.line.uptrend.xyaxis",
                                   id: "tegelStatistieken") { toonStatistieken = true },
                    ])

                    laatsteUitslagen
                }
                .padding()
            }
            .dartsAchtergrond()
            .navigationTitle("Darts")
            .openPotjeVraag(isPresented: $vraagOpenPotje, open: openPotje) {
                // Het oude potje blijft bewaard tot het nieuwe echt start (Annuleer in het venster houdt het).
                toonNieuw = true
            }
            .navigationDestination(for: UitslagItem.self) { UitslagBestemming(item: $0) }
            .navigationDestination(isPresented: $toonUitslagen) { UitslagenScherm() }
            .navigationDestination(isPresented: $toonProefUitslag) { ProefUitslag(cricket: proefUitslagCricket) }
            .navigationDestination(isPresented: $toonStatistieken) { StatistiekenScherm(naam: statistiekNaam) }
            .navigationDestination(isPresented: $toonOefenen) {
                OefenenScherm(voorkeuren: voorkeuren, proefRoute: proefOefening)
            }
            .navigationDestination(isPresented: $toonToernooi) {
                ToernooiScherm(openSpel: { toonSpel = true }, toonEinde: { eindToernooi = toernooiModel.toernooi })
            }
            .sheet(isPresented: $toonNieuwToernooi, onDismiss: {
                if toernooiNaVenster {
                    toernooiNaVenster = false
                    toonToernooi = true
                }
            }) {
                NieuwToernooiScherm(voorkeuren: voorkeuren) { t in
                    toernooiModel.begin(t)
                    toernooiNaVenster = true
                }
            }
            .sheet(item: $eindToernooi) { t in
                ToernooiEindeScherm(toernooi: t, klaar: { rondAf(t) }, terug: { eindToernooi = nil })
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
            }) {
                NieuwPotjeScherm(voorkeuren: voorkeuren, start: { instellingen in
                    OpenPotje.startX01(instellingen, x01: model, cricket: cricketModel,
                                       toernooi: toernooiModel, context: context)
                    startNaVenster = true
                }, startCricket: { instellingen in
                    OpenPotje.startCricket(instellingen, x01: model, cricket: cricketModel,
                                           toernooi: toernooiModel, context: context)
                    cricketNaVenster = true
                })
            }
            .fullScreenCover(isPresented: $toonCricket) {
                CricketScherm()
            }
            .fullScreenCover(isPresented: $toonSpel, onDismiss: {
                // Was dit de laatste wedstrijd van het toernooi? Dan meteen de eindstand.
                if let t = toernooiModel.toernooi, t.klaar { eindToernooi = t }
            }) {
                SpelScherm()
            }
            .task { opstartScherm() }
        }
    }

    /// Het potje dat nu openstaat (X01 of Cricket), voor de vraag of dat gestopt mag worden.
    private var openPotje: OpenPotje? {
        OpenPotje.huidig(x01: model.spel, cricket: cricketModel.spel)
    }

    /// Het toernooi dat loopt, of het venster om er een te beginnen.
    private func openToernooi() {
        if toernooiModel.toernooi != nil { toonToernooi = true } else { toonNieuwToernooi = true }
    }

    /// "Klaar" op het eindscherm: de uitslag bewaren en het toernooi sluiten.
    private func rondAf(_ t: Toernooi) {
        // Een tweede tik tijdens het wegschuiven mag niets meer doen.
        guard toernooiModel.toernooi?.id == t.id else { return }
        if let u = ToernooiUitslag.van(t) {
            context.insert(u)
            try? context.save()
        }
        eindToernooi = nil
        toonToernooi = false
        toernooiModel.stop()
    }

    private var laatsteUitslagen: some View {
        let items = UitslagItem.lijst(uitslagen, toernooien, lopend: toernooiModel.toernooi?.id)
        return VStack(alignment: .leading, spacing: 16) {
            if items.isEmpty {
                Text("Je uitslagen komen hier te staan.")
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity)
                    .padding(.top, 24)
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
                    }
                }
                .background(Color.kaart, in: RoundedRectangle(cornerRadius: KaartHoek.buiten, style: .continuous))
            }
        }
    }

    /// Voor tests en schermafbeeldingen: `-dartsScherm spel|cricket|nieuw|nieuw-bot|nieuw-vier|nieuw-cricket|uitslag|uitslag-cricket|uitslagen|statistieken|statistieken-cricket|toernooi|toernooinieuw|toernooieinde|oefenen|oefen-bobs27|oefen-shanghai|oefen-halveit`.
    private func opstartScherm() {
        switch UserDefaults.standard.string(forKey: "dartsScherm") {
        case "spel": toonSpel = model.spel != nil
        case "cricket": toonCricket = cricketModel.bezig
        case "nieuw-cricket": toonNieuw = true
        case "uitslag-cricket": toonProefUitslag = true
        case "uitslag":
            proefUitslagCricket = false
            toonProefUitslag = true
        case "nieuw", "nieuw-bot", "nieuw-vier": toonNieuw = true
        case "uitslagen": toonUitslagen = true
        case "statistieken": toonStatistieken = true
        case "toernooi": toonToernooi = toernooiModel.toernooi != nil
        case "toernooinieuw": toonNieuwToernooi = true
        case "toernooieinde": eindToernooi = toernooiModel.toernooi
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

/// Kaart bovenaan als er een potje openstaat.
struct VerderKaart: View {
    let spel: Spel
    let actie: () -> Void

    /// "501 · Jan – Piet", bij double-in "501 double-in · Jan – Piet".
    private var soortTekst: String {
        let i = spel.instellingen
        let vorm = i.doubleIn ? "\(i.startScore) double-in" : "\(i.startScore)"
        return vorm + " · " + i.spelers.joined(separator: " – ")
    }

    var body: some View {
        let stand = spel.stand
        Button(action: actie) {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Verder spelen").font(.headline)
                    Text(soortTekst)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                    ForEach(0..<spel.aantal, id: \.self) { i in
                        HStack {
                            Text(spel.instellingen.spelers[i])
                            Spacer()
                            Text("\(stand.rest[i])").monospacedDigit().fontWeight(.semibold)
                        }
                        .font(.subheadline)
                        .foregroundStyle(i == stand.aanBeurt ? HierarchicalShapeStyle.primary : HierarchicalShapeStyle.secondary)
                    }
                }
                Image(systemName: "chevron.right").foregroundStyle(.tertiary)
            }
            .kaartStijl()
            .contentShape(Rectangle())
        }
        .buttonStyle(DrukStijl())
        .tint(.primary)
        .accessibilityIdentifier("verderSpelen")
    }
}

/// Kaart bovenaan als er een Cricket-potje openstaat: zegt dat het Cricket is en wie er gooit.
struct VerderCricketKaart: View {
    let spel: CricketSpel
    let actie: () -> Void

    var body: some View {
        let stand = spel.stand
        let namen = spel.instellingen.spelers
        Button(action: actie) {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Verder spelen").font(.headline)
                    Text("Cricket · " + namen.joined(separator: " – "))
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                    Text(stand.winnaar.map { "Afgelopen · \(namen[$0]) wint" } ?? "\(namen[stand.aanBeurt]) gooit")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                Spacer(minLength: 8)
                Image(systemName: "chevron.right").foregroundStyle(.tertiary)
            }
            .kaartStijl()
            .contentShape(Rectangle())
        }
        .buttonStyle(DrukStijl())
        .tint(.primary)
        .accessibilityIdentifier("verderSpelen")
    }
}

/// Kaart onder "Verder spelen" als er een toernooi loopt.
struct VerderToernooiKaart: View {
    let toernooi: Toernooi
    let actie: () -> Void

    var body: some View {
        Button(action: actie) {
            HStack(spacing: 12) {
                Image(systemName: "trophy").font(.title2).foregroundStyle(Color.accentColor)
                VStack(alignment: .leading, spacing: 3) {
                    Text("Toernooi verder spelen").font(.headline)
                    Text(ondertitel).font(.subheadline).foregroundStyle(.secondary).lineLimit(1)
                    Text(voortgang).font(.footnote).foregroundStyle(.secondary)
                }
                Spacer(minLength: 8)
                Image(systemName: "chevron.right").foregroundStyle(.tertiary)
            }
            .kaartStijl()
            .contentShape(Rectangle())
        }
        .buttonStyle(DrukStijl())
        .tint(.primary)
        .accessibilityIdentifier("verderToernooi")
    }

    private var ondertitel: String {
        if toernooi.klaar { return "Afgelopen – bekijk de eindstand" }
        guard let w = toernooi.volgende else { return "" }
        return "Volgende: " + ToernooiTekst.namen(toernooi, w)
    }

    private var voortgang: String {
        let poule = toernooi.wedstrijden.filter { $0.fase == .poule }
        let gespeeld = poule.filter(\.gespeeld).count
        return "\(gespeeld) van \(poule.count) poulepotjes gespeeld"
    }
}

/// Welk potje er openstaat, voor de vraag of dat gestopt mag worden.
struct OpenPotje {
    let namen: [String]
    let cricket: Bool

    /// Er staat hooguit één potje open: een nieuw potje vervangt het andere soort.
    @MainActor
    static func startX01(_ i: Instellingen, x01: SpelModel, cricket: CricketModel,
                         toernooi: ToernooiModel, context: ModelContext) {
        Afronden.bewaarAfgerondPotje(x01: x01, cricket: cricket, toernooi: toernooi, context: context)
        cricket.stop()
        x01.start(i)
    }

    @MainActor
    static func startCricket(_ i: CricketInstellingen, x01: SpelModel, cricket: CricketModel,
                             toernooi: ToernooiModel, context: ModelContext) {
        Afronden.bewaarAfgerondPotje(x01: x01, cricket: cricket, toernooi: toernooi, context: context)
        x01.stop()
        cricket.start(i)
    }

    static func huidig(x01: Spel?, cricket: CricketSpel?) -> OpenPotje? {
        if let x01 { return OpenPotje(namen: x01.instellingen.spelers, cricket: false) }
        if let cricket { return OpenPotje(namen: cricket.instellingen.spelers, cricket: true) }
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
        return open?.cricket == true ? "Cricket met " + tekst : tekst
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
