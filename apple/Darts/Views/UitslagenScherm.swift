import SwiftUI
import SwiftData

/// Een regel in de lijst met uitslagen: een gewoon potje of een heel toernooi.
enum UitslagItem: Hashable, Identifiable {
    case potje(Uitslag)
    case toernooi(ToernooiUitslag)

    var id: PersistentIdentifier {
        switch self {
        case .potje(let u): return u.persistentModelID
        case .toernooi(let t): return t.persistentModelID
        }
    }

    var datum: Date {
        switch self {
        case .potje(let u): return u.datum
        case .toernooi(let t): return t.datum
        }
    }

    /// Alles op datum, nieuwste eerst. Potjes van een bewaard of lopend toernooi staan niet apart: ze horen
    /// bij de toernooiregel. Potjes van een gestopt toernooi blijven als gewone potjes in de lijst.
    static func lijst(_ uitslagen: [Uitslag], _ toernooien: [ToernooiUitslag], lopend: UUID? = nil) -> [UitslagItem] {
        var verborgen = Set(toernooien.map(\.id))
        if let lopend { verborgen.insert(lopend) }
        let potjes = uitslagen.filter { u in
            guard let id = u.toernooiID else { return true }
            return !verborgen.contains(id)
        }.map { UitslagItem.potje($0) }
        let avonden = toernooien.map { UitslagItem.toernooi($0) }
        return (potjes + avonden).sorted { $0.datum > $1.datum }
    }
}

struct UitslagenScherm: View {
    @Environment(\.modelContext) private var context
    @Environment(ToernooiModel.self) private var toernooiModel
    @Query(sort: \Uitslag.datum, order: .reverse) private var uitslagen: [Uitslag]
    @Query(sort: \ToernooiUitslag.datum, order: .reverse) private var toernooien: [ToernooiUitslag]
    @State private var teVerwijderen: ToernooiUitslag?

    var body: some View {
        let items = UitslagItem.lijst(uitslagen, toernooien, lopend: toernooiModel.toernooi?.id)
        List {
            ForEach(items) { item in
                NavigationLink(value: item) { UitslagItemRij(item: item) }
            }
            .onDelete { verwijder(items, $0) }
        }
        .overlay {
            if items.isEmpty {
                ContentUnavailableView("Nog geen uitslagen", systemImage: "target",
                                       description: Text("Speel een potje uit, dan staat het hier."))
            }
        }
        .navigationTitle("Uitslagen")
        .confirmationDialog("Toernooi en alle potjes verwijderen?", isPresented: Binding(
            get: { teVerwijderen != nil }, set: { if !$0 { teVerwijderen = nil } }
        ), titleVisibility: .visible, presenting: teVerwijderen) { t in
            Button("Verwijderen", role: .destructive) { verwijderToernooi(t) }
            Button("Annuleer", role: .cancel) {}
        } message: { _ in
            Text("Ze tellen daarna ook niet meer mee in je statistieken.")
        }
    }

    /// Een toernooi neemt zijn potjes mee, anders blijven ze onzichtbaar in de statistieken staan.
    private func verwijder(_ items: [UitslagItem], _ rijen: IndexSet) {
        for i in rijen {
            switch items[i] {
            case .potje(let u):
                context.delete(u)
            case .toernooi(let t):
                teVerwijderen = t
            }
        }
        try? context.save()
    }

    private func verwijderToernooi(_ t: ToernooiUitslag) {
        for u in uitslagen where u.toernooiID == t.id { context.delete(u) }
        context.delete(t)
        try? context.save()
    }
}

struct UitslagItemRij: View {
    let item: UitslagItem

    var body: some View {
        switch item {
        case .potje(let u): UitslagRij(uitslag: u)
        case .toernooi(let t): ToernooiRij(toernooi: t)
        }
    }
}

/// Waar een regel uit de lijst naartoe leidt.
struct UitslagBestemming: View {
    let item: UitslagItem

    var body: some View {
        switch item {
        case .potje(let u): UitslagDetail(uitslag: u)
        case .toernooi(let t): ToernooiDetail(toernooi: t)
        }
    }
}

/// "Toernooi · Jan wint · 6 spelers", met een bekertje.
struct ToernooiRij: View {
    let toernooi: ToernooiUitslag

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 3) {
                Text(titel).font(.body.weight(.semibold)).foregroundStyle(.primary)
                Text(Opmaak.datumTijd(toernooi.datum))
                    .font(.footnote).foregroundStyle(.secondary)
            }
            Spacer()
            Image(systemName: "trophy.fill").foregroundStyle(Color.goud)
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }

    private var titel: String {
        "Toernooi · \(toernooi.winnaarNaam) wint · \(toernooi.namen.count) spelers"
    }
}

struct UitslagRij: View {
    let uitslag: Uitslag

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 3) {
                if uitslag.namen.count == 2 {
                    HStack(spacing: 5) {
                        speler(0)
                        Text("–").foregroundStyle(.secondary)
                        speler(1)
                    }
                    .accessibilityElement(children: .combine)
                } else {
                    Text(titel).font(.body.weight(.semibold)).foregroundStyle(.primary)
                }
                Text(Opmaak.datumTijd(uitslag.datum))
                    .font(.footnote).foregroundStyle(.secondary)
            }
            Spacer()
            Text(rechts)
                .font(.body.weight(.semibold))
                .monospacedDigit()
                .foregroundStyle(.secondary)
        }
        .contentShape(Rectangle())
    }

    private func speler(_ i: Int) -> some View {
        let wint = uitslag.winnaar == i
        return HStack(spacing: 3) {
            if wint {
                Image(systemName: "trophy.fill").font(.caption).foregroundStyle(Color.goud)
                    .accessibilityHidden(true)
            }
            Text(uitslag.namen[i]).fontWeight(wint ? .bold : .regular)
        }
        .foregroundStyle(.primary)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(uitslag.namen[i] + (wint ? " wint" : ""))
    }

    /// "2–1", bij Cricket "Cricket · 2–1"; alleen gespeeld: het gemiddelde.
    private var rechts: String {
        if uitslag.isCricket { return "Cricket · \(uitslag.standTekst)" }
        if uitslag.namen.count > 1 { return uitslag.standTekst }
        return "gem. \(Opmaak.gemiddelde(uitslag.gemiddeldes.first ?? 0))"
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
                CijferKaart(namen: uitslag.namen, rijen: CijferRij.rijen(uitslag: uitslag))
                Text(spelvorm).font(.footnote).foregroundStyle(.secondary)
            }
            .padding()
        }
        .dartsAchtergrond()
        .navigationTitle(Opmaak.datum(uitslag.datum))
        .navigationBarTitleDisplayMode(.inline)
    }

    private var spelvorm: String {
        if uitslag.isCricket {
            return "Cricket · \(uitslag.legsPerSet) \(uitslag.legsPerSet == 1 ? "leg" : "legs") om te winnen"
        }
        let start = uitslag.doubleIn ? "\(uitslag.startScore) met double-in" : "\(uitslag.startScore)"
        if uitslag.setsNodig > 1 { return "\(start) · \(uitslag.setsNodig) sets om te winnen, \(uitslag.legsPerSet) legs per set" }
        return "\(start) · \(uitslag.legsPerSet) legs om te winnen"
    }
}

extension ToernooiUitslag {
    var winnaarNaam: String {
        guard let eerste = volgorde.first, namen.indices.contains(eerste) else { return "" }
        return namen[eerste]
    }
}

/// Eindstand en alle potjes van een afgelopen toernooi.
struct ToernooiDetail: View {
    let toernooi: ToernooiUitslag
    @Query private var uitslagen: [Uitslag]

    var body: some View {
        let potjes = uitslagen.filter { $0.toernooiID == toernooi.id }
            .sorted { ($0.toernooiWedstrijd ?? 0) < ($1.toernooiWedstrijd ?? 0) }
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("\(toernooi.winnaarNaam) wint het toernooi")
                    .font(.title3.weight(.semibold))
                EindstandKaart(namen: toernooi.namen, volgorde: toernooi.volgorde)
                if !potjes.isEmpty { potjesKaart(potjes) }
                Text(spelvorm).font(.footnote).foregroundStyle(.secondary)
            }
            .padding()
        }
        .dartsAchtergrond()
        .navigationTitle(Opmaak.datum(toernooi.datum))
        .navigationBarTitleDisplayMode(.inline)
    }

    private func potjesKaart(_ potjes: [Uitslag]) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Bovenkop("Potjes").padding(.top, 8)
            VStack(spacing: 0) {
                ForEach(Array(potjes.enumerated()), id: \.element.id) { i, u in
                    if i > 0 { Divider().padding(.leading, 16) }
                    NavigationLink(value: UitslagItem.potje(u)) { potjeRij(u) }
                        .buttonStyle(DrukStijl())
                }
            }
            .background(Color.kaart, in: RoundedRectangle(cornerRadius: KaartHoek.buiten, style: .continuous))
        }
    }

    private func potjeRij(_ u: Uitslag) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(u.namen.joined(separator: " – ")).foregroundStyle(.primary).lineLimit(1)
                Text(fase(u.toernooiWedstrijd ?? 0)).font(.footnote).foregroundStyle(.secondary)
            }
            Spacer(minLength: 8)
            Text(u.standTekst).monospacedDigit().fontWeight(.semibold).foregroundStyle(.secondary)
            Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(.tertiary)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .contentShape(Rectangle())
    }

    private func fase(_ id: Int) -> String {
        let knockout = toernooi.naPoule == NaPoule.finale.rawValue ? 1
            : (toernooi.naPoule == NaPoule.halveFinales.rawValue ? 3 : 0)
        let poule = toernooi.aantalWedstrijden - knockout
        if toernooi.aantalWedstrijden == 0 || id < poule { return "Poule" }
        if knockout == 3 && id < poule + 2 { return "Halve finale" }
        return "Finale"
    }

    private var spelvorm: String {
        var delen = ["\(toernooi.startScore)", "poule best of \(toernooi.pouleBestOf)"]
        if toernooi.naPoule == NaPoule.finale.rawValue {
            delen.append("finale best of \(toernooi.knockoutBestOf)")
        } else if toernooi.naPoule == NaPoule.halveFinales.rawValue {
            delen.append("halve finales en finale best of \(toernooi.knockoutBestOf)")
        }
        return delen.joined(separator: " · ")
    }
}
