import SwiftUI

/// Venster om een potje in te stellen.
struct NieuwPotjeScherm: View {
    let voorkeuren: Voorkeuren
    let start: (Instellingen) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var aantal: Int
    @State private var namen: [String]
    @State private var legs: Int
    @State private var sets: Int
    @State private var beginner = 0

    init(voorkeuren: Voorkeuren, start: @escaping (Instellingen) -> Void) {
        self.voorkeuren = voorkeuren
        self.start = start
        let bekend = voorkeuren.namen
        _aantal = State(initialValue: voorkeuren.aantalSpelers)
        _namen = State(initialValue: [bekend.first ?? "Speler 1", bekend.dropFirst().first ?? "Speler 2"])
        _legs = State(initialValue: voorkeuren.legsPerSet)
        _sets = State(initialValue: voorkeuren.sets)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Spelers") {
                    Picker("Aantal spelers", selection: $aantal) {
                        Text("Alleen").tag(1)
                        Text("Met z'n tweeën").tag(2)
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

                if aantal == 2 {
                    Section("Wie begint") {
                        Picker("Wie begint", selection: $beginner) {
                            Text(naam(0)).tag(0)
                            Text(naam(1)).tag(1)
                        }
                        .pickerStyle(.segmented)
                    }
                }
            }
            .navigationTitle("Nieuw potje")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Annuleer") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Start") { begin() }
                        .accessibilityIdentifier("start")
                }
            }
        }
    }

    private var uitleg: String {
        let legTekst = legs == 1 ? "1 leg" : "\(legs) legs"
        if sets > 1 {
            return "Wie het eerst \(sets) sets wint, wint het potje. Een set win je met \(legTekst). Iedere leg begint op 501 en je gooit uit op een dubbel."
        }
        return "Wie het eerst \(legTekst) wint, wint het potje. Iedere leg begint op 501 en je gooit uit op een dubbel."
    }

    private func naam(_ i: Int) -> String {
        let n = namen[i].trimmingCharacters(in: .whitespaces)
        return n.isEmpty ? "Speler \(i + 1)" : n
    }

    private func begin() {
        let spelers = (0..<aantal).map(naam)
        voorkeuren.onthoud(spelers)
        voorkeuren.legsPerSet = legs
        voorkeuren.sets = sets
        voorkeuren.aantalSpelers = aantal
        start(Instellingen(spelers: spelers, legsPerSet: legs, sets: sets, beginner: aantal == 2 ? beginner : 0))
        dismiss()
    }
}
