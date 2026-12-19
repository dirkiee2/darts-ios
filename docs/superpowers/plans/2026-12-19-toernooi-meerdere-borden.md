# Toernooi op meerdere borden — bouwplan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Meerdere telefoons in dezelfde ruimte spelen samen één toernooi: elke telefoon kan een vrij potje starten,
de uitslag (met alle beurten) gaat naar alle telefoons, zonder account, server of internet.

**Architecture:** De telefoon die het toernooi startte is achter de schermen de leider. Hij heeft de officiële
`BordToestand` (toernooi + wie speelt wat) en beslist over elke wijziging. Andere telefoons zijn deelnemers met een
kopie. Alle regels zitten in `Kern/Borden.swift` (Linux-testbaar). Het verkeer loopt via een klein kanaal-protocol
(`State/BordKanaal.swift`) met twee uitvoeringen: een nep-net in het geheugen (tests, proefstanden) en het
Network-framework (Bonjour + peer-to-peer). `BordenModel` koppelt dat aan de schermen.

**Tech Stack:** Swift 6, SwiftUI, Network.framework (`NWListener`, `NWBrowser`, `NWConnection`), JSON (Codable), XCTest.

**Spec:** `docs/superpowers/specs/2026-12-19-toernooi-meerdere-borden-design.md` (lees die eerst; dit plan argumenteert vanuit de spec).

## Global Constraints
- iOS 26 minimum, alleen iPhone, Swift 6 met `SWIFT_STRICT_CONCURRENCY: complete`. Wat alleen iOS 27 heeft achter `if #available(iOS 27.0, *)`.
- Alle teksten in de app in gewoon Nederlands; kopjes als gewone zin. Voorbeeldnamen alleen verzonnen (Jan, Piet, Klaas, Kees, Mark, Wim, Henk, Bas, Bartholomeus).
- Vormgeving zoals `Views/Stijl.swift` (effen kaarten, `Color.kaart`, `KaartHoek.buiten`, systeemknoppen; gevulde groene knoppen `Color.knopGroen`). Glas alleen voor wat boven de inhoud zweeft. `python3 tools/liquid-glass/check_glass.py apple --target 26.0 --strict` blijft schoon.
- Getallen via `Opmaak` (nl_NL). Houd Swift-uitdrukkingen klein ("unable to type-check" bij GitHub).
- Geen internet, geen server, geen account, geen gegevens verzamelen; privacy-manifest blijft "geen gegevens". Geen toestelnaam tonen of versturen.
- Een gewoon toernooi (schakelaar uit) gebruikt geen netwerk en gedraagt zich precies als nu; de toestemming voor het lokale netwerk komt pas bij gebruik.
- Bestaande opslag (`darts.toernooi`, `ToernooiUitslag`, `Uitslag`) blijft leesbaar; nieuwe sleutels `darts.borden.*`.
- Bonjour-servicetype: `_dartstoernooi._tcp`. Berichtversie: `1`. Maximale berichtgrootte: 2 MB (groter = weigeren).
- Kern-tests op Linux: `export PATH=/tmp/claude-0/s/497884010398/scratchpad/swift/swift-6.2-RELEASE-ubuntu24.04/usr/bin:$PATH && swift test` (nieuwe Kern-testbestanden toevoegen aan `sources` in `Package.swift`). App en app-tests bouwen alleen bij GitHub; controleer app-bestanden met `swiftc -parse`.
- Nieuwe schermstanden: in `State/Proef.swift`, `StartScherm` (`-dartsScherm`) en `scripts/schermen.sh`; bijwerken in `CLAUDE.md`.

## Review Focus
1. **Een uitslag komt twee keer binnen** (opnieuw gestuurd na herverbinding, of na "vrijgeven"): één keer tellen; een tweede met hetzelfde spel geeft "al ontvangen", een andere na vrijgeven en opnieuw spelen wordt geweigerd met melding. → tests in Taak 1.
2. **De leider-app herstart midden in een toernooi**: wie wat speelt (`bezig`) en de telefoons blijven bewaard; deelnemers verbinden opnieuw en sturen hun wachtende uitslagen. → tests in Taak 2.
3. **Een deelnemer-app wordt gesloten tijdens zijn potje**: na heropenen staat het potje er nog (zoals nu via `darts.lopend`), en een al afgeronde maar onbevestigde uitslag staat in de wachtrij en gaat mee bij verbinden. → tests in Taak 2.
4. **Kapot, onbekend of te groot bericht** (andere versie, rommel, > 2 MB): netjes weigeren, niets veranderen, geen crash. → tests in Taak 1.
5. **Een telefoon doet mee terwijl er al potjes lopen of het toernooi al klaar is**: hij krijgt meteen de hele toestand en ziet "nu bezig" of de eindstand. → tests in Taak 2.

---

### Taak 1: Rekenkern — `BordToestand`, berichten en framing (Linux)

**Files:**
- Create: `apple/Darts/Kern/Borden.swift`
- Create: `apple/DartsTests/BordenTests.swift` (toevoegen aan `sources` in `Package.swift`)

**Interfaces:**
- Consumes: `Toernooi` (`verwerk`, `heropen`, `kanAanpassen`, `wedstrijden`, `klaar`), `Spel`, `Wedstrijd` uit `Kern/Toernooi.swift` en `Kern/Spel.swift`.
- Produces (alles `Codable, Equatable, Sendable`):
  - `struct Telefoon { let id: UUID; var naam: String }`
  - `struct Tussenstand { var legs: [Int]; var rest: [Int]; var aanBeurt: Int }` en `static func van(_ spel: Spel) -> Tussenstand`
  - `struct Bezig { let wedstrijd: Int; let telefoon: UUID; var oudSpel: Spel?; var tussenstand: Tussenstand? }`
  - `struct BordToestand { var toernooi: Toernooi; var bezig: [Bezig]; var telefoons: [Telefoon]; var volgnummer: Int; var laatstKlaar: [Int] }` met `init(toernooi:)`
  - `enum StartAntwoord { case ok, alBezig, nietVrij }`
  - `enum UitslagAntwoord { case verwerkt, alOntvangen, geweigerd }`
  - mutaties op `BordToestand` (elke echte wijziging doet `volgnummer += 1`):
    - `func vrijePotjes(borden: Int) -> [Wedstrijd]`
    - `mutating func start(_ wedstrijd: Int, door telefoon: UUID) -> StartAntwoord`
    - `mutating func uitslag(_ wedstrijd: Int, spel: Spel, van telefoon: UUID) -> UitslagAntwoord`
    - `mutating func stopPotje(_ wedstrijd: Int, van telefoon: UUID)` (afbreken zonder uitslag; zet bij een heropend potje `oudSpel` terug)
    - `mutating func vrijgeven(_ wedstrijd: Int)` (idem, ongeacht telefoon)
    - `func kanHeropenen(_ wedstrijd: Int) -> Bool`
    - `mutating func heropen(_ wedstrijd: Int, door telefoon: UUID) -> Spel?`
    - `mutating func tussenstand(_ wedstrijd: Int, _ t: Tussenstand)` (verhoogt het volgnummer niet)
    - `mutating func meedoen(_ t: Telefoon)` en `mutating func verlaat(_ telefoon: UUID)` (verlaten haalt de telefoon weg, niet zijn `bezig`)
  - `enum Bericht` met de cases `meedoen(Telefoon)`, `toestand(BordToestand)`, `start(wedstrijd: Int, telefoon: UUID)`, `startAntwoord(wedstrijd: Int, antwoord: StartAntwoord)`, `tussenstand(wedstrijd: Int, Tussenstand)`, `uitslag(wedstrijd: Int, spel: Spel, telefoon: UUID)`, `uitslagAntwoord(wedstrijd: Int, antwoord: UitslagAntwoord)`, `heropen(wedstrijd: Int, telefoon: UUID)`, `heropenAntwoord(wedstrijd: Int, spel: Spel?)`, `stopPotje(wedstrijd: Int, telefoon: UUID)`, `verlaat(UUID)`, `toernooiGestopt`
  - `enum BerichtCodec { static let versie = 1; static let maximum = 2_000_000; static func codeer(_ b: Bericht) throws -> Data; static func decodeer(_ d: Data) throws -> Bericht }` (envelop `{versie, bericht}`; andere versie, te groot of onleesbaar → `throw`)
  - `enum Frame { static func verpak(_ d: Data) -> Data; static func lees(_ buffer: inout Data) throws -> [Data] }` (4 bytes lengte, big-endian, dan de inhoud; onvolledig blijft in de buffer; lengte > `BerichtCodec.maximum` → `throw`)

Regels (uit de spec, met keuzes vastgelegd):
- **Vrij:** niet gespeeld, `a` en `b` bekend, niet in `bezig`, en geen van beide spelers zit in een potje dat in `bezig` staat. Volgorde van het programma, maar potjes met een speler uit `laatstKlaar` komen achter de andere vrije potjes. Hooguit `max(1, borden)` stuks.
- **`borden`** = aantal telefoons in `telefoons` min het aantal `bezig`, minstens 1. Dit rekent de aanroeper uit; `vrijePotjes` krijgt het als getal.
- **`start`:** `.alBezig` als het potje al in `bezig` staat. `.nietVrij` als het niet vrij is (los van de `borden`-grens). Anders zet het potje in `bezig` met `oudSpel` nil en geeft `.ok`.
- **`uitslag`:**
  - Staat het potje in `bezig` voor deze telefoon: `toernooi.verwerk`, weghalen uit `bezig`, `laatstKlaar` wordt de twee spelers. Geeft `.verwerkt`.
  - Is het potje al gespeeld met precies hetzelfde `spel`: `.alOntvangen` (niets veranderen).
  - Anders `.geweigerd`, ook als het potje vrijgegeven is en de uitslag van de oude telefoon komt.
  - Uitzondering: komt de uitslag van een telefoon terwijl het potje vrij is en niemand anders het speelt, dan mag hij verwerkt worden (de leider was bijvoorbeeld herstart zonder `bezig`). Dat is `.verwerkt`, maar alleen als het spel geldig is (`spel.stand.winnaar != nil` en de spelers kloppen met `toernooi.instellingen`).
- **`kanHeropenen`:** `toernooi.kanAanpassen(w)`, en het potje staat zelf niet in `bezig`. Daarbij wist heropenen niets dat in `bezig` staat: een poulepotje niet zolang een knock-outpotje in `bezig` staat, en een halve finale niet zolang de finale in `bezig` staat.
- **`heropen`:** bewaart het oude spel als `oudSpel` in een nieuw `Bezig` voor die telefoon, roept `toernooi.heropen` aan en geeft het oude spel terug, zodat het verder gespeeld wordt. Volgens de spec blijft de oude uitslag in de stand meetellen tot de nieuwe binnen is; dat doet de weergave met `oudSpel` (zie Taak 4). `stopPotje` en `vrijgeven` zetten `oudSpel` terug met `toernooi.verwerk`.

- [ ] **Stap 1: Schrijf de falende tests** in `BordenTests.swift`. Gebruik een toernooi van 4 spelers, `pouleBestOf: 1`, en een hulpfunctie die een uitgespeeld `Spel` maakt voor wedstrijd `id` (zoals in `ToernooiTests`).
  - `testVrijGeenSpelerOpTweeBorden`: start potje 0 → `vrijePotjes(borden: 2)` bevat geen potje met speler a of b van potje 0.
  - `testVrijHooguitAantalBorden`: `vrijePotjes(borden: 1).count == 1`; `borden: 0` geeft er ook 1.
  - `testUitgerustEerst`: na de uitslag van potje 0 staat in `vrijePotjes` een potje zonder die spelers vóór een potje met een van hen, als zo'n potje bestaat.
  - `testStartTegelijk`: telefoon A start 0 → `.ok`; telefoon B start 0 → `.alBezig`; een potje met een bezette speler → `.nietVrij`.
  - `testUitslagEenKeer`: `uitslag` → `.verwerkt`, volgnummer +1, potje gespeeld, niet meer in `bezig`; hetzelfde opnieuw → `.alOntvangen`, volgnummer gelijk.
  - `testUitslagNaVrijgevenGeweigerd`: A start 0, `vrijgeven(0)`, B start 0, uitslag van A → `.geweigerd`; uitslag van B → `.verwerkt`.
  - `testUitslagZonderBezigNaHerstart`: geen `bezig`, geldige uitslag → `.verwerkt`; een spel met verkeerde spelers → `.geweigerd`.
  - `testHeropenEnVrijgevenZetOudTerug`: potje 0 gespeeld, `heropen(0, door: A)` geeft het oude spel, `bezig` heeft `oudSpel`; `vrijgeven(0)` → potje weer gespeeld met het oude spel.
  - `testHeropenNietAlsKnockoutBezig`: toernooi met `naPoule: .finale`, poule uitgespeeld, finale in `bezig` → `kanHeropenen(pouleId) == false`.
  - `testTussenstandVerhoogtVolgnummerNiet`.
  - `testMeedoenEnVerlaten`: `meedoen` twee keer met dezelfde id geeft één telefoon (naam wordt bijgewerkt); `verlaat` haalt hem weg, zijn `bezig` blijft.
  - `testCodecHeenEnWeer`: elk `Bericht`-geval codeer → decodeer geeft hetzelfde.
  - `testCodecWeigert`: andere versie, rommel (`Data("x".utf8)`) en data > `maximum` → `XCTAssertThrowsError`.
  - `testFrameInStukjes`: twee verpakte berichten, aaneen en in willekeurige stukjes aangeboden, geven precies de twee inhouden terug; een onvolledig rest-stuk blijft in de buffer; een lengte boven het maximum → throw.
- [ ] **Stap 2: Draai** `swift test --filter BordenTests`. Verwacht: compileert niet of FAIL (types ontbreken).
- [ ] **Stap 3: Bouw** `Kern/Borden.swift` volgens de Interfaces en Regels hierboven (alleen Foundation).
- [ ] **Stap 4: Draai** `swift test`. Verwacht: alles PASS, ook de bestaande tests.
- [ ] **Stap 5: Commit** ("Kern voor toernooi op meerdere borden: toestand, regels, berichten").

### Taak 2: Kanaal, nep-net en `BordenModel` (zonder echt netwerk)

**Files:**
- Create: `apple/Darts/State/BordKanaal.swift` (protocollen en `NepNet`)
- Create: `apple/Darts/State/BordenModel.swift`
- Modify: `apple/Darts/State/ToernooiModel.swift` (een `zet(_ t: Toernooi)` die vervangt en bewaart zonder SwiftData)
- Create: `apple/DartsTests/BordenModelTests.swift` (niet in `Package.swift`; draait bij GitHub)

**Interfaces:**
- Consumes: alles uit Taak 1; `ToernooiModel`.
- Produces:
  - `struct GevondenToernooi: Identifiable, Equatable, Sendable { let id: String; let omschrijving: String }` (omschrijving bijvoorbeeld "Jan, Piet, Klaas, Kees · 501"; die gaat mee als Bonjour-naam of TXT)
  - `@MainActor protocol LeiderKanaal: AnyObject`:
    - `var ontvangen: ((_ verbinding: UUID, _ data: Data) -> Void)? { get set }`
    - `var weg: ((_ verbinding: UUID) -> Void)? { get set }`
    - `func start(omschrijving: String)`, `func stop()`
    - `func stuur(_ data: Data, naar verbinding: UUID)`, `func stuurIedereen(_ data: Data)`
  - `@MainActor protocol DeelnemerKanaal: AnyObject`:
    - `var gevonden: [GevondenToernooi] { get }`
    - `var veranderd: (() -> Void)? { get set }`
    - `var ontvangen: ((Data) -> Void)? { get set }`
    - `var verbonden: Bool { get }`
    - `func zoek()`, `func stopZoeken()`
    - `func verbind(_ t: GevondenToernooi)`, `func verbreek()`
    - `func stuur(_ data: Data)`

    `verbonden` gaat via `veranderd` mee. Na verbroken verbinding probeert het kanaal zelf opnieuw te verbinden met hetzelfde toernooi zolang `verbind` geldt.
  - `@MainActor final class NepNet` met `func leider() -> LeiderKanaal` en `func deelnemer() -> DeelnemerKanaal`: bezorgt synchroon of in de volgende main-runloop, met `func knip(_ d: DeelnemerKanaal)` en `func herstel(_ d: DeelnemerKanaal)` om een wegvallende verbinding na te bootsen.
  - `enum BordRol: Equatable { case geen, leider, deelnemer }`
  - `@MainActor @Observable final class BordenModel`:
    - `init(opslag: UserDefaults, toernooi: ToernooiModel, maakLeider: @escaping () -> LeiderKanaal, maakDeelnemer: @escaping () -> DeelnemerKanaal)`
    - `private(set) var rol: BordRol`
    - `private(set) var toestand: BordToestand?` (leider: officieel; deelnemer: laatste kopie)
    - `let telefoon: Telefoon` (id bewaard onder `darts.borden.telefoon`)
    - `var toernooi: Toernooi? { get }` (`toestand?.toernooi`)
    - `var aantalVerbonden: Int`
    - `var leiderBereikbaar: Bool`
    - `var melding: String?` (bijvoorbeeld "Dit potje is net op een ander bord begonnen", "Het toernooi is gestopt")
    - `var gevonden: [GevondenToernooi]`
    - `func vrijePotjes() -> [Wedstrijd]`
    - `func bezig(_ wedstrijd: Int) -> Bezig?`
    - `func isVanMij(_ wedstrijd: Int) -> Bool`
    - `func begin(_ t: Toernooi)`: leider; bewaart het toernooi ook in `ToernooiModel` en adverteert
    - `func zoek()`, `func meedoen(_ g: GevondenToernooi)`
    - `func vraagStart(_ wedstrijd: Int, klaar: @escaping (Bool) -> Void)`
    - `func tussenstand(_ wedstrijd: Int, _ spel: Spel)`
    - `func potjeKlaar(_ wedstrijd: Int, _ spel: Spel)`
    - `func stopPotje(_ wedstrijd: Int)`, `func vrijgeven(_ wedstrijd: Int)`
    - `func vraagHeropen(_ wedstrijd: Int, klaar: @escaping (Spel?) -> Void)`
    - `func verlaat()`: deelnemer
    - `func stopToernooi()`: leider; stuurt `toernooiGestopt`
    - `var wachtendeUitslagen: [Int]` (deelnemer: nog niet bevestigd)
    - `func hervat()`: bij app-start: leider adverteert weer, deelnemer verbindt weer met het laatste toernooi
  - Opslag:
    - `darts.borden.rol`
    - `darts.borden.toestand`: JSON van `BordToestand`; leider: officieel, met `bezig` en `telefoons`; deelnemer: kopie
    - `darts.borden.wachtrij`: deelnemer, JSON `[Int: Spel]`
    - `darts.borden.gevonden`: het laatste `GevondenToernooi`, om opnieuw te verbinden

    De leider houdt `ToernooiModel.toernooi` gelijk aan `toestand.toernooi` (via `ToernooiModel.zet`), zodat het bestaande eindscherm en de bestaande opslag werken.

Gedrag:
- **Leider:**
  - Verwerkt elk binnenkomend bericht met de mutaties uit Taak 1 en stuurt na elke wijziging `toestand` naar iedereen.
  - Op `start`, `uitslag` en `heropen` stuurt hij eerst het antwoord naar de vrager.
  - Eigen acties gaan door dezelfde functies, met de eigen `telefoon.id`.
  - `weg(verbinding)` verandert niets aan `bezig`.
- **Deelnemer:**
  - Stuurt bij `verbonden == true` eerst `meedoen` en daarna alle uitslagen uit de wachtrij opnieuw.
  - Haalt een uitslag pas uit de wachtrij bij `uitslagAntwoord` `.verwerkt`, `.alOntvangen` of `.geweigerd`. Bij `.geweigerd` zet hij `melding`: "De uitslag van Jan – Piet telde niet meer: het potje was al vrijgegeven."
  - Krijgt hij `toernooiGestopt`, dan maakt hij alles leeg en zet `melding`.
- **`vraagStart`:**
  - Leider: meteen `klaar(true/false)`.
  - Deelnemer: wacht op `startAntwoord`, met een time-out van 5 s naar `klaar(false)` en melding "Geen antwoord van het toernooi".
- **Naam van een telefoon:** de leider heet "Bord 1"; deelnemers krijgen bij meedoen "Bord 2", "Bord 3" in volgorde. Dat is de keuze voor de spec-regel "naam van een telefoon", zonder toestelnaam.

- [ ] **Stap 1: Schrijf de falende tests** in `BordenModelTests.swift`, met `NepNet` en eigen `UserDefaults(suiteName:)` per telefoon. Elke test bouwt een leider en één of twee deelnemers.
  - `testDeelnemerKrijgtToestandBijMeedoen`: ook als er al een potje loopt of het toernooi klaar is (Review Focus 5).
  - `testStartenOpTweeBordenTegelijk`: leider en deelnemer starten verschillende vrije potjes; allebei `true`. Een tweede deelnemer die hetzelfde potje vraagt krijgt `false` en een `melding`.
  - `testUitslagKomtOverEnTeltEenKeer`: de deelnemer meldt `potjeKlaar`. Het toernooi bij de leider heeft het potje gespeeld, `ToernooiModel.toernooi` ook, en de wachtrij is leeg. Daarna `knip`, opnieuw `potjeKlaar` met hetzelfde spel, `herstel`: nog steeds één keer gespeeld (Review Focus 1).
  - `testUitslagWachtTotVerbindingTerug`: `knip`, `potjeKlaar` → `wachtendeUitslagen == [id]`. `herstel` → verwerkt bij de leider, wachtrij leeg.
  - `testLeiderHerstartBehoudtBezig`: een nieuwe `BordenModel` op dezelfde opslag heeft dezelfde `bezig` en `telefoons`. De deelnemer verbindt opnieuw en zijn wachtende uitslag komt aan (Review Focus 2).
  - `testDeelnemerHerstartBehoudtWachtrij` (Review Focus 3).
  - `testVrijgevenEnLateUitslagGeweigerd`: de melding wordt gezet.
  - `testToernooiGestopt`: de deelnemer is leeg en heeft een melding.
  - `testGewoonToernooiGebruiktGeenKanaal`: zonder `begin` via `BordenModel` worden `maakLeider` en `maakDeelnemer` nooit aangeroepen (tel de aanroepen).
- [ ] **Stap 2: Bouw** `BordKanaal.swift`, `BordenModel.swift` en `ToernooiModel.zet` volgens de Interfaces. Controleer met `swiftc -parse`.
- [ ] **Stap 3: Draai** `swift test`. Verwacht: Kern blijft PASS. De nieuwe app-tests draaien pas bij GitHub; noteer dat in het verslag.
- [ ] **Stap 4: Commit** ("BordenModel en nep-net voor toernooi op meerdere borden").

### Taak 3: Echt netwerk — Network-framework

**Files:**
- Create: `apple/Darts/State/BordNetwerk.swift` (`NetwerkLeider: LeiderKanaal`, `NetwerkDeelnemer: DeelnemerKanaal`)
- Modify: `apple/Darts/Info.plist`:
  - `NSLocalNetworkUsageDescription` = "Om samen met andere telefoons in deze ruimte één toernooi bij te houden."
  - `NSBonjourServices` = `["_dartstoernooi._tcp"]`

**Interfaces:**
- Consumes: de protocollen uit Taak 2; `Frame` uit Taak 1.
- Produces: `NetwerkLeider()` en `NetwerkDeelnemer()`, die `DartsApp` doorgeeft als `maakLeider` en `maakDeelnemer` (Taak 4).

Aanpak (de bouwer schrijft de code; dit zijn de beslissingen):
- **Parameters:** `NWParameters.tcp` met `includePeerToPeer = true`.
- **Leider:** `NWListener(service: .init(name: <omschrijving, ingekort tot 63 tekens>, type: "_dartstoernooi._tcp"), using:)`. Elke nieuwe `NWConnection` krijgt een `UUID`.
- **Deelnemer:** `NWBrowser(for: .bonjour(type: "_dartstoernooi._tcp", domain: nil), using:)`. `GevondenToernooi.id` = de servicenaam, de omschrijving = dezelfde naam. `verbind` maakt een `NWConnection(to: result.endpoint, using:)`.
- **Ontvangen:** `receive(minimumIncompleteLength: 1, maximumLength: 65_536)` in een lus. Bytes gaan in een buffer en via `Frame.lees` naar `ontvangen`. Bij een fout van `Frame.lees` of van de verbinding: verbinding sluiten en `weg` of `verbonden = false`.
- **Concurrency:** alle verbindingen op `queue: .main`. In de handlers `MainActor.assumeIsolated { ... }`, zodat de `@MainActor`-klassen veilig zijn onder Swift 6. Geen `@unchecked Sendable` behalve waar het Network-framework het afdwingt; leg dat dan uit in een commentaar.
- **Opnieuw verbinden (deelnemer):** bij `.failed` of `.cancelled` na 2 s opnieuw zoeken naar dezelfde servicenaam en verbinden, zolang `verbind` geldt.
- **Geweigerde toestemming:** `NWBrowser`/`NWListener` geven `.waiting` of `.failed` met een policy-fout. Zet dan een vlag die `BordenModel` toont als "Geef Darts toegang tot het lokale netwerk in Instellingen → Privacy → Lokaal netwerk".

- [ ] **Stap 1: Bouw** `BordNetwerk.swift` en werk `Info.plist` bij. Controleer met `swiftc -parse`.
- [ ] **Stap 2: Controleer** dat in de rest van de app niets `NetwerkLeider` of `NetwerkDeelnemer` maakt behalve `DartsApp`, en dat het maken lui gebeurt: alleen bij `BordenModel.begin` of `zoek`. Zo vraagt iOS geen toestemming bij een gewoon toernooi.
- [ ] **Stap 3: Commit** ("Network-framework voor toernooi op meerdere borden").

### Taak 4: Schermen, proefstanden, UI-test en documentatie

**Files:**
- Modify: `apple/Darts/DartsApp.swift` (`BordenModel` in de environment; bij proef een `NepNet`)
- Modify: `apple/Darts/Views/NieuwToernooiScherm.swift` (schakelaar)
- Modify: `apple/Darts/Views/StartScherm.swift` (knop Meedoen, Verder-kaart toont ook een deelnemend toernooi)
- Create: `apple/Darts/Views/MeedoenScherm.swift`
- Modify: `apple/Darts/Views/ToernooiScherm.swift`, `ToernooiEindeScherm.swift`
- Modify: `apple/Darts/Views/SpelScherm.swift`, `apple/Darts/State/Afronden.swift`
- Modify: `apple/Darts/State/Proef.swift`, `apple/Darts/Views/ProefSchermen.swift`, `scripts/schermen.sh`
- Modify: `apple/DartsUITests/DartsUITests.swift` (in `SpelsoortUITests`)
- Modify: `CLAUDE.md`

**Interfaces:**
- Consumes: `BordenModel` (Taak 2); `NetwerkLeider` en `NetwerkDeelnemer` (Taak 3).
- Produces: de schermen hieronder. Accessibility-ids staan tussen haakjes.

Wat de gebruiker ziet (teksten uit de spec, letterlijk):
- **Nieuw toernooi:**
  - een `Toggle` "Op meerdere borden" (`toernooiBorden`), standaard uit
  - voetregel: "Andere telefoons met de app in deze ruimte kunnen meedoen en tegelijk een potje bijhouden."
  - aan: Start roept `bordenModel.begin(t)` aan in plaats van alleen `toernooiModel.begin(t)`
- **Beginscherm:**
  - onder Nieuw potje (in de stijl van de andere tegels of als `.bordered`-knop) een knop "Meedoen met een toernooi" (`meedoenToernooi`)
  - staat er al een potje of toernooi open, dan eerst de bestaande `openPotjeVraag`
  - doet de telefoon mee, dan toont de Verder-kaart "Toernooi (meedoen)" met dezelfde knop "Verder spelen"
- **`MeedoenScherm`** (blad):
  - lijst van `bordenModel.gevonden` (`gevondenToernooi0…`); tik = `meedoen` en door naar het toernooischerm
  - leeg: "Geen toernooi gevonden. Zorg dat de andere telefoon het toernooi open heeft en in de buurt is." met een `ProgressView`
  - een toestemmingsfout toont de tekst uit Taak 3
- **Toernooischerm** (alleen als `bordenModel.rol != .geen`, anders precies zoals nu):
  - **Verbindingsregel** bovenaan (`bordenStatus`):
    - leider: "3 telefoons verbonden" (bij 1: "1 telefoon verbonden"), met daaronder de tip "Laat deze telefoon aan, liefst aan de lader: hij houdt het toernooi bij."
    - deelnemer verbonden: "Verbonden met het toernooi"
    - deelnemer niet verbonden: "Verbinding met het toernooi kwijt — je lopende potje gaat gewoon door"
  - **"Vrije potjes"** vervangt de kaart Volgende potje: één `VolgendeKaart` per vrij potje (`toernooiVrij0…`, knop Start, `toernooiStart0…`).
    - Start: "Wie begint?" zoals nu, dan `vraagStart`. Bij `true` start het potje via `model.start(...)` zoals nu.
    - De startknoppen zijn uit als een deelnemer `leiderBereikbaar == false` heeft.
  - **"Nu bezig"**: een kaart per `bezig`-potje (`toernooiBezig0…`) met de namen, de telefoonnaam en de tussenstand ("1–0 · Jan 140, Piet 261"). Bij een eigen potje staat er een knop "Verder spelen" die het spelscherm opent.
  - Leider: bij andermans potje staat een menu "Potje vrijgeven". De vraag: "Potje vrijgeven?" / "Gebruik dit als die telefoon weg is. Een uitslag die daarna nog komt, telt niet."
  - `melding` toont kort onderaan, zoals de bestaande foutmeldingen.
  - **Menu:**
    - leider: "Toernooi stoppen", met in de vraag de lopende potjes op andere borden als die er zijn
    - deelnemer: "Toernooi verlaten" (`toernooiVerlaten`), met de waarschuwing uit de spec als er een lopend potje of een wachtende uitslag is
  - **"Uitslag aanpassen":** via `vraagHeropen`; kan alleen als `kanHeropenen`. In de stand en het programma telt `oudSpel` mee zolang het potje opnieuw gespeeld wordt.
  - **Leider:** `UIApplication.shared.isIdleTimerDisabled = true` op het toernooischerm zolang `rol == .leider` (net als op het spelscherm). Bij weggaan weer uit, behalve als het spelscherm hem zelf aanzet.
- **Spelscherm (toernooipotje):**
  - na elke afgeronde beurt `bordenModel.tussenstand(id, spel)` als `rol != .geen`
  - `terugNaarToernooi`, en net zo `Afronden`:
    - leider: `bewaarToernooipotje` zoals nu, plus `potjeKlaar`
    - deelnemer: alleen `potjeKlaar`, geen `Uitslag` bewaren
  - stoppen zonder uitslag ("Potje beëindigen") bij een bordenpotje: `stopPotje`
- **Eindscherm toernooi:** bij een deelnemer niet bewaren als `ToernooiUitslag`; delen mag wel.

Proefstanden (met `NepNet` en een nagebootste tweede telefoon die niets terugstuurt):
- `-dartsProef borden`: leider, 4 spelers, 2 telefoons, potje 0 bezig op "Bord 2" met tussenstand, één vrij potje
  - `-dartsScherm toernooi` → `7g-borden-leider`, `7g2-borden-leider-donker`
- `-dartsProef borden-deelnemer`: deelnemer, verbinding kwijt
  - `-dartsScherm toernooi` → `7h-borden-deelnemer-kwijt`
- `-dartsScherm meedoen`: met één gevonden toernooi "Jan, Piet, Klaas, Kees · 501" → `7i-meedoen`
- `-dartsScherm meedoen-leeg` → `7i2-meedoen-leeg`

- [ ] **Stap 1: Schrijf de UI-test** `testBordenVrijEnBezig` in `SpelsoortUITests`:
  - start met `-dartsProef borden -dartsScherm toernooi`
  - controleer dat `bordenStatus`, `toernooiBezig0` en `toernooiVrij0` bestaan
  - tik `toernooiStart0`, kies de beginner en controleer dat het spelscherm opent (`toetsOK` bestaat)

  En `testNieuwToernooiSchakelaarStandaardUit`: in `-dartsScherm toernooinieuw` bestaat `toernooiBorden` en staat hij uit.
- [ ] **Stap 2: Bouw** de schermen, de proefstanden en `schermen.sh` volgens de lijst hierboven. Controleer met `swiftc -parse` en de glascontrole.
- [ ] **Stap 3: Werk `CLAUDE.md` bij:**
  - rijen voor `Kern/Borden.swift`, `State/BordKanaal.swift`, `BordenModel.swift`, `BordNetwerk.swift` en `Views/MeedoenScherm.swift`
  - de nieuwe sleutels `darts.borden.*`
  - de nieuwe proefstanden en schermen
  - de regel "alleen de leider bewaart uitslagen"
- [ ] **Stap 4: Schrijf in het verslag een checklist voor Dirk** (twee iPhones, TestFlight):
  1. Toernooi met "Op meerdere borden" starten, toestemming geven.
  2. Op telefoon 2 meedoen.
  3. Op beide een potje starten.
  4. Op telefoon 2 een potje uitspelen: de stand werkt op beide bij.
  5. Telefoon 2 even in vliegtuigmodus tijdens een potje, uitspelen, vliegtuigmodus uit: de uitslag komt aan.
  6. Op telefoon 1 de app even sluiten en weer openen: telefoon 2 verbindt opnieuw.
  7. Toernooi verlaten en toernooi stoppen.
- [ ] **Stap 5: Draai** `swift test` (Kern PASS) en de glascontrole (schoon).
- [ ] **Stap 6: Commit** ("Schermen voor toernooi op meerdere borden, proefstanden en UI-test").
