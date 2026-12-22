import SwiftUI

/// Over Darts: versie, privacyverklaring en contact.
struct OverScherm: View {
    /// Alleen voor schermafbeeldingen (`-dartsScherm privacy`): meteen door naar Privacy.
    var proefPrivacy = false
    @State private var toonPrivacy = false

    private static let meldAdres = URL(string: "https://github.com/dirkiee2/darts-ios/issues")!

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                kop
                privacyKaart
                contactKaart
            }
            .padding()
        }
        .dartsAchtergrond()
        .navigationTitle("Over Darts")
        .navigationBarTitleDisplayMode(.inline)
        .navigationDestination(isPresented: $toonPrivacy) { PrivacyScherm() }
        .task { if proefPrivacy { toonPrivacy = true } }
    }

    private var kop: some View {
        VStack(spacing: 6) {
            Dartbord()
                .frame(width: 96, height: 96)
                .padding(.bottom, 6)
            Text("Darts").font(.title.bold())
            Text(Self.versieTekst)
                .font(.subheadline)
                .monospacedDigit()
                .foregroundStyle(.secondary)
                .accessibilityIdentifier("versie")
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
    }

    /// "Versie 1.0 (13)": het versienummer en tussen haakjes het buildnummer.
    private static var versieTekst: String {
        let info = Bundle.main.infoDictionary
        let versie = info?["CFBundleShortVersionString"] as? String ?? "?"
        let build = info?["CFBundleVersion"] as? String ?? "?"
        return "Versie \(versie) (\(build))"
    }

    private var privacyKaart: some View {
        VStack(alignment: .leading, spacing: 10) {
            Bovenkop("Privacy")
            Text("Geen account, geen advertenties en geen tracking. De app stuurt niets naar de maker.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
            Button { toonPrivacy = true } label: {
                Label("Lees de privacyverklaring", systemImage: "hand.raised")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.bordered)
            .buttonBorderShape(.capsule)
            .controlSize(.large)
            .accessibilityIdentifier("privacyKnop")
        }
        .kaartStijl()
    }

    private var contactKaart: some View {
        VStack(alignment: .leading, spacing: 10) {
            Bovenkop("Contact")
            Text("Melden gaat via GitHub, in je browser; daar heb je een account voor nodig. Berichten daar zijn openbaar, dus zet er geen persoonlijke gegevens in.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
            Link(destination: Self.meldAdres) {
                Label("Vraag of probleem melden", systemImage: "arrow.up.right.square")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.bordered)
            .buttonBorderShape(.capsule)
            .controlSize(.large)
            .accessibilityIdentifier("contactLink")
        }
        .kaartStijl()
    }
}

/// De volledige privacyverklaring, ook zonder internet te lezen.
struct PrivacyScherm: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                ForEach(Privacytekst.blokken) { blok in
                    kaart(blok)
                }
            }
            .padding()
        }
        .dartsAchtergrond()
        .navigationTitle("Privacy")
        .navigationBarTitleDisplayMode(.inline)
    }

    @ViewBuilder private func kaart(_ blok: Privacytekst.Blok) -> some View {
        if let kop = blok.kop {
            VStack(alignment: .leading, spacing: 10) {
                Bovenkop(kop).accessibilityAddTraits(.isHeader)
                regels(blok)
                    .font(.subheadline)
            }
            .kaartStijl()
        } else {
            // De datum boven het eerste kopje: een rustige regel zonder kaart.
            regels(blok)
                .font(.footnote)
                .foregroundStyle(.secondary)
                .padding(.horizontal, 4)
        }
    }

    private func regels(_ blok: Privacytekst.Blok) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            ForEach(Array(blok.regels.enumerated()), id: \.offset) { _, regel in
                // Als sleutel, zodat een link in de tekst aan te tikken is.
                Text(LocalizedStringKey(regel))
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

/// De tekst van de privacyverklaring. `docs/privacy.md` is dezelfde tekst met een titel erboven;
/// `python3 scripts/controleer-privacy.py` controleert dat ze gelijk blijven. Eén alinea per regel.
enum Privacytekst {
    static let tekst = """
    Datum: 22 december 2026.

    ## In het kort

    Darts heeft geen account, geen advertenties en geen tracking. De app stuurt niets naar de maker en gebruikt geen server van de maker.

    ## Wat op je iPhone staat

    Namen van spelers, uitslagen, statistieken, lopende potjes en je instellingen staan op je iPhone. Maak je een reservekopie van je iPhone, dan gaan ze daarin mee.

    ## iCloud

    Je uitslagen van potjes, toernooien en oefeningen worden ook in je eigen iCloud Drive bewaard, zodat ze op je andere iPhones met hetzelfde Apple Account staan. Dit staat standaard aan. Je zet het uit op het scherm Back-up en iCloud. De maker kan niet bij je iCloud.

    ## Back-upbestand en delen

    Een back-upbestand of een plaatje van een uitslag gaat alleen ergens heen als jij het zelf bewaart of deelt. Jij kiest waarheen.

    ## Microfoon en spraak

    De microfoon gaat alleen aan als je spraakinvoer aanzet. Wat je zegt wordt op je iPhone herkend, niet via internet. Geluid en herkende tekst worden niet bewaard.

    ## Toernooi op meerdere borden

    Alleen dan gebruikt de app het lokale netwerk (wifi of een directe verbinding tussen telefoons). Namen, scores en uitslagen gaan rechtstreeks naar de telefoons in de buurt die meedoen, samen met een willekeurig nummer per telefoon. De namen van het toernooi staan in de zoeklijst: iedereen in de buurt, op hetzelfde wifi-netwerk of met de app, kan ze zien. Met de app kan iemand ook meedoen. Deze verbinding is niet versleuteld.

    De telefoon die het toernooi startte bewaart de namen en uitslagen, en zet de uitslagen in de iCloud van die telefoon als dat aan staat. Speelde je mee met je eigen telefoon, dan kun je ze daar niet zelf wissen; vraag het aan wie het toernooi startte.

    ## Gegevens wissen

    Een potje of toernooi wis je bij de uitslagen. Er blijft dan een korte aantekening achter (bij een potje: soort, tijdstip en namen), zodat je andere apparaten het ook weghalen. Een los oefenresultaat kun je niet apart wissen.

    Na het wissen blijven ook de laatste 8 namen en het laatst gestarte potje op je iPhone staan, tot je de app verwijdert of nieuwe ze vervangen.

    Verwijder je de app, dan verdwijnt wat de app op je iPhone bewaart. Wat in iCloud staat blijft bestaan, net als reservekopieën van je iPhone en back-upbestanden die je zelf hebt bewaard.

    Ook de gegevens in iCloud wissen: zet eerst op al je apparaten de schakelaar Bewaar in iCloud uit. Ga daarna in Instellingen naar je naam, iCloud, het beheer van je opslag, Darts, en verwijder de gegevens. Verwijder back-upbestanden op de plek waar je ze hebt bewaard.

    ## Toestemming intrekken

    Microfoon, spraakherkenning en lokaal netwerk zet je uit in Instellingen, bij Apps en dan Darts.

    ## Apple

    Deel je via Instellingen analysegegevens met appontwikkelaars, of gebruik je een testversie via TestFlight, dan kan Apple de maker gegevens over crashes en gebruik laten zien. Dat loopt via Apple, onder de voorwaarden van Apple.

    ## Vragen

    Stel je vraag via [de meldingenpagina op GitHub](https://github.com/dirkiee2/darts-ios/issues). Berichten daar zijn openbaar.
    """

    struct Blok: Identifiable {
        let id: Int
        var kop: String?
        var regels: [String] = []
    }

    /// De tekst opgedeeld in kaarten: elk kopje begint een nieuwe.
    static var blokken: [Blok] {
        var lijst: [Blok] = [Blok(id: 0)]
        for regel in tekst.split(separator: "\n") {
            if regel.hasPrefix("## ") {
                lijst.append(Blok(id: lijst.count, kop: String(regel.dropFirst(3))))
            } else {
                lijst[lijst.count - 1].regels.append(String(regel))
            }
        }
        return lijst
    }
}
