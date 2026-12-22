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
    /// Alleen voor schermafbeeldingen: start meteen deze proefoefening (`-dartsScherm oefen-…`).
    var proefRoute: String?

    @State private var naam = ""
    @State private var namen: [String] = []
    @State private var nieuweNaam = ""
    @State private var vraagNaam = false
    @State private var wachtOpNaam: OefenSoort?
    @State private var kiesBereik = false
    @State private var proefGestart = false
    @State private var gestart: OefenStart?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                kiezer
                ForEach(OefenSoort.allCases) { soort in
                    SoortKaart(soort: soort, beste: beste(soort), bereik: kaartBereik(soort)) { kies(soort) }
                }
            }
            .padding()
        }
        .dartsAchtergrond()
        .navigationTitle("Oefenen")
        .navigationBarTitleDisplayMode(.inline)
        .confirmationDialog("Welke uitgooien?", isPresented: $kiesBereik, titleVisibility: .visible) {
            ForEach(UitgooiBereik.allCases, id: \.self) { b in
                Button(bereikKnop(b)) { start(.uitgooi, bereik: b) }
            }
            Button("Annuleer", role: .cancel) {}
        }
        .alert("Nieuwe naam", isPresented: $vraagNaam) {
            TextField("Naam", text: $nieuweNaam)
            Button("Bewaar", action: bewaarNaam)
            Button("Annuleer", role: .cancel) { wachtOpNaam = nil }
        }
        .onChange(of: vraagNaam) { _, open in
            if !open, let soort = wachtOpNaam, !naam.isEmpty { volgNaNaam(soort) }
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
        voorkeuren.voegNaamToe(n)
        voorkeuren.oefenNaam = n
        namen = alleNamen()
        naam = n
        // Het vervolg (dialoog of spel) start pas als de alert helemaal weg is: zie onChange(of: vraagNaam).
    }

    private func volgNaNaam(_ soort: OefenSoort) {
        wachtOpNaam = nil
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(400))
            kies(soort)
        }
    }

    /// De namen van Nieuw potje, plus de laatst gekozen oefennaam als die er niet in staat.
    private func alleNamen() -> [String] {
        var lijst = voorkeuren.namen
        if let n = voorkeuren.oefenNaam, !lijst.contains(n) { lijst.append(n) }
        return lijst
    }

    // MARK: Starten

    /// Bij Uitgooi-training: het bereik dat deze naam het laatst speelde.
    private func kaartBereik(_ soort: OefenSoort) -> UitgooiBereik? {
        soort == .uitgooi && !naam.isEmpty ? OefenUitslag.laatsteBereik(naam: naam, in: uitslagen) : nil
    }

    private func beste(_ soort: OefenSoort) -> Int? {
        guard !naam.isEmpty else { return nil }
        if soort == .uitgooi {
            return kaartBereik(soort).flatMap { OefenUitslag.beste(soort, naam: naam, bereik: $0, in: uitslagen) }
        }
        return OefenUitslag.beste(soort, naam: naam, in: uitslagen)
    }

    private func bereikKnop(_ b: UitgooiBereik) -> String {
        guard let beste = OefenUitslag.beste(.uitgooi, naam: naam, bereik: b, in: uitslagen) else { return b.titel }
        return "\(b.titel) · beste \(beste) van 10"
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
        voorkeuren.oefenNaam = naam
        gestart = OefenStart(soort: soort, naam: naam, bereik: bereik,
                             eerder: OefenUitslag.beste(soort, naam: naam, bereik: bereik, in: uitslagen), proef: proef)
    }

    private func opstarten() {
        namen = alleNamen()
        if naam.isEmpty { naam = voorkeuren.oefenNaam ?? namen.first ?? "" }
        guard let route = proefRoute, !proefGestart, let p = Proef.oefenRoute(route) else { return }
        proefGestart = true
        naam = p.naam
        start(p.soort, bereik: .midden, proef: p.spel)
    }
}

/// Eén spel in de lijst: naam, één korte zin en je beste score; de volledige uitleg staat achter de i-knop.
private struct SoortKaart: View {
    let soort: OefenSoort
    let beste: Int?
    /// Alleen Uitgooi-training: het bereik waar "beste" bij hoort.
    let bereik: UitgooiBereik?
    let actie: () -> Void
    @State private var toonUitleg = false

    var body: some View {
        ZStack(alignment: .bottomTrailing) {
            Button(action: actie) {
                VStack(alignment: .leading, spacing: 6) {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text(soort.naam).font(.headline).lineLimit(1).minimumScaleFactor(0.8)
                        Spacer(minLength: 4)
                        besteTekst
                        Image(systemName: "chevron.right").font(.footnote.weight(.semibold))
                            .foregroundStyle(.tertiary)
                    }
                    Text(soort.kortUitleg)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.leading)
                        .padding(.trailing, 36)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .kaartStijl()
                .contentShape(Rectangle())
            }
            // Geen indrukeffect dat de kaart kleiner maakt: de i-knop erboven zou dan verspringen.
            .buttonStyle(.plain)
            .tint(.primary)
            .accessibilityIdentifier("oefen-\(soort.rawValue)")
            .accessibilityAction(named: "Uitleg") { toonUitleg = true }
            uitlegKnop
        }
    }

    private var uitlegKnop: some View {
        Button {
            toonUitleg = true
        } label: {
            Image(systemName: "info.circle")
                .font(.title3)
                .foregroundStyle(.secondary)
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .padding(.trailing, 6)
        .padding(.bottom, 2)
        .accessibilityLabel("Uitleg over \(soort.naam)")
        .accessibilityIdentifier("oefenUitleg-\(soort.rawValue)")
        .popover(isPresented: $toonUitleg) {
            Text(soort.uitleg)
                .font(.subheadline)
                .fixedSize(horizontal: false, vertical: true)
                .padding()
                .frame(width: 300)
                .presentationCompactAdaptation(.popover)
        }
    }

    @ViewBuilder private var besteTekst: some View {
        if let beste {
            VStack(alignment: .trailing, spacing: 0) {
                Text("beste \(Opmaak.oefenScore(soort, beste))")
                    .font(.subheadline.weight(.bold)).monospacedDigit().lineLimit(1)
                    .foregroundStyle(Color.accentColor)
                if let bereik {
                    Text(bereik.titel).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                }
            }
        } else {
            Text("nog niet gespeeld").font(.footnote).foregroundStyle(.tertiary).lineLimit(1)
        }
    }
}
