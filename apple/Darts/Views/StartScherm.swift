import SwiftUI
import SwiftData

struct StartScherm: View {
    @Environment(SpelModel.self) private var model
    @Query(sort: \Uitslag.datum, order: .reverse) private var uitslagen: [Uitslag]
    let voorkeuren: Voorkeuren

    @State private var toonNieuw = false
    @State private var vraagOpenPotje = false
    @State private var startNaVenster = false
    @State private var toonSpel = false
    @State private var toonUitslagen = false
    @State private var toonStatistieken = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    if let spel = model.spel {
                        VerderKaart(spel: spel) { toonSpel = true }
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
                        StartTegel(titel: "Statistieken", symbool: "chart.line.uptrend.xyaxis",
                                   id: "tegelStatistieken") { toonStatistieken = true },
                    ])

                    if uitslagen.isEmpty {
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
                            ForEach(Array(uitslagen.prefix(5).enumerated()), id: \.element.id) { i, u in
                                if i > 0 { Divider().padding(.leading, 16) }
                                NavigationLink(value: u) {
                                    UitslagRij(uitslag: u).padding(.horizontal, 16).padding(.vertical, 12)
                                }
                                .buttonStyle(DrukStijl())
                            }
                        }
                        .background(Color.kaart, in: RoundedRectangle(cornerRadius: KaartHoek.buiten, style: .continuous))
                    }
                }
                .padding()
            }
            .dartsAchtergrond()
            .navigationTitle("Darts")
            .openPotjeVraag(isPresented: $vraagOpenPotje, spel: model.spel) {
                // Het oude potje blijft bewaard tot het nieuwe echt start (Annuleer in het venster houdt het).
                toonNieuw = true
            }
            .navigationDestination(for: Uitslag.self) { UitslagDetail(uitslag: $0) }
            .navigationDestination(isPresented: $toonUitslagen) { UitslagenScherm() }
            .navigationDestination(isPresented: $toonStatistieken) { StatistiekenScherm() }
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
            .fullScreenCover(isPresented: $toonSpel) {
                SpelScherm()
            }
            .task { opstartScherm() }
        }
    }

    /// Voor tests en schermafbeeldingen: `-dartsScherm spel|nieuw|uitslagen|statistieken`.
    private func opstartScherm() {
        switch UserDefaults.standard.string(forKey: "dartsScherm") {
        case "spel": toonSpel = model.spel != nil
        case "nieuw": toonNieuw = true
        case "uitslagen": toonUitslagen = true
        case "statistieken": toonStatistieken = true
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
