import SwiftUI

/// Venster om een potje in te stellen.
struct NieuwPotjeScherm: View {
    let voorkeuren: Voorkeuren
    let start: (Instellingen) -> Void
    let startCricket: (CricketInstellingen) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var cricket: Bool
    @State private var cricketLegs: Int
    @State private var aantal: Int
    @State private var namen: [String]
    @State private var legs: Int
    @State private var sets: Int
    @State private var beginner = 0
    @State private var startScore: Int
    @State private var doubleIn: Bool

    init(voorkeuren: Voorkeuren, start: @escaping (Instellingen) -> Void,
         startCricket: @escaping (CricketInstellingen) -> Void) {
        self.voorkeuren = voorkeuren
        self.start = start
        self.startCricket = startCricket
        let bekend = voorkeuren.namen
        let metCricket = voorkeuren.laatsteIsCricket
        _cricket = State(initialValue: metCricket)
        _cricketLegs = State(initialValue: voorkeuren.cricketLegs)
        _aantal = State(initialValue: metCricket ? voorkeuren.cricketSpelers : voorkeuren.aantalSpelers)
        _namen = State(initialValue: (0..<4).map { i in i < bekend.count ? bekend[i] : "Speler \(i + 1)" })
        _startScore = State(initialValue: voorkeuren.startScore)
        _doubleIn = State(initialValue: voorkeuren.doubleIn)
        _legs = State(initialValue: voorkeuren.legsPerSet)
        _sets = State(initialValue: voorkeuren.sets)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Spel") {
                    Picker("Spel", selection: spelKeuze) {
                        ForEach([301, 501, 701], id: \.self) { Text("\($0)").tag($0) }
                        Text("Cricket").tag(Self.cricketTag)
                    }
                    .pickerStyle(.segmented)
                    .accessibilityIdentifier("startScore")
                }

                Section("Spelers") {
                    Picker("Aantal spelers", selection: $aantal) {
                        ForEach(cricket ? 2...4 : 1...4, id: \.self) { Text("\($0)").tag($0) }
                    }
                    .pickerStyle(.segmented)
                    .accessibilityIdentifier("aantalSpelers")
                    ForEach(0..<aantal, id: \.self) { i in
                        HStack {
                            TextField("Naam", text: $namen[i])
                                .textInputAutocapitalization(.words)
                                .autocorrectionDisabled()
                                .accessibilityIdentifier("naam\(i)")
                            if !voorkeuren.namen.isEmpty {
                                Menu {
                                    ForEach(voorkeuren.namen, id: \.self) { n in
                                        Button(n) { namen[i] = n }
                                    }
                                } label: {
                                    Image(systemName: "person.crop.circle")
                                }
                                .accessibilityLabel("Kies een naam")
                            }
                        }
                    }
                }

                if cricket {
                    cricketPotje
                } else {
                    x01Potje
                }

                if aantal > 1 {
                    Section("Wie begint") {
                        if aantal == 2 {
                            Picker("Wie begint", selection: $beginner) {
                                ForEach(0..<2, id: \.self) { Text(naam($0)).tag($0) }
                            }
                            .pickerStyle(.segmented)
                        } else {
                            Picker("Wie begint", selection: $beginner) {
                                ForEach(0..<aantal, id: \.self) { Text(naam($0)).tag($0) }
                            }
                            .pickerStyle(.menu)
                        }
                    }
                }
            }
            .onChange(of: aantal) { _, nieuw in
                if beginner >= nieuw { beginner = 0 }
            }
            .onChange(of: cricket) { _, metCricket in
                // Cricket kent geen 1 speler.
                if metCricket && aantal < 2 { aantal = 2 }
            }
            .navigationTitle("Nieuw potje")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Annuleer") { dismiss() }
                        .accessibilityIdentifier("annuleerNieuw")
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Start") { begin() }
                        .accessibilityIdentifier("start")
                }
            }
        }
    }

    /// Tag van het Cricket-segment in de spelkeuze (de andere tags zijn de startscores).
    private static let cricketTag = 0

    private var spelKeuze: Binding<Int> {
        Binding(
            get: { cricket ? Self.cricketTag : startScore },
            set: { nieuw in
                if nieuw == Self.cricketTag {
                    cricket = true
                } else {
                    cricket = false
                    startScore = nieuw
                }
            })
    }

    @ViewBuilder private var x01Potje: some View {
        Section {
            Stepper(value: $legs, in: 1...5) {
                LabeledContent(sets > 1 ? "Legs per set" : "Legs om te winnen", value: "\(legs)")
            }
            Stepper(value: $sets, in: 1...5) {
                LabeledContent("Sets om te winnen", value: sets == 1 ? "geen" : "\(sets)")
            }
        } header: {
            Text("Potje")
        } footer: {
            Text(uitleg)
        }

        Section {
            Toggle("Double-in", isOn: $doubleIn)
                .accessibilityIdentifier("doubleIn")
        } footer: {
            Text("Aan: je punten tellen pas nadat je een dubbel hebt gegooid.")
        }
    }

    @ViewBuilder private var cricketPotje: some View {
        Section {
            Stepper(value: $cricketLegs, in: 1...5) {
                LabeledContent("Legs om te winnen", value: "\(cricketLegs)")
            }
        } header: {
            Text("Potje")
        } footer: {
            Text(cricketUitleg)
        }
    }

    private var cricketUitleg: String {
        let legTekst = cricketLegs == 1 ? "1 leg" : "\(cricketLegs) legs"
        return "Sluit de getallen 20 tot en met 15 en de bull door ze drie keer te raken. "
            + "Raak je een getal dat jij hebt gesloten en een ander nog niet, dan krijg je punten. "
            + "Wie alles heeft gesloten en evenveel of meer punten heeft dan de rest, wint de leg. "
            + "Wie het eerst \(legTekst) wint, wint het potje."
    }

    private var uitleg: String {
        let legTekst = legs == 1 ? "1 leg" : "\(legs) legs"
        let regel = doubleIn
            ? "Iedere leg begint op \(startScore). Je begint op een dubbel en gooit uit op een dubbel."
            : "Iedere leg begint op \(startScore) en je gooit uit op een dubbel."
        if sets > 1 {
            return "Wie het eerst \(sets) sets wint, wint het potje. Een set win je met \(legTekst). \(regel)"
        }
        return "Wie het eerst \(legTekst) wint, wint het potje. \(regel)"
    }

    private func naam(_ i: Int) -> String {
        let n = namen[i].trimmingCharacters(in: .whitespaces)
        return n.isEmpty ? "Speler \(i + 1)" : n
    }

    private func begin() {
        let spelers = (0..<aantal).map(naam)
        voorkeuren.onthoud(spelers)
        voorkeuren.laatsteIsCricket = cricket
        if cricket {
            voorkeuren.cricketLegs = cricketLegs
            voorkeuren.cricketSpelers = aantal
            startCricket(CricketInstellingen(spelers: spelers, legs: cricketLegs, beginner: beginner))
            dismiss()
            return
        }
        voorkeuren.legsPerSet = legs
        voorkeuren.sets = sets
        voorkeuren.aantalSpelers = aantal
        voorkeuren.startScore = startScore
        voorkeuren.doubleIn = doubleIn
        start(Instellingen(spelers: spelers, legsPerSet: legs, sets: sets, beginner: aantal > 1 ? beginner : 0,
                           startScore: startScore, doubleIn: doubleIn))
        dismiss()
    }
}
