import SwiftUI

/// Venster om een Killer-potje in te stellen: spelers met hun eigen getal, levens en wie begint.
struct NieuwKillerScherm: View {
    let voorkeuren: Voorkeuren
    let start: (KillerInstellingen) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var aantal: Int
    @State private var namen: [String]
    @State private var nummers: [Int]
    @State private var levens: Int
    @State private var beginner = 0

    private static let maxSpelers = 8

    init(voorkeuren: Voorkeuren, start: @escaping (KillerInstellingen) -> Void) {
        self.voorkeuren = voorkeuren
        self.start = start
        let bekend = voorkeuren.namen
        var rng = SystemRandomNumberGenerator()
        _aantal = State(initialValue: voorkeuren.killerSpelers)
        _namen = State(initialValue: (0..<Self.maxSpelers).map { i in i < bekend.count ? bekend[i] : "Speler \(i + 1)" })
        _nummers = State(initialValue: KillerInstellingen.loting(aantal: Self.maxSpelers, rng: &rng))
        _levens = State(initialValue: voorkeuren.killerLevens)
    }

    var body: some View {
        NavigationStack {
            Form {
                spelersSectie
                Section("Levens") {
                    Stepper(value: $levens, in: 1...5) {
                        LabeledContent("Levens per speler", value: "\(levens)")
                    }
                    .accessibilityIdentifier("killerLevens")
                }
                Section {
                    Picker("Wie begint", selection: $beginner) {
                        ForEach(0..<aantal, id: \.self) { Text(naam($0)).tag($0) }
                    }
                    .pickerStyle(.menu)
                    .accessibilityIdentifier("killerWieBegint")
                } footer: {
                    Text(uitleg)
                }
            }
            .onChange(of: aantal) { _, _ in
                if beginner >= aantal { beginner = 0 }
                maakVerschillend()
            }
            .navigationTitle("Nieuw Killer-potje")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Annuleer") { dismiss() }
                        .accessibilityIdentifier("annuleerNieuw")
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Start") { begin() }
                        .tint(Color.knopGroen)
                        .disabled(!namenGeldig)
                        .accessibilityIdentifier("killerStart")
                }
            }
        }
    }

    // MARK: Spelers

    private var spelersSectie: some View {
        Section {
            Stepper(value: $aantal, in: 2...Self.maxSpelers) {
                LabeledContent("Aantal spelers", value: "\(aantal)")
            }
            .accessibilityIdentifier("killerAantal")
            ForEach(0..<aantal, id: \.self) { i in
                spelerRij(i)
            }
            Button {
                loot()
            } label: {
                Label("Nummers loten", systemImage: "dice")
            }
            .accessibilityIdentifier("killerLoten")
        } header: {
            Text("Spelers")
        } footer: {
            if !namenGeldig {
                Text("Geef iedereen een eigen naam.")
            }
        }
    }

    private func spelerRij(_ i: Int) -> some View {
        HStack(spacing: 10) {
            TextField("Naam", text: $namen[i])
                .textInputAutocapitalization(.words)
                .autocorrectionDisabled()
                .accessibilityIdentifier("killerNaam\(i)")
            if !voorkeuren.namen.isEmpty {
                namenMenu(i)
            }
            nummerMenu(i)
        }
    }

    private func namenMenu(_ i: Int) -> some View {
        Menu {
            ForEach(voorkeuren.namen, id: \.self) { n in
                Button(n) { namen[i] = n }
            }
        } label: {
            Image(systemName: "person.crop.circle")
                .frame(minWidth: 44, minHeight: 44)
        }
        .accessibilityLabel("Kies een naam")
    }

    private func nummerMenu(_ i: Int) -> some View {
        Menu {
            ForEach(1...20, id: \.self) { n in
                nummerKeuze(i, n)
            }
        } label: {
            Text("D\(nummers[i])")
                .font(.headline.monospacedDigit())
                .foregroundStyle(Color.accentColor)
                .frame(minWidth: 56, minHeight: 44)
                .background(Color.vlak, in: RoundedRectangle(cornerRadius: KaartHoek.klein, style: .continuous))
        }
        .accessibilityLabel("Dubbel van \(naam(i))")
        .accessibilityValue("\(nummers[i])")
        .accessibilityIdentifier("killerNummer\(i)")
    }

    private func nummerKeuze(_ i: Int, _ n: Int) -> some View {
        Button {
            nummers[i] = n
            maakVerschillend()
        } label: {
            if nummers[i] == n {
                Label("\(n)", systemImage: "checkmark")
            } else {
                Text("\(n)")
            }
        }
        .disabled(bezet(n, behalve: i))
    }

    /// Heeft een andere speler die meedoet dit getal al?
    private func bezet(_ n: Int, behalve i: Int) -> Bool {
        (0..<aantal).contains { $0 != i && nummers[$0] == n }
    }

    private func loot() {
        var rng = SystemRandomNumberGenerator()
        nummers = KillerInstellingen.loting(aantal: Self.maxSpelers, rng: &rng)
    }

    /// Houdt alle acht getallen verschillend: een dubbel getal (bij een speler die nog niet meedoet) wordt vervangen.
    private func maakVerschillend() {
        var gebruikt = Set<Int>()
        var vrij = Array(1...20).shuffled()
        for i in 0..<Self.maxSpelers {
            if gebruikt.contains(nummers[i]) {
                vrij.removeAll { gebruikt.contains($0) }
                if let nieuw = vrij.first { nummers[i] = nieuw }
            }
            gebruikt.insert(nummers[i])
        }
    }

    // MARK: Namen

    private func naam(_ i: Int) -> String {
        let n = namen[i].trimmingCharacters(in: .whitespaces)
        return n.isEmpty ? "Speler \(i + 1)" : n
    }

    /// Geen lege en geen dubbele namen (hoofdletters tellen niet mee).
    private var namenGeldig: Bool {
        let schoon = (0..<aantal).map { namen[$0].trimmingCharacters(in: .whitespaces).lowercased() }
        return !schoon.contains("") && Set(schoon).count == schoon.count
    }

    private var uitleg: String {
        "Raak je eigen dubbel om killer te worden. Daarna haal je levens af door de dubbel van een ander te raken. "
            + "Raak je als killer je eigen dubbel, dan verlies je zelf een leven. "
            + "Wie als laatste overblijft, wint."
    }

    private func begin() {
        guard namenGeldig else { return }
        let spelers = (0..<aantal).map(naam)
        voorkeuren.onthoud(spelers)
        voorkeuren.killerSpelers = aantal
        voorkeuren.killerLevens = levens
        start(KillerInstellingen(spelers: spelers, nummers: Array(nummers.prefix(aantal)),
                                 levens: levens, beginner: beginner))
        dismiss()
    }
}
