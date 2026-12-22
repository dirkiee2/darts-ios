import SwiftUI
import SwiftData

// Wat de schermen van een toernooi op meerdere borden samen gebruiken: het toernooi zoals het
// getoond wordt, de verbindingsregel, de kaart "Nu bezig" en de korte melding onderaan.

extension BordenModel {
    /// Het toernooi dat de schermen tonen. Zonder borden is dat gewoon `ToernooiModel`. Met borden is het
    /// de toestand van het bord-model (een deelnemer schrijft nooit in `ToernooiModel`); een potje dat
    /// opnieuw gespeeld wordt telt met zijn oude uitslag mee tot de nieuwe binnen is.
    func schermToernooi(_ gewoon: Toernooi?) -> Toernooi? {
        guard rol != .geen, let toestand else { return gewoon }
        var t = toestand.toernooi
        for b in toestand.bezig {
            if let oud = b.oudSpel { t.verwerk(b.wedstrijd, oud) }
        }
        return t
    }

    /// Kan de uitslag van dit potje aangepast worden? Met borden beslist de toestand (niet als er iets op gespeeld wordt).
    func kanAanpassen(_ t: Toernooi, _ wedstrijd: Int) -> Bool {
        guard rol != .geen else { return t.kanAanpassen(wedstrijd) }
        return toestand?.kanHeropenen(wedstrijd) ?? false
    }

    /// Is het toernooi echt afgelopen? Niet zolang een heropend potje opnieuw gespeeld wordt (dan telt de oude
    /// uitslag alleen mee in de stand).
    func toernooiKlaar(_ t: Toernooi) -> Bool {
        guard rol != .geen else { return t.klaar }
        guard let toestand else { return false }
        return toestand.toernooi.klaar && toestand.bezig.isEmpty
    }

    /// "Bord 2" voor de telefoon met dit nummer.
    func bordNaam(_ id: UUID) -> String {
        toestand?.telefoons.first { $0.id == id }?.naam ?? "Ander bord"
    }

    /// Potjes die op een andere telefoon gespeeld worden.
    var bezigOpAnderBord: [Bezig] {
        (toestand?.bezig ?? []).filter { $0.telefoon != telefoon.id }
    }
}

/// De regel bovenaan het toernooischerm: wie er verbonden is, of dat de verbinding weg is.
struct BordenStatus: View {
    let rol: BordRol
    let telefoons: Int
    let bereikbaar: Bool
    let geweigerd: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Image(systemName: symbool).foregroundStyle(kleur)
                Text(regel).font(.subheadline.weight(.medium))
                Spacer(minLength: 0)
            }
            if rol == .leider {
                Text("Laat deze telefoon aan, liefst aan de lader: hij houdt het toernooi bij.")
                    .font(.footnote).foregroundStyle(.secondary)
            }
            if rol == .deelnemer && !bereikbaar {
                Text("Nieuwe potjes starten kan weer zodra de verbinding terug is.")
                    .font(.footnote).foregroundStyle(.secondary)
            }
            if geweigerd {
                Text("Geef Darts toegang tot het lokale netwerk in Instellingen → Privacy → Lokaal netwerk")
                    .font(.footnote).foregroundStyle(.secondary)
            }
        }
        .kaartStijl()
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("bordenStatus")
    }

    private var regel: String {
        if rol == .leider { return telefoons == 1 ? "Nog geen andere telefoon verbonden" : "\(telefoons) telefoons verbonden" }
        if bereikbaar { return "Verbonden met het toernooi" }
        return "Verbinding met het toernooi kwijt — je lopende potje gaat gewoon door"
    }

    private var symbool: String {
        if rol == .leider { return "dot.radiowaves.left.and.right" }
        return bereikbaar ? "checkmark.circle.fill" : "exclamationmark.triangle.fill"
    }

    private var kleur: Color {
        if rol == .leider || bereikbaar { return Color.accentColor }
        return Color.orange
    }
}

/// Een potje dat nu gespeeld wordt: de namen, op welk bord en hoe het ervoor staat.
struct BezigKaart: View {
    let titel: String
    let bord: String
    let stand: String
    /// Alleen op de telefoon die het potje speelt.
    let verder: (() -> Void)?
    /// Alleen op de leider, bij een potje van een ander bord.
    let vrijgeven: (() -> Void)?
    let nummer: Int

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(bord).font(.subheadline.weight(.medium)).foregroundStyle(.secondary)
                Spacer(minLength: 8)
                if let vrijgeven { menu(vrijgeven) }
            }
            Text(titel)
                .font(.system(.title2, design: .rounded, weight: .bold))
                .lineLimit(2)
                .minimumScaleFactor(0.7)
            Text(stand).font(.subheadline).foregroundStyle(.secondary).monospacedDigit()
            if let verder { verderKnop(verder) }
        }
        .kaartStijl(20)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("toernooiBezig\(nummer)")
    }

    private func menu(_ vrijgeven: @escaping () -> Void) -> some View {
        Menu {
            Button("Potje vrijgeven", systemImage: "arrow.uturn.backward", role: .destructive, action: vrijgeven)
                .accessibilityIdentifier("toernooiVrijgeven\(nummer)")
        } label: {
            Image(systemName: "ellipsis.circle").font(.title3)
        }
        .accessibilityLabel("Meer over dit potje")
        .accessibilityIdentifier("toernooiBezigMenu\(nummer)")
    }

    private func verderKnop(_ actie: @escaping () -> Void) -> some View {
        Button(action: actie) {
            Text("Verder spelen").font(.headline).frame(maxWidth: .infinity)
        }
        .buttonStyle(.borderedProminent)
        .tint(Color.knopGroen)
        .buttonBorderShape(.capsule)
        .controlSize(.large)
        .padding(.top, 8)
        .accessibilityIdentifier("toernooiVerder\(nummer)")
    }
}

/// Korte melding onderaan (bijvoorbeeld "Dit potje is net op een ander bord begonnen"); verdwijnt na een paar seconden.
struct BordenMelding: ViewModifier {
    let model: BordenModel
    var actief = true

    func body(content: Content) -> some View {
        content
            .overlay(alignment: .bottom) {
                // Alleen de melding zelf vervaagt; de inhoud erachter beweegt niet mee.
                ZStack { balk }
                    .animation(.easeOut(duration: 0.2), value: model.melding)
            }
            .task(id: model.melding) {
                guard model.melding != nil else { return }
                do { try await Task.sleep(for: .seconds(4)) } catch { return }
                model.melding = nil
            }
    }

    @ViewBuilder private var balk: some View {
        if actief, let tekst = model.melding {
            Text(tekst)
                .font(.subheadline.weight(.medium))
                .multilineTextAlignment(.center)
                .padding(.horizontal, 18)
                .padding(.vertical, 12)
                .glassEffect(.regular, in: .rect(cornerRadius: 22))
                .padding(.horizontal, 24)
                .padding(.bottom, 12)
                .allowsHitTesting(false)
                .transition(.opacity)
                .accessibilityIdentifier("bordenMelding")
        }
    }
}

extension View {
    func bordenMelding(_ model: BordenModel, actief: Bool = true) -> some View {
        modifier(BordenMelding(model: model, actief: actief))
    }
}

/// Hoe een potje ervoor staat, voor de kaart "Nu bezig": "1–0 · Jan 140, Piet 261".
enum BordenTekst {
    static func stand(_ t: Toernooi, _ b: Bezig) -> String {
        guard let s = b.tussenstand, t.wedstrijden.indices.contains(b.wedstrijd) else { return "Net begonnen" }
        let w = t.wedstrijden[b.wedstrijd]
        let namen = [ToernooiTekst.naam(t, w.a), ToernooiTekst.naam(t, w.b)]
        let legs = s.legs.map(String.init).joined(separator: "–")
        var delen: [String] = []
        for (i, rest) in s.rest.enumerated() where namen.indices.contains(i) {
            delen.append("\(namen[i] ?? "") \(rest)")
        }
        return legs + " · " + delen.joined(separator: ", ")
    }
}
