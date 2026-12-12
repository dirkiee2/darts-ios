import SwiftUI
import SwiftData

/// Wat er gestart wordt in het oefenvenster.
struct OefenStart: Identifiable {
    let id = UUID()
    let soort: OefenSoort
    let naam: String
    let bereik: UitgooiBereik
    let eerder: Int?
    var proef: OefenSpel?
}

/// Lijst met de vijf oefenspellen; bovenaan kies je wie er oefent.
struct OefenenScherm: View {
    @Query private var uitslagen: [OefenUitslag]
    let voorkeuren: Voorkeuren
    /// Alleen voor schermafbeeldingen: start meteen dit spel (met een paar rondes al gespeeld).
    var proefSoort: OefenSoort?

    @State private var naam = ""
    @State private var namen: [String] = []
    @State private var nieuweNaam = ""
    @State private var vraagNaam = false
    @State private var wachtOpNaam: OefenSoort?
    @State private var kiesBereik = false
    @State private var uitgooiNaNaam = false
    @State private var gestart: OefenStart?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                kiezer
                ForEach(OefenSoort.allCases) { soort in
                    SoortKaart(soort: soort, beste: beste(soort)) { kies(soort) }
                }
            }
            .padding()
        }
        .dartsAchtergrond()
        .navigationTitle("Oefenen")
        .navigationBarTitleDisplayMode(.inline)
        .confirmationDialog("Welke uitgooien?", isPresented: $kiesBereik, titleVisibility: .visible) {
            Button("2 – 40") { start(.uitgooi, bereik: .laag) }
            Button("41 – 100") { start(.uitgooi, bereik: .midden) }
            Button("101 – 170") { start(.uitgooi, bereik: .hoog) }
            Button("Annuleer", role: .cancel) {}
        }
        .alert("Nieuwe naam", isPresented: $vraagNaam) {
            TextField("Naam", text: $nieuweNaam)
            Button("Bewaar", action: bewaarNaam)
            Button("Annuleer", role: .cancel) { wachtOpNaam = nil }
        }
        .fullScreenCover(item: $gestart) { OefenSpelScherm(start: $0) }
        .task { opstarten() }
    }

    // MARK: Wie oefent?

    private var kiezer: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("Wie oefent?").font(.subheadline).foregroundStyle(.secondary)
            Menu {
                Picker("Wie oefent?", selection: $naam) {
                    ForEach(namen, id: \.self) { Text($0).tag($0) }
                }
                Button("Nieuwe naam…", systemImage: "plus") { vraagNieuweNaam() }
            } label: {
                HStack(spacing: 6) {
                    Text(naam.isEmpty ? "Kies een naam" : naam).font(.title2.bold()).lineLimit(1)
                    Image(systemName: "chevron.down").font(.footnote.weight(.bold))
                        .foregroundStyle(Color.accentColor)
                }
                .foregroundStyle(.primary)
            }
            .accessibilityIdentifier("oefenNaam")
        }
    }

    private func vraagNieuweNaam() {
        nieuweNaam = ""
        vraagNaam = true
    }

    private func bewaarNaam() {
        let n = nieuweNaam.trimmingCharacters(in: .whitespaces)
        guard !n.isEmpty else { wachtOpNaam = nil; return }
        voorkeuren.onthoud([n])
        namen = voorkeuren.namen
        naam = n
        if let soort = wachtOpNaam {
            wachtOpNaam = nil
            kies(soort)
        }
    }

    // MARK: Starten

    private func beste(_ soort: OefenSoort) -> Int? {
        naam.isEmpty ? nil : OefenUitslag.beste(soort, naam: naam, in: uitslagen)
    }

    private func kies(_ soort: OefenSoort) {
        guard !naam.isEmpty else {
            wachtOpNaam = soort
            vraagNieuweNaam()
            return
        }
        if soort == .uitgooi { kiesBereik = true } else { start(soort, bereik: .midden) }
    }

    private func start(_ soort: OefenSoort, bereik: UitgooiBereik, proef: OefenSpel? = nil) {
        voorkeuren.onthoud([naam])
        namen = voorkeuren.namen
        gestart = OefenStart(soort: soort, naam: naam, bereik: bereik,
                             eerder: OefenUitslag.beste(soort, naam: naam, in: uitslagen), proef: proef)
    }

    private func opstarten() {
        namen = voorkeuren.namen
        if naam.isEmpty { naam = namen.first ?? "" }
        if let soort = proefSoort, gestart == nil {
            start(soort, bereik: .midden, proef: Proef.oefenSpel(soort))
        }
    }
}

/// Eén spel in de lijst: naam, uitleg en je beste score.
private struct SoortKaart: View {
    let soort: OefenSoort
    let beste: Int?
    let actie: () -> Void

    var body: some View {
        Button(action: actie) {
            VStack(alignment: .leading, spacing: 6) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(soort.naam).font(.headline).lineLimit(1).minimumScaleFactor(0.8)
                    Spacer(minLength: 4)
                    besteTekst
                }
                Text(soort.uitleg)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .kaartStijl()
            .contentShape(Rectangle())
        }
        .buttonStyle(DrukStijl())
        .tint(.primary)
        .accessibilityIdentifier("oefen-\(soort.rawValue)")
    }

    @ViewBuilder private var besteTekst: some View {
        if let beste {
            Text("beste \(Opmaak.oefenScore(soort, beste))")
                .font(.subheadline.weight(.semibold)).monospacedDigit().lineLimit(1)
        } else {
            Text("nog niet gespeeld").font(.footnote).foregroundStyle(.tertiary).lineLimit(1)
        }
    }
}
