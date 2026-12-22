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
    @State private var scoreInvoer: ScoreInvoer
    @State private var doubleIn: Bool
    @State private var metBot: Bool
    @State private var niveau: Int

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
        _namen = State(initialValue: Namen.voorgevuld(bekend, aantal: 4))
        _startScore = State(initialValue: voorkeuren.startScore)
        _scoreInvoer = State(initialValue: voorkeuren.scoreInvoer)
        _doubleIn = State(initialValue: voorkeuren.doubleIn)
        _metBot = State(initialValue: voorkeuren.dartbotAan)
        _niveau = State(initialValue: voorkeuren.dartbotNiveau)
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
                    .accessibilityIdentifier("spelSoort")
                    if !cricket {
                        Picker("Invoer", selection: $scoreInvoer) {
                            ForEach(ScoreInvoer.allCases, id: \.self) { keuze in
                                Text(keuze.titel).tag(keuze)
                            }
                        }
                        .accessibilityIdentifier("scoreInvoerNieuw")
                        if scoreInvoer == .finish {
                            Text("Voer het totaal in. Kun je uitgooien, dan voer je elke pijl apart in.")
                                .font(.footnote).foregroundStyle(.secondary)
                        }
                    }
                }

                Section {
                    Picker("Aantal spelers", selection: $aantal) {
                        ForEach(1...4, id: \.self) { Text("\($0)").tag($0) }
                    }
                    .pickerStyle(.segmented)
                    .accessibilityIdentifier("aantalSpelers")
                    ForEach(0..<aantal, id: \.self) { i in
                        HStack {
                            TextField("Naam", text: $namen[i])
                                .textInputAutocapitalization(.words)
                                .autocorrectionDisabled()
                                .accessibilityIdentifier("naam\(i)")
                            if !naamOpties.isEmpty {
                                Menu {
                                    ForEach(naamOpties, id: \.self) { n in
                                        Button(n) { namen[i] = n }
                                    }
                                } label: {
                                    Image(systemName: "person.crop.circle")
                                }
                                .accessibilityLabel("Kies een naam")
                            }
                        }
                    }
                } header: {
                    Text("Spelers")
                } footer: {
                    if dubbel { Text("Elke speler heeft een eigen naam nodig.") }
                }

                if botKeuze { tegenstander }

                if cricket {
                    cricketPotje
                } else {
                    x01Potje
                }

                if aantalDeelnemers > 1 {
                    Section("Wie begint") {
                        if aantalDeelnemers == 2 {
                            Picker("Wie begint", selection: $beginner) {
                                ForEach(0..<2, id: \.self) { Text(deelnemer($0)).tag($0) }
                            }
                            .pickerStyle(.segmented)
                            .accessibilityIdentifier("wieBegint")
                        } else {
                            Picker("Wie begint", selection: $beginner) {
                                ForEach(0..<aantal, id: \.self) { Text(naam($0)).tag($0) }
                            }
                            .pickerStyle(.menu)
                        }
                    }
                }
            }
            .onChange(of: aantal) { _, _ in
                if beginner >= aantalDeelnemers { beginner = 0 }
            }
            .onChange(of: metBot) { _, _ in
                if beginner >= aantalDeelnemers { beginner = 0 }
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
                        .tint(Color.knopGroen)
                        .disabled(dubbel)
                        .accessibilityIdentifier("start")
                }
            }
        }
    }

    /// Tegen Dartbot spelen kan met 1 speler. Bij Cricket is Dartbot dan de enige tegenstander.
    private var botKeuze: Bool { aantal == 1 }

    private var bot: Bool { botKeuze && (cricket || metBot) }

    /// Aantal spelers aan het bord, Dartbot meegeteld.
    private var aantalDeelnemers: Int { bot ? 2 : aantal }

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

    @ViewBuilder private var tegenstander: some View {
        if cricket {
            // Cricket alleen kan niet: met 1 speler is Dartbot de tegenstander.
            Section {
                LabeledContent("Tegenstander", value: "Dartbot")
                botNiveauRij
            } footer: {
                Text("Hoe hoger het niveau, hoe beter Dartbot gooit.")
            }
        } else {
            Section {
                Picker("Tegenstander", selection: $metBot) {
                    Text("Niemand").tag(false)
                    Text("Dartbot").tag(true)
                }
                .pickerStyle(.segmented)
                .accessibilityIdentifier("tegenstander")
                if bot { botNiveauRij }
            } header: {
                Text("Tegenstander")
            } footer: {
                Text(bot
                     ? (cricket ? "Hoe hoger het niveau, hoe beter Dartbot gooit. Marks zijn per ronde van drie pijlen."
                                : "Hoe hoger het niveau, hoe beter Dartbot gooit.")
                     : "Wil je tegen de computer spelen? Kies dan Dartbot.")
            }
        }
    }

    private var botNiveauRij: some View {
        Stepper(value: $niveau, in: 1...10) {
            Text(niveauTekst)
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .accessibilityIdentifier("botNiveau")
    }

    /// X01: het gemiddelde per beurt van drie pijlen; Cricket: de marks per ronde.
    private var niveauTekst: String {
        if cricket {
            return "Niveau \(niveau) · ±\(Opmaak.decimaal(CricketBot.verwachtMarks(niveau)))\u{00A0}marks"
        }
        return "Niveau \(niveau) · gem.\u{00A0}±\(Dartbot.verwachtGemiddelde(niveau))"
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

        if !bot {
            Section {
                Toggle("Double-in", isOn: $doubleIn)
                    .accessibilityIdentifier("doubleIn")
            } footer: {
                Text("Aan: je punten tellen pas nadat je een dubbel hebt gegooid.")
            }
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
        let metDouble = doubleIn && !bot
        let regel = metDouble
            ? "Iedere leg begint op \(startScore). Je begint op een dubbel en gooit uit op een dubbel."
            : "Iedere leg begint op \(startScore) en je gooit uit op een dubbel."
        let tegen = bot ? " Je speelt tegen Dartbot." : ""
        if sets > 1 {
            return "Wie het eerst \(sets) sets wint, wint het potje. Een set win je met \(legTekst). \(regel)\(tegen)"
        }
        return "Wie het eerst \(legTekst) wint, wint het potje. \(regel)\(tegen)"
    }

    /// Naam in de keuze "Wie begint": speler 2 is Dartbot als je tegen hem speelt.
    private func deelnemer(_ i: Int) -> String {
        bot && i == 1 ? "Dartbot" : naam(i)
    }

    private func naam(_ i: Int) -> String {
        Namen.gebruikt(namen[i], plek: i)
    }

    /// Twee keer dezelfde naam (Dartbot telt mee): dan kan Start niet.
    private var dubbel: Bool {
        Namen.dubbel((0..<aantal).map(naam) + (bot ? ["Dartbot"] : []))
    }

    /// Bewaarde namen die nog niet gekozen zijn.
    private var naamOpties: [String] {
        let gekozen = Set((0..<aantal).map { Namen.sleutel(naam($0)) })
        return Namen.uniek(voorkeuren.namen).filter { !gekozen.contains(Namen.sleutel($0)) }
    }

    private func beginCricket(_ spelers: [String]) {
        voorkeuren.cricketLegs = cricketLegs
        voorkeuren.cricketSpelers = aantal
        var instellingen = CricketInstellingen(spelers: spelers, legs: cricketLegs, beginner: beginner)
        if bot {
            voorkeuren.dartbotNiveau = niveau
            instellingen.spelers.append("Dartbot")
            instellingen.dartbot = niveau
        }
        startCricket(instellingen)
        dismiss()
    }

    private func begin() {
        guard !dubbel else { return }
        let spelers = (0..<aantal).map(naam)
        voorkeuren.onthoud(spelers)
        if botKeuze && !cricket { voorkeuren.dartbotAan = metBot }
        voorkeuren.laatsteIsCricket = cricket
        if cricket {
            beginCricket(spelers)
            return
        }
        voorkeuren.scoreInvoer = scoreInvoer
        voorkeuren.legsPerSet = legs
        voorkeuren.sets = sets
        voorkeuren.aantalSpelers = aantal
        voorkeuren.startScore = startScore
        if bot {
            voorkeuren.dartbotNiveau = niveau
            start(Instellingen(spelers: spelers + ["Dartbot"], legsPerSet: legs, sets: sets, beginner: beginner,
                               startScore: startScore, doubleIn: false, dartbot: niveau))
            dismiss()
            return
        }
        voorkeuren.doubleIn = doubleIn
        start(Instellingen(spelers: spelers, legsPerSet: legs, sets: sets, beginner: aantal > 1 ? beginner : 0,
                           startScore: startScore, doubleIn: doubleIn))
        dismiss()
    }
}
