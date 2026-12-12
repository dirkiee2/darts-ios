import SwiftUI
import SwiftData

struct StartScherm: View {
    @Environment(SpelModel.self) private var model
    @Environment(ToernooiModel.self) private var toernooiModel
    @Environment(\.modelContext) private var context
    @Query(sort: \Uitslag.datum, order: .reverse) private var uitslagen: [Uitslag]
    @Query(sort: \ToernooiUitslag.datum, order: .reverse) private var toernooien: [ToernooiUitslag]
    let voorkeuren: Voorkeuren

    @State private var toonNieuw = false
    @State private var vraagOpenPotje = false
    @State private var startNaVenster = false
    @State private var toonSpel = false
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
                    if let t = toernooiModel.toernooi {
                        VerderToernooiKaart(toernooi: t) {
                            if t.klaar { eindToernooi = t } else { openToernooi() }
                        }
                    }
                    Button {
                        if model.bezig { vraagOpenPotje = true } else { toonNieuw = true }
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
            .openPotjeVraag(isPresented: $vraagOpenPotje, spel: model.spel) {
                // Het oude potje blijft bewaard tot het nieuwe echt start (Annuleer in het venster houdt het).
                toonNieuw = true
            }
            .navigationDestination(for: UitslagItem.self) { UitslagBestemming(item: $0) }
            .navigationDestination(isPresented: $toonUitslagen) { UitslagenScherm() }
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
            }) {
                NieuwPotjeScherm(voorkeuren: voorkeuren) { instellingen in
                    model.start(instellingen)
                    startNaVenster = true
                }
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

    /// Voor tests en schermafbeeldingen: `-dartsScherm spel|nieuw|uitslagen|statistieken|toernooi|toernooinieuw|toernooieinde|oefenen|oefen-bobs27|oefen-shanghai|oefen-halveit`.
    private func opstartScherm() {
        switch UserDefaults.standard.string(forKey: "dartsScherm") {
        case "spel": toonSpel = model.spel != nil
        case "nieuw": toonNieuw = true
        case "uitslagen": toonUitslagen = true
        case "statistieken": toonStatistieken = true
        case "toernooi": toonToernooi = toernooiModel.toernooi != nil
        case "toernooinieuw": toonNieuwToernooi = true
        case "toernooieinde": eindToernooi = toernooiModel.toernooi
        case "oefenen": toonOefenen = true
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

    var body: some View {
        let stand = spel.stand
        Button(action: actie) {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Verder spelen").font(.headline)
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

/// "Er staat nog een potje open": vraagt of dat potje gestopt mag worden voordat er een nieuw begint.
struct OpenPotjeVraag: ViewModifier {
    @Binding var isPresented: Bool
    let spel: Spel?
    let stoppen: () -> Void

    func body(content: Content) -> some View {
        content.confirmationDialog("Er staat nog een potje open", isPresented: $isPresented, titleVisibility: .visible) {
            Button("Stoppen en beginnen", role: .destructive, action: stoppen)
                .accessibilityIdentifier("stoppenEnBeginnen")
            Button("Annuleer", role: .cancel) {}
        } message: {
            Text("\(namen) – dat potje stoppen?")
        }
    }

    private var namen: String {
        let lijst = spel?.instellingen.spelers ?? []
        guard let laatste = lijst.last, lijst.count > 1 else { return lijst.first ?? "Het potje" }
        return lijst.dropLast().joined(separator: ", ") + " en " + laatste
    }
}

extension View {
    func openPotjeVraag(isPresented: Binding<Bool>, spel: Spel?, stoppen: @escaping () -> Void) -> some View {
        modifier(OpenPotjeVraag(isPresented: isPresented, spel: spel, stoppen: stoppen))
    }
}
