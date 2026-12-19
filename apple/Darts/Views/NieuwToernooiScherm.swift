import SwiftUI

/// Venster om een toernooi in te stellen.
struct NieuwToernooiScherm: View {
    struct Deelnemer: Identifiable {
        let id = UUID()
        var naam: String
    }

    static let maxSpelers = 8
    static let minSpelers = 3

    let voorkeuren: Voorkeuren
    /// Het toernooi en of het op meerdere borden (met andere telefoons) gespeeld wordt.
    let start: (Toernooi, Bool) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var deelnemers: [Deelnemer]
    @State private var startScore = 501
    @State private var pouleBestOf = 3
    @State private var naPoule = Toernooi.standaardNaPoule(4)
    @State private var naPouleGekozen = false
    @State private var knockoutBestOf = 5
    @State private var knockoutGekozen = false
    @State private var opMeerdereBorden = false

    init(voorkeuren: Voorkeuren, start: @escaping (Toernooi, Bool) -> Void) {
        self.voorkeuren = voorkeuren
        self.start = start
        let bekend = voorkeuren.namen
        _deelnemers = State(initialValue: (0..<4).map { Deelnemer(naam: $0 < bekend.count ? bekend[$0] : "") })
    }

    var body: some View {
        NavigationStack {
            Form {
                spelersSectie
                spelSectie
                pouleSectie
                naPouleSectie
                bordenSectie
            }
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle("Nieuw toernooi")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Annuleer") { dismiss() }
                        .accessibilityIdentifier("annuleerToernooi")
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Start") { begin() }
                        .tint(Color.knopGroen)
                        .disabled(!geldig)
                        .accessibilityIdentifier("toernooiStart")
                }
            }
            .onChange(of: deelnemers.count) { _, aantal in aantalGewijzigd(aantal) }
            .onChange(of: pouleBestOf) { _, nieuw in
                if !knockoutGekozen { knockoutBestOf = min(11, nieuw + 2) }
            }
        }
    }

    // MARK: Secties

    private var spelersSectie: some View {
        Section {
            ForEach($deelnemers) { $d in
                spelerRij($d)
                    .deleteDisabled(deelnemers.count <= NieuwToernooiScherm.minSpelers)
            }
            .onDelete { deelnemers.remove(atOffsets: $0) }
            Button {
                deelnemers.append(Deelnemer(naam: ""))
            } label: {
                Label("Speler toevoegen", systemImage: "plus.circle.fill")
            }
            .disabled(deelnemers.count >= NieuwToernooiScherm.maxSpelers)
            .accessibilityIdentifier("toernooiSpelerToevoegen")
        } header: {
            Text("Spelers")
        } footer: {
            Text(dubbel ? "Elke speler heeft een eigen naam nodig."
                        : "Van 3 tot 8 spelers. Lege regels doen niet mee; veeg een naam naar links om hem te verwijderen.")
        }
    }

    private var spelSectie: some View {
        Section("Spel") {
            Picker("Startscore", selection: $startScore) {
                ForEach([301, 501, 701], id: \.self) { Text("\($0)").tag($0) }
            }
            .pickerStyle(.segmented)
            .accessibilityIdentifier("toernooiStartScore")
        }
    }

    private var pouleSectie: some View {
        Section {
            Picker("Poulepotjes", selection: $pouleBestOf) {
                ForEach([1, 3, 5, 7], id: \.self) { Text("Best of \($0)").tag($0) }
            }
            .pickerStyle(.segmented)
            .accessibilityIdentifier("toernooiPoule")
        } header: {
            Text("Poulepotjes")
        } footer: {
            Text(pouleUitleg)
        }
    }

    private var naPouleSectie: some View {
        Section {
            Picker("Na de poule", selection: naPouleKeuze) {
                Text("Alleen de poule").tag(NaPoule.niets)
                Text("Finale (top 2)").tag(NaPoule.finale)
                if max(deelnemers.count, ingevuld.count) >= 5 {
                    Text("Halve finales (top 4)").tag(NaPoule.halveFinales)
                }
            }
            .pickerStyle(.menu)
            .accessibilityIdentifier("toernooiNaPoule")
            if naPoule != .niets {
                Picker(naPoule == .finale ? "Finale" : "Halve finales en finale", selection: knockoutKeuze) {
                    ForEach([3, 5, 7, 9, 11], id: \.self) { Text("Best of \($0)").tag($0) }
                }
                .pickerStyle(.menu)
                .accessibilityIdentifier("toernooiFinale")
            }
        } header: {
            Text("Na de poule")
        } footer: {
            Text(avondUitleg)
        }
    }

    private var bordenSectie: some View {
        Section {
            Toggle("Op meerdere borden", isOn: $opMeerdereBorden)
                .accessibilityIdentifier("toernooiBorden")
        } footer: {
            Text("Andere telefoons met de app in deze ruimte kunnen meedoen en tegelijk een potje bijhouden.")
        }
    }

    // MARK: Een speler

    private func spelerRij(_ d: Binding<Deelnemer>) -> some View {
        let nummer = (deelnemers.firstIndex { $0.id == d.wrappedValue.id } ?? 0) + 1
        return HStack {
            TextField("Naam van speler \(nummer)", text: d.naam)
                .textInputAutocapitalization(.words)
                .autocorrectionDisabled()
                .submitLabel(.done)
                .accessibilityIdentifier("toernooiNaam\(nummer - 1)")
            kiezer(d)
        }
    }

    @ViewBuilder
    private func kiezer(_ d: Binding<Deelnemer>) -> some View {
        let opties = voorkeuren.namen.filter { n in !deelnemers.contains { gelijk($0.naam, n) } }
        if !opties.isEmpty {
            Menu {
                ForEach(opties, id: \.self) { n in
                    Button(n) { d.wrappedValue.naam = n }
                }
            } label: {
                Image(systemName: "person.crop.circle")
            }
            .accessibilityLabel("Kies een naam")
        }
    }

    // MARK: Keuzes en regels

    private var naPouleKeuze: Binding<NaPoule> {
        Binding(get: { naPoule }, set: { naPoule = $0; naPouleGekozen = true })
    }

    private var knockoutKeuze: Binding<Int> {
        Binding(get: { knockoutBestOf }, set: { knockoutBestOf = $0; knockoutGekozen = true })
    }

    private func aantalGewijzigd(_ aantal: Int) {
        if !naPouleGekozen {
            naPoule = Toernooi.standaardNaPoule(aantal)
        } else if aantal < 5 && naPoule == .halveFinales {
            naPoule = .finale
        }
    }

    private func gelijk(_ x: String, _ y: String) -> Bool {
        x.trimmingCharacters(in: .whitespaces).lowercased() == y.trimmingCharacters(in: .whitespaces).lowercased()
    }

    private var namen: [String] {
        deelnemers.map { $0.naam.trimmingCharacters(in: .whitespaces) }
    }

    private var dubbel: Bool {
        let gevuld = namen.filter { !$0.isEmpty }.map { $0.lowercased() }
        return Set(gevuld).count != gevuld.count
    }

    /// Alleen de ingevulde namen tellen; lege regels worden genegeerd.
    private var ingevuld: [String] { namen.filter { !$0.isEmpty } }

    private var geldig: Bool {
        let n = ingevuld.count
        return n >= NieuwToernooiScherm.minSpelers && n <= NieuwToernooiScherm.maxSpelers && !dubbel
    }

    private var pouleUitleg: String {
        let n = max(ingevuld.count, NieuwToernooiScherm.minSpelers)
        let potjes = n * (n - 1) / 2
        let nodig = (pouleBestOf + 1) / 2
        let legs = nodig == 1 ? "1 leg" : "\(nodig) legs"
        return "Best of \(pouleBestOf): wie het eerst \(legs) wint, wint het potje. Dat zijn \(potjes) potjes in de poule."
    }

    private var avondUitleg: String {
        let poule = "Iedereen speelt één keer tegen iedereen."
        switch naPoule {
        case .niets: return "\(poule) Wie de meeste potjes wint, wint het toernooi."
        case .finale: return "\(poule) De nummers 1 en 2 spelen daarna de finale."
        case .halveFinales:
            return "\(poule) Daarna spelen 1 tegen 4 en 2 tegen 3 een halve finale, en de winnaars spelen de finale."
        }
    }

    private func begin() {
        guard geldig else { return }
        voorkeuren.onthoud(ingevuld)
        start(Toernooi(spelers: ingevuld, startScore: startScore, pouleBestOf: pouleBestOf,
                       naPoule: naPoule, knockoutBestOf: knockoutBestOf), opMeerdereBorden)
        dismiss()
    }
}
