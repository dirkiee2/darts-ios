import SwiftUI
import SwiftData

/// Het lopende toernooi: stand, volgende potje, programma en knock-out.
struct ToernooiScherm: View {
    @Environment(ToernooiModel.self) private var toernooiModel
    @Environment(SpelModel.self) private var model
    @Environment(CricketModel.self) private var cricket
    @Environment(KillerModel.self) private var killer
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    /// Opent het spelscherm (staat op het beginscherm).
    let openSpel: () -> Void
    /// Opent het eindscherm van een afgelopen toernooi.
    let toonEinde: () -> Void

    enum Aanvraag {
        case start(id: Int, beginner: Int)
        case heropen(id: Int)
    }

    @State private var beginVoor: Wedstrijd?
    @State private var aanpassen: Wedstrijd?
    @State private var aanvraag: Aanvraag?
    @State private var vraagOpen = false
    @State private var vraagStop = false

    var body: some View {
        Group {
            if let t = toernooiModel.toernooi {
                inhoud(t)
            } else {
                Color.clear
            }
        }
        .dartsAchtergrond()
        .navigationTitle("Toernooi")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) { menu }
        }
        .onChange(of: toernooiModel.toernooi == nil) { _, weg in
            if weg { dismiss() }
        }
        .modifier(WieBegintVraag(wedstrijd: $beginVoor, toernooi: toernooiModel.toernooi, kies: kies))
        .confirmationDialog("Uitslag aanpassen?", isPresented: Binding(
            get: { aanpassen != nil }, set: { if !$0 { aanpassen = nil } }
        ), titleVisibility: .visible, presenting: aanpassen) { w in
            Button("Uitslag aanpassen") { vraag(.heropen(id: w.id)) }
            Button("Annuleer", role: .cancel) {}
        } message: { _ in
            Text("Het potje gaat weer open. Draai de laatste beurt terug en speel het opnieuw uit.")
        }
        .openPotjeVraag(isPresented: $vraagOpen, open: openPotje) {
            if let aanvraag { voerUit(aanvraag) }
        }
        .confirmationDialog("Toernooi stoppen?", isPresented: $vraagStop, titleVisibility: .visible) {
            Button("Toernooi stoppen", role: .destructive) { stopToernooi() }
            Button("Annuleer", role: .cancel) {}
        } message: {
            Text("Het toernooi verdwijnt. Potjes die al gespeeld zijn blijven meetellen in je statistieken.")
        }
    }

    private var menu: some View {
        Menu {
            Button("Toernooi stoppen", systemImage: "xmark.circle", role: .destructive) { vraagStop = true }
                .accessibilityIdentifier("toernooiStoppen")
        } label: {
            Label("Meer", systemImage: "ellipsis.circle")
        }
        .accessibilityIdentifier("toernooiMenu")
    }

    // MARK: Inhoud

    private func inhoud(_ t: Toernooi) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                StandKaart(toernooi: t)
                if t.klaar {
                    KlaarKaart(winnaar: t.winnaar.map { t.spelers[$0] } ?? "", actie: toonEinde)
                } else if let w = t.volgende {
                    volgendeKaart(t, w)
                }
                programma(t)
                knockout(t)
            }
            .padding()
        }
    }

    private func volgendeKaart(_ t: Toernooi, _ w: Wedstrijd) -> some View {
        let open = model.bezig && model.toernooiWedstrijd == w.id
        return VolgendeKaart(titel: ToernooiTekst.namen(t, w), onder: ToernooiTekst.omschrijving(t, w),
                             knop: open ? "Verder spelen" : "Start") { begin(w) }
    }

    private func programma(_ t: Toernooi) -> some View {
        let poule = t.wedstrijden.filter { $0.fase == .poule }
        let kanAanpassen = t.wedstrijden.contains { t.kanAanpassen($0.id) }
        return VStack(alignment: .leading, spacing: 8) {
            Bovenkop("Programma").padding(.top, 8)
            rijen(t, poule)
            if kanAanpassen {
                Text("Houd een gespeeld potje ingedrukt om de uitslag aan te passen.")
                    .font(.footnote).foregroundStyle(.secondary).padding(.horizontal, 4)
            }
        }
    }

    @ViewBuilder
    private func knockout(_ t: Toernooi) -> some View {
        let lijst = t.wedstrijden.filter { $0.fase != .poule }
        if !lijst.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                Bovenkop("Knock-out").padding(.top, 8)
                rijen(t, lijst)
            }
        }
    }

    private func rijen(_ t: Toernooi, _ lijst: [Wedstrijd]) -> some View {
        VStack(spacing: 0) {
            ForEach(Array(lijst.enumerated()), id: \.element.id) { i, w in
                if i > 0 { Divider().padding(.leading, 52) }
                rij(t, w)
            }
        }
        .background(Color.kaart, in: RoundedRectangle(cornerRadius: KaartHoek.buiten, style: .continuous))
    }

    @ViewBuilder
    private func rij(_ t: Toernooi, _ w: Wedstrijd) -> some View {
        let bezig = !w.gespeeld && model.bezig && model.toernooiWedstrijd == w.id
        let regel = WedstrijdRij(kop: ToernooiTekst.kop(w), titel: ToernooiTekst.namen(t, w),
                                 uitslag: ToernooiTekst.uitslag(w), klaarOmTeSpelen: w.a != nil && w.b != nil,
                                 bezig: bezig)
        if w.gespeeld {
            regel
                .contextMenu {
                    if t.kanAanpassen(w.id) {
                        Button("Uitslag aanpassen", systemImage: "arrow.uturn.backward") { aanpassen = w }
                    }
                }
                .accessibilityIdentifier("toernooiRij\(w.id)")
        } else if w.a != nil && w.b != nil {
            Button { begin(w) } label: { regel }
                .buttonStyle(DrukStijl())
                .accessibilityIdentifier("toernooiRij\(w.id)")
        } else {
            regel.accessibilityIdentifier("toernooiRij\(w.id)")
        }
    }

    // MARK: Een potje starten

    /// Start dit potje: eerst "Wie begint?", tenzij het al openstaat.
    private func begin(_ w: Wedstrijd) {
        if model.bezig && model.toernooiWedstrijd == w.id {
            openSpel()
        } else {
            beginVoor = w
        }
    }

    private func kies(_ w: Wedstrijd, beginner: Int) {
        vraag(.start(id: w.id, beginner: beginner))
    }

    /// Staat er een ander potje open, dan eerst vragen of dat gestopt mag worden.
    private func vraag(_ a: Aanvraag) {
        guard openPotje != nil else {
            voerUit(a)
            return
        }
        aanvraag = a
        // De vorige vraag moet eerst weg zijn voordat de volgende kan verschijnen.
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(450))
            vraagOpen = true
        }
    }

    private var openPotje: OpenPotje? {
        OpenPotje.huidig(x01: model.spel, cricket: cricket.spel, killer: killer.spel)
    }

    private func voerUit(_ a: Aanvraag) {
        switch a {
        case .start(let id, let beginner):
            Afronden.bewaarAfgerondPotje(x01: model, cricket: cricket, toernooi: toernooiModel, context: context)
            guard let t = toernooiModel.toernooi else { return }
            cricket.stop()
            killer.stop()
            model.start(t.instellingen(id, beginner: beginner), toernooiWedstrijd: id)
            openSpel()
        case .heropen(let id):
            heropen(id)
        }
    }

    /// Haalt het potje terug uit de uitslagen en zet het weer open op het moment waarop het eindigde.
    private func heropen(_ id: Int) {
        Afronden.bewaarAfgerondPotje(x01: model, cricket: cricket, toernooi: toernooiModel, context: context)
        guard let spel = toernooiModel.heropen(id) else { return }
        // De bewaarde uitslag blijft staan tot het potje opnieuw is uitgespeeld (zie SpelScherm.terugNaarToernooi).
        cricket.stop()
        killer.stop()
        model.zet(spel, toernooiWedstrijd: id)
        openSpel()
    }

    private func stopToernooi() {
        if model.toernooiWedstrijd != nil { model.stop() }
        toernooiModel.stop()
    }
}

/// "Wie begint?" met de twee namen van een potje.
private struct WieBegintVraag: ViewModifier {
    @Binding var wedstrijd: Wedstrijd?
    let toernooi: Toernooi?
    let kies: (Wedstrijd, Int) -> Void

    func body(content: Content) -> some View {
        content.confirmationDialog("Wie begint?", isPresented: Binding(
            get: { wedstrijd != nil }, set: { if !$0 { wedstrijd = nil } }
        ), titleVisibility: .visible, presenting: wedstrijd) { w in
            if let t = toernooi, let a = w.a, let b = w.b {
                Button(t.spelers[a]) { kies(w, a) }.accessibilityIdentifier("toernooiBeginner0")
                Button(t.spelers[b]) { kies(w, b) }.accessibilityIdentifier("toernooiBeginner1")
            }
            Button("Annuleer", role: .cancel) {}
        }
    }
}

// MARK: Teksten

enum ToernooiTekst {
    static func naam(_ t: Toernooi, _ speler: Int?) -> String? {
        guard let speler, t.spelers.indices.contains(speler) else { return nil }
        return t.spelers[speler]
    }

    /// "Klaas – Mark", of "1e poule – 4e poule" zolang de spelers nog niet bekend zijn.
    static func namen(_ t: Toernooi, _ w: Wedstrijd) -> String {
        if let a = naam(t, w.a), let b = naam(t, w.b) { return "\(a) – \(b)" }
        return plaatshouder(t, w)
    }

    private static func plaatshouder(_ t: Toernooi, _ w: Wedstrijd) -> String {
        let knockout = t.wedstrijden.filter { $0.fase != .poule }
        let volgnummer = knockout.firstIndex { $0.id == w.id } ?? 0
        switch t.naPoule {
        case .niets: return ""
        case .finale: return "1e poule – 2e poule"
        case .halveFinales:
            switch volgnummer {
            case 0: return "1e poule – 4e poule"
            case 1: return "2e poule – 3e poule"
            default: return "Winnaars van de halve finales"
            }
        }
    }

    /// Kleine regel boven de namen in de knock-out.
    static func kop(_ w: Wedstrijd) -> String? {
        switch w.fase {
        case .poule: return nil
        case .halveFinale: return "Halve finale"
        case .finale: return "Finale"
        }
    }

    /// "2–1" vanuit de eerste speler gezien; nil als het potje nog gespeeld moet worden.
    static func uitslag(_ w: Wedstrijd) -> String? {
        guard w.gespeeld, let spel = w.spel else { return nil }
        return spel.stand.legsTotaal.map(String.init).joined(separator: "–")
    }

    static func omschrijving(_ t: Toernooi, _ w: Wedstrijd) -> String {
        switch w.fase {
        case .poule:
            let aantal = t.wedstrijden.filter { $0.fase == .poule }.count
            return "Poulepotje \(w.id + 1) van \(aantal) · " + Spelvorm.nodigVoorBestOf(t.pouleBestOf)
        case .halveFinale: return "Halve finale · " + Spelvorm.nodigVoorBestOf(t.knockoutBestOf)
        case .finale: return "Finale · " + Spelvorm.nodigVoorBestOf(t.knockoutBestOf)
        }
    }

    /// "+5", "−1" (echt minteken) of "0".
    static func saldo(_ n: Int) -> String {
        if n > 0 { return "+\(n)" }
        if n < 0 { return "\u{2212}\(-n)" }
        return "0"
    }
}

// MARK: Kaarten

/// Kaart "Stand": plaats, naam, gespeeld, gewonnen en het verschil in legs.
struct StandKaart: View {
    let toernooi: Toernooi

    var body: some View {
        let stand = toernooi.stand
        VStack(alignment: .leading, spacing: 12) {
            Bovenkop("Stand")
            Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 10) {
                kopRij
                ForEach(Array(stand.enumerated()), id: \.element.speler) { i, r in
                    GridRow {
                        Text("\(i + 1)").monospacedDigit()
                            .foregroundStyle(i < toernooi.aantalDoor ? Color.accentColor : Color.secondary)
                            .fontWeight(.semibold)
                        Text(toernooi.spelers[r.speler]).lineLimit(1).minimumScaleFactor(0.8)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        Text("\(r.gespeeld)").monospacedDigit().foregroundStyle(.secondary)
                        Text("\(r.gewonnen)").monospacedDigit().fontWeight(.semibold)
                        Text(ToernooiTekst.saldo(r.saldo)).monospacedDigit().foregroundStyle(.secondary)
                    }
                    if i + 1 == toernooi.aantalDoor && i + 1 < stand.count { doorLijn }
                }
            }
            // Vijf kolommen: bij de grootste tekstgroottes blijft de stand leesbaar door de tekst te begrenzen.
            .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        }
        .kaartStijl()
        .accessibilityIdentifier("toernooiStand")
    }

    private var kopRij: some View {
        GridRow {
            Color.clear.gridCellUnsizedAxes([.horizontal, .vertical])
            Text("Speler").gridColumnAlignment(.leading)
            Text("Gesp.").gridColumnAlignment(.trailing)
            Text("Gew.").gridColumnAlignment(.trailing)
            Text("Legs").gridColumnAlignment(.trailing)
        }
        .font(.caption.weight(.medium))
        .foregroundStyle(.secondary)
        .lineLimit(1)
        .minimumScaleFactor(0.7)
    }

    private var doorTekst: String {
        toernooi.naPoule == .finale ? "naar de finale" : "naar de halve finale"
    }

    private var doorLijn: some View {
        HStack(spacing: 8) {
            Rectangle().fill(Color.lijn).frame(height: 1)
            Text(doorTekst).font(.caption2.weight(.medium)).foregroundStyle(.secondary).fixedSize()
            Rectangle().fill(Color.lijn).frame(height: 1)
        }
    }
}

/// Kaart "Volgende potje": de namen groot en één grote Start-knop.
struct VolgendeKaart: View {
    let titel: String
    let onder: String
    let knop: String
    let actie: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Volgende potje").font(.subheadline.weight(.medium)).foregroundStyle(.secondary)
            Text(titel)
                .font(.system(.largeTitle, design: .rounded, weight: .bold))
                .lineLimit(2)
                .minimumScaleFactor(0.6)
            Text(onder).font(.subheadline).foregroundStyle(.secondary)
            Button(action: actie) {
                Text(knop).font(.headline).frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .tint(Color.knopGroen)
            .buttonBorderShape(.capsule)
            .controlSize(.large)
            .padding(.top, 10)
            .accessibilityIdentifier("toernooiVolgende")
        }
        .kaartStijl(20)
        .overlay {
            RoundedRectangle(cornerRadius: KaartHoek.buiten, style: .continuous)
                .strokeBorder(Color.accentColor.opacity(0.5), lineWidth: 2)
        }
    }
}

/// Vervangt "Volgende potje" als het toernooi uitgespeeld is.
private struct KlaarKaart: View {
    let winnaar: String
    let actie: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Bovenkop("Het toernooi is afgelopen")
            Text("\(winnaar) wint het toernooi.").foregroundStyle(.secondary)
            Button(action: actie) {
                Text("Eindstand bekijken").font(.headline).frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .tint(Color.knopGroen)
            .buttonBorderShape(.capsule)
            .controlSize(.large)
            .accessibilityIdentifier("toernooiEindstand")
        }
        .kaartStijl(20)
    }
}

/// Eén regel in het programma: gespeeld (vinkje en uitslag) of open (tikken start het potje).
private struct WedstrijdRij: View {
    let kop: String?
    let titel: String
    let uitslag: String?
    let klaarOmTeSpelen: Bool
    var bezig: Bool = false

    private var symbool: String {
        if uitslag != nil { return "checkmark.circle.fill" }
        return bezig ? "pause.circle.fill" : "circle"
    }

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: symbool)
                .foregroundStyle(bezig ? Color.accentColor : (uitslag == nil ? Color(UIColor.tertiaryLabel) : Color(UIColor.secondaryLabel)))
                .frame(width: 24)
            VStack(alignment: .leading, spacing: 2) {
                if let kop { Text(kop).font(.caption).foregroundStyle(.secondary) }
                Text(titel)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .foregroundStyle(klaarOmTeSpelen ? HierarchicalShapeStyle.primary : HierarchicalShapeStyle.secondary)
            }
            Spacer(minLength: 8)
            if let uitslag {
                Text(uitslag).monospacedDigit().foregroundStyle(.secondary)
            } else if bezig {
                Text("Bezig").font(.subheadline.weight(.medium)).foregroundStyle(Color.accentColor)
            } else if klaarOmTeSpelen {
                Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(.tertiary)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}
