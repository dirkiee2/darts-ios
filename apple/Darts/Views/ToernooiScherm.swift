import SwiftUI
import SwiftData

/// Het lopende toernooi: stand, volgende potje, programma en knock-out.
struct ToernooiScherm: View {
    @Environment(ToernooiModel.self) private var toernooiModel
    @Environment(BordenModel.self) private var borden
    @Environment(BordenUitslagBewaarder.self) private var bordenBewaarder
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
    @State private var vraagVerlaat = false
    @State private var vrijTeGeven: Int?
    @State private var bewaarMislukt = false

    /// Het toernooi zoals het getoond wordt: bij meerdere borden uit het bord-model, anders uit `ToernooiModel`.
    private var toernooi: Toernooi? { borden.schermToernooi(toernooiModel.toernooi) }

    /// Het toernooi is weg en we wachten niet op de leider: het scherm sluit.
    private var weg: Bool { toernooi == nil && borden.rol != .deelnemer }

    var body: some View {
        Group {
            if let t = toernooi {
                inhoud(t)
            } else if borden.rol == .deelnemer {
                verbinden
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
        .onAppear {
            if weg { dismiss() }
        }
        .onChange(of: weg) { _, weg in
            if weg { dismiss() }
        }
        .bewaarMislukt($bewaarMislukt)
        .modifier(WieBegintVraag(wedstrijd: $beginVoor, toernooi: toernooi, kies: kies))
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
            Text(stopTekst)
        }
        .modifier(BordenVragen(vraagVerlaat: $vraagVerlaat, vrijTeGeven: $vrijTeGeven,
                               verlaatTekst: verlaatTekst, verlaat: verlaat, geef: geefVrij))
    }

    private var menu: some View {
        Menu {
            if borden.rol == .deelnemer {
                Button("Toernooi verlaten", systemImage: "rectangle.portrait.and.arrow.right", role: .destructive) {
                    vraagVerlaat = true
                }
                .accessibilityIdentifier("toernooiVerlaten")
            } else {
                Button("Toernooi stoppen", systemImage: "xmark.circle", role: .destructive) { vraagStop = true }
                    .accessibilityIdentifier("toernooiStoppen")
            }
        } label: {
            Label("Meer", systemImage: "ellipsis.circle")
        }
        .accessibilityIdentifier("toernooiMenu")
    }

    // MARK: Inhoud

    private func inhoud(_ t: Toernooi) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if borden.rol != .geen {
                    // Met meerdere borden eerst wat je kunt doen, dan de stand.
                    status
                    if borden.toernooiKlaar(t) {
                        KlaarKaart(winnaar: t.winnaar.map { t.spelers[$0] } ?? "", actie: toonEinde)
                    } else {
                        bordenKaarten(t)
                    }
                    StandKaart(toernooi: t)
                } else {
                    StandKaart(toernooi: t)
                    if t.klaar {
                        KlaarKaart(winnaar: t.winnaar.map { t.spelers[$0] } ?? "", actie: toonEinde)
                    } else if let w = t.volgende {
                        volgendeKaart(t, w)
                    }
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

    /// Mag dit bord nu een nieuw potje starten of heropenen?
    private var magNieuwPotje: Bool {
        if borden.rol == .geen { return true }
        let bereikbaar = borden.rol == .leider || borden.leiderBereikbaar
        return bereikbaar && !borden.speeltOpDitBord && !borden.wachtOpAntwoord
    }

    private func programma(_ t: Toernooi) -> some View {
        let poule = t.wedstrijden.filter { $0.fase == .poule }
        let kanAanpassen = magNieuwPotje && t.wedstrijden.contains { borden.kanAanpassen(t, $0.id) }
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

    /// Wordt dit potje nu gespeeld? Met meerdere borden ook op een andere telefoon.
    private func wordtGespeeld(_ id: Int) -> Bool {
        if borden.rol == .geen { return model.bezig && model.toernooiWedstrijd == id }
        return borden.bezig(id) != nil
    }

    @ViewBuilder
    private func rij(_ t: Toernooi, _ w: Wedstrijd) -> some View {
        let bezig = !w.gespeeld && wordtGespeeld(w.id)
        let eigenBezig = bezig && (borden.rol == .geen || (borden.isVanMij(w.id) && model.toernooiWedstrijd == w.id))
        let speelbaar = borden.rol == .geen ? (w.a != nil && w.b != nil) : borden.kanStarten(w.id)
        // Zonder verbinding of met een eigen lopend potje start dit bord niets nieuws; zijn eigen potje hervat hij wel.
        let tikbaar = eigenBezig || (magNieuwPotje && speelbaar)
        let regel = WedstrijdRij(kop: ToernooiTekst.kop(w), titel: ToernooiTekst.namen(t, w),
                                 uitslag: ToernooiTekst.uitslag(w), klaarOmTeSpelen: w.a != nil && w.b != nil,
                                 bezig: bezig, tikbaar: tikbaar)
        if w.gespeeld {
            regel
                .contextMenu {
                    if magNieuwPotje && borden.kanAanpassen(t, w.id) {
                        Button("Uitslag aanpassen", systemImage: "arrow.uturn.backward") { aanpassen = w }
                    }
                }
                .accessibilityIdentifier("toernooiRij\(w.id)")
        } else if w.a != nil && w.b != nil && tikbaar {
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
        let eigen = borden.rol == .geen || borden.isVanMij(w.id)
        if eigen && model.bezig && model.toernooiWedstrijd == w.id {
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
            if borden.rol == .geen {
                guard Afronden.bewaarAfgerondPotje(x01: model, cricket: cricket, toernooi: toernooiModel,
                                                   context: context, borden: borden) else {
                    meldMislukt()
                    return
                }
                guard let t = toernooiModel.toernooi else { return }
                startPotje(t, id, beginner)
            } else {
                // De leider beslist eerst of dit potje nog vrij is; pas daarna wordt een ander open potje afgerond.
                borden.vraagStart(id) { gelukt in
                    guard gelukt, let t = borden.schermToernooi(toernooiModel.toernooi) else { return }
                    guard rondOpenPotjeAf(nieuweWedstrijd: id) else { return }
                    startPotje(t, id, beginner)
                }
            }
        case .heropen(let id):
            heropen(id)
        }
    }

    /// Rondt een ander open potje af vlak voordat een nieuw potje start.
    /// Als dit toestel datzelfde potje nog had staan nadat het was vrijgegeven, gaat het oude weg zonder opnieuw te sturen.
    /// Lukt bewaren niet, dan blijft het open potje staan, gaat het nieuwe weer vrij en komt de melding (`false`).
    private func rondOpenPotjeAf(nieuweWedstrijd: Int) -> Bool {
        if model.toernooiWedstrijd == nieuweWedstrijd { model.stop() }
        guard Afronden.bewaarAfgerondPotje(x01: model, cricket: cricket, toernooi: toernooiModel,
                                           context: context, borden: borden) else {
            borden.stopPotje(nieuweWedstrijd)
            meldMislukt()
            return false
        }
        return true
    }

    /// Een vraag die net openstond moet eerst weg zijn voordat de melding kan verschijnen.
    private func meldMislukt() {
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(450))
            bewaarMislukt = true
        }
    }

    private func startPotje(_ t: Toernooi, _ id: Int, _ beginner: Int) {
        cricket.stop()
        killer.stop()
        model.start(t.instellingen(id, beginner: beginner), toernooiWedstrijd: id)
        openSpel()
    }

    /// Haalt het potje terug uit de uitslagen en zet het weer open op het moment waarop het eindigde.
    private func heropen(_ id: Int) {
        if borden.rol == .geen {
            guard Afronden.bewaarAfgerondPotje(x01: model, cricket: cricket, toernooi: toernooiModel,
                                               context: context, borden: borden) else {
                meldMislukt()
                return
            }
            guard let spel = toernooiModel.heropen(id) else { return }
            zetHeropend(spel, id)
        } else {
            // De leider beslist; de oude uitslag blijft meetellen tot het potje opnieuw is uitgespeeld.
            borden.vraagHeropen(id) { spel in
                guard let spel else { return }
                guard rondOpenPotjeAf(nieuweWedstrijd: id) else { return }
                zetHeropend(spel, id)
            }
        }
    }

    private func zetHeropend(_ spel: Spel, _ id: Int) {
        // De bewaarde uitslag blijft staan tot het potje opnieuw is uitgespeeld (zie SpelScherm.terugNaarToernooi).
        cricket.stop()
        killer.stop()
        model.zet(spel, toernooiWedstrijd: id)
        openSpel()
    }

    private func stopToernooi() {
        if model.toernooiWedstrijd != nil { model.stop() }
        // Alle gespeelde potjes (ook die van andere borden) bewaren, dan de borden stoppen: anders haalt de
        // volgende start van de app het toernooi weer terug.
        if borden.rol == .leider, let echt = borden.toestand?.toernooi {
            bordenBewaarder.bewaar(echt, in: context)
        }
        borden.stopToernooi()
        toernooiModel.stop()
    }

    /// Een meedoende telefoon gaat eruit; het toernooi loopt door voor de anderen.
    private func verlaat() {
        if let id = model.toernooiWedstrijd {
            if let spel = model.spel, spel.stand.winnaar != nil {
                borden.potjeKlaar(id, spel)
            } else {
                borden.stopPotje(id)
            }
            model.stop()
        }
        borden.verlaat()
    }

    private func geefVrij(_ id: Int) {
        borden.vrijgeven(id)
    }
}

// MARK: Meerdere borden

extension ToernooiScherm {
    fileprivate var status: some View {
        BordenStatus(rol: borden.rol, telefoons: borden.aantalVerbonden + 1,
                     bereikbaar: borden.leiderBereikbaar, geweigerd: borden.netwerkGeweigerd)
    }

    /// Een meedoende telefoon wacht op de eerste toestand van de leider.
    fileprivate var verbinden: some View {
        VStack(spacing: 14) {
            ProgressView()
            Text("Verbinden met het toernooi…").font(.subheadline).foregroundStyle(.secondary)
            if borden.netwerkGeweigerd {
                Text("Geef Darts toegang tot het lokale netwerk in Instellingen → Privacy → Lokaal netwerk")
                    .font(.footnote).foregroundStyle(.secondary).multilineTextAlignment(.center)
            }
        }
        .padding()
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .accessibilityIdentifier("toernooiVerbinden")
    }

    /// "Vrije potjes" en "Nu bezig" in plaats van "Volgende potje".
    @ViewBuilder
    fileprivate func bordenKaarten(_ t: Toernooi) -> some View {
        let vrij = borden.vrijePotjes()
        let alle = borden.toestand?.bezig ?? []
        let eigen = alle.filter { $0.telefoon == borden.telefoon.id }
        let bezig = alle.filter { $0.telefoon != borden.telefoon.id }
        if !eigen.isEmpty { bezigKaarten(t, "Jouw potje", eigen, vanaf: 0) }
        if !vrij.isEmpty { vrijeKaarten(t, vrij) }
        if !bezig.isEmpty { bezigKaarten(t, "Nu bezig", bezig, vanaf: eigen.count) }
        if vrij.isEmpty && !alle.isEmpty {
            Text("Er is nu geen vrij potje. Zodra een potje klaar is, staat het volgende hier.")
                .font(.footnote).foregroundStyle(.secondary).padding(.horizontal, 4)
        }
    }

    private func vrijeKaarten(_ t: Toernooi, _ vrij: [Wedstrijd]) -> some View {
        // Een meedoende telefoon kan alleen starten als de leider bereikbaar is.
        let speeltAl = borden.speeltOpDitBord
        let startMag = magNieuwPotje
        return VStack(alignment: .leading, spacing: 12) {
            Bovenkop("Vrije potjes")
            if speeltAl {
                Text("Je speelt al op dit bord").font(.footnote).foregroundStyle(.secondary).padding(.horizontal, 4)
            }
            ForEach(Array(vrij.enumerated()), id: \.element.id) { i, w in
                VolgendeKaart(kop: nil, titel: ToernooiTekst.namen(t, w), onder: ToernooiTekst.omschrijving(t, w),
                              knop: "Start", knopID: "toernooiStart\(i)", uit: !startMag) { begin(w) }
                    .accessibilityElement(children: .contain)
                    .accessibilityIdentifier("toernooiVrij\(i)")
            }
        }
    }

    private func bezigKaarten(_ t: Toernooi, _ kop: String, _ bezig: [Bezig], vanaf: Int) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Bovenkop(kop)
            ForEach(Array(bezig.enumerated()), id: \.element.wedstrijd) { i, b in
                bezigKaart(t, b, vanaf + i)
            }
        }
    }

    @ViewBuilder
    private func bezigKaart(_ t: Toernooi, _ b: Bezig, _ nummer: Int) -> some View {
        if t.wedstrijden.indices.contains(b.wedstrijd) {
            let eigen = borden.isVanMij(b.wedstrijd)
            let wacht = eigen && borden.wachtrij[b.wedstrijd] != nil
            let speelt = eigen && model.toernooiWedstrijd == b.wedstrijd
            let bord = borden.bordNaam(b.telefoon) + (eigen ? " (deze telefoon)" : "")
            let stand = wacht ? "Uitslag wacht op verbinding" : BordenTekst.stand(t, b)
            BezigKaart(titel: ToernooiTekst.namen(t, t.wedstrijden[b.wedstrijd]), bord: bord,
                       stand: stand,
                       verder: speelt ? { openSpel() } : nil,
                       vrijgeven: borden.rol == .leider && !speelt ? { vrijTeGeven = b.wedstrijd } : nil,
                       nummer: nummer)
        }
    }

    fileprivate var stopTekst: String {
        let basis = "Het toernooi verdwijnt. Potjes die al gespeeld zijn blijven meetellen in je statistieken."
        guard borden.rol == .leider, let t = toernooi else { return basis }
        let anderen = borden.bezigOpAnderBord.compactMap { b -> String? in
            guard t.wedstrijden.indices.contains(b.wedstrijd) else { return nil }
            return "\(ToernooiTekst.namen(t, t.wedstrijden[b.wedstrijd])) (\(borden.bordNaam(b.telefoon)))"
        }
        var tekst = "Het toernooi verdwijnt, ook op de andere telefoons. Potjes die al gespeeld zijn blijven meetellen in je statistieken."
        if !anderen.isEmpty {
            tekst += " Er wordt nog gespeeld: " + anderen.joined(separator: ", ") + ". Dat telt dan niet meer mee."
        }
        return tekst
    }

    fileprivate var verlaatTekst: String {
        let algemeen = "Alleen deze telefoon gaat eruit. Het toernooi loopt door voor de anderen."
        guard let t = toernooi else { return algemeen }
        var wachtIDs = borden.wachtendeUitslagen
        // Een afgerond potje dat nog niet verstuurd is, telt als wachtende uitslag.
        if let id = model.toernooiWedstrijd, model.spel?.stand.winnaar != nil, !wachtIDs.contains(id) {
            wachtIDs.append(id)
        }
        let wacht = wachtIDs.compactMap { id -> String? in
            t.wedstrijden.indices.contains(id) ? ToernooiTekst.namen(t, t.wedstrijden[id]) : nil
        }
        if wacht.count == 1, let eerste = wacht.first {
            return "Je potje \(eerste) is nog niet bij het toernooi aangekomen. Wacht liever tot de verbinding terug is, anders telt het niet mee."
        }
        if wacht.count > 1 {
            return "Je potjes \(wacht.joined(separator: " en ")) zijn nog niet bij het toernooi aangekomen. Wacht liever tot de verbinding terug is, anders tellen ze niet mee."
        }
        if let id = model.toernooiWedstrijd, t.wedstrijden.indices.contains(id) {
            return "Je lopende potje \(ToernooiTekst.namen(t, t.wedstrijden[id])) stopt en telt niet mee. Het toernooi loopt door voor de anderen."
        }
        return algemeen
    }
}

/// De vragen "Toernooi verlaten?" en "Potje vrijgeven?".
private struct BordenVragen: ViewModifier {
    @Binding var vraagVerlaat: Bool
    @Binding var vrijTeGeven: Int?
    let verlaatTekst: String
    let verlaat: () -> Void
    let geef: (Int) -> Void

    func body(content: Content) -> some View {
        content
            .confirmationDialog("Toernooi verlaten?", isPresented: $vraagVerlaat, titleVisibility: .visible) {
                Button("Toernooi verlaten", role: .destructive, action: verlaat)
                    .accessibilityIdentifier("toernooiVerlatenBevestig")
                Button("Annuleer", role: .cancel) {}
            } message: {
                Text(verlaatTekst)
            }
            .confirmationDialog("Potje vrijgeven?", isPresented: Binding(
                get: { vrijTeGeven != nil }, set: { if !$0 { vrijTeGeven = nil } }
            ), titleVisibility: .visible, presenting: vrijTeGeven) { id in
                Button("Potje vrijgeven", role: .destructive) { geef(id) }
                    .accessibilityIdentifier("toernooiVrijgevenBevestig")
                Button("Annuleer", role: .cancel) {}
            } message: { _ in
                Text("Gebruik dit als die telefoon weg is. Een uitslag die daarna nog komt, telt niet.")
            }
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
    var kop: String? = "Volgende potje"
    let titel: String
    let onder: String
    let knop: String
    var knopID = "toernooiVolgende"
    var uit = false
    let actie: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            if let kop { Text(kop).font(.subheadline.weight(.medium)).foregroundStyle(.secondary) }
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
            .disabled(uit)
            .padding(.top, 10)
            .accessibilityIdentifier(knopID)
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
    var tikbaar: Bool = true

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
            } else if klaarOmTeSpelen && tikbaar {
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
