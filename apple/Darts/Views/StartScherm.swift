import SwiftUI
import SwiftData

struct StartScherm: View {
    @Environment(SpelModel.self) private var model
    @Query(sort: \Uitslag.datum, order: .reverse) private var uitslagen: [Uitslag]
    let voorkeuren: Voorkeuren

    @State private var toonNieuw = false
    @State private var startNaVenster = false
    @State private var toonSpel = false
    @State private var toonUitslagen = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    if let spel = model.spel {
                        VerderKaart(spel: spel) { toonSpel = true }
                    }
                    Button {
                        toonNieuw = true
                    } label: {
                        Label("Nieuw potje", systemImage: "plus")
                            .font(.headline)
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .buttonBorderShape(.capsule)
                    .controlSize(.large)
                    .accessibilityIdentifier("nieuwPotje")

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
            .navigationDestination(for: Uitslag.self) { UitslagDetail(uitslag: $0) }
            .navigationDestination(isPresented: $toonUitslagen) { UitslagenScherm() }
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

    /// Voor tests en schermafbeeldingen: `-dartsScherm spel|nieuw|uitslagen`.
    private func opstartScherm() {
        switch UserDefaults.standard.string(forKey: "dartsScherm") {
        case "spel": toonSpel = model.spel != nil
        case "nieuw": toonNieuw = true
        case "uitslagen": toonUitslagen = true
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
