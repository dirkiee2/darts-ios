import SwiftUI
import SwiftData

struct UitslagenScherm: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \Uitslag.datum, order: .reverse) private var uitslagen: [Uitslag]

    var body: some View {
        List {
            ForEach(uitslagen) { u in
                NavigationLink(value: u) { UitslagRij(uitslag: u) }
            }
            .onDelete { rijen in
                for i in rijen { context.delete(uitslagen[i]) }
                try? context.save()
            }
        }
        .overlay {
            if uitslagen.isEmpty {
                ContentUnavailableView("Nog geen uitslagen", systemImage: "target",
                                       description: Text("Speel een potje uit, dan staat het hier."))
            }
        }
        .navigationTitle("Uitslagen")
    }
}

struct UitslagRij: View {
    let uitslag: Uitslag

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 3) {
                Text(titel).font(.body.weight(.semibold)).foregroundStyle(.primary)
                Text(uitslag.datum.formatted(date: .abbreviated, time: .shortened))
                    .font(.footnote).foregroundStyle(.secondary)
            }
            Spacer()
            Text(uitslag.namen.count > 1 ? uitslag.standTekst : "gem. \(Opmaak.gemiddelde(uitslag.gemiddeldes.first ?? 0))")
                .font(.body.weight(.semibold))
                .monospacedDigit()
                .foregroundStyle(.secondary)
        }
        .contentShape(Rectangle())
    }

    private var titel: String {
        if uitslag.namen.count == 1 { return "\(uitslag.namen[0]) alleen" }
        if uitslag.namen.count > 2 { return "\(uitslag.namen[uitslag.winnaar]) wint · \(uitslag.namen.count) spelers" }
        return uitslag.namen.joined(separator: " – ")
    }
}

struct UitslagDetail: View {
    let uitslag: Uitslag

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if uitslag.namen.count > 1 {
                    Text("\(uitslag.namen[uitslag.winnaar]) wint met \(uitslag.standTekst)")
                        .font(.title3.weight(.semibold))
                }
                CijferKaart(namen: uitslag.namen, rijen: CijferRij.rijen(
                    gemiddeldes: uitslag.gemiddeldes, legs: uitslag.legs, hoogste: uitslag.hoogste,
                    tachtig: uitslag.honderdTachtigs, uit: uitslag.hoogsteUitgooi))
                Text(spelvorm).font(.footnote).foregroundStyle(.secondary)
            }
            .padding()
        }
        .dartsAchtergrond()
        .navigationTitle(uitslag.datum.formatted(date: .abbreviated, time: .omitted))
        .navigationBarTitleDisplayMode(.inline)
    }

    private var spelvorm: String {
        let start = uitslag.doubleIn ? "\(uitslag.startScore) met double-in" : "\(uitslag.startScore)"
        if uitslag.setsNodig > 1 { return "\(start) · \(uitslag.setsNodig) sets om te winnen, \(uitslag.legsPerSet) legs per set" }
        return "\(start) · \(uitslag.legsPerSet) legs om te winnen"
    }
}
