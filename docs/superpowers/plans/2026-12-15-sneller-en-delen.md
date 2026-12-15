# Sneller spelen en uitslag delen — plan

Doel: de app blijft een licht alternatief voor DartCounter (geen account, geen internet), maar is sneller te bedienen
en een uitslag gaat met één tik de groepsapp in. Basis: bouw 6 (`3605b2f`, per pijl tellen, 180-melding, alle snelknoppen in beeld).

## Globale eisen (gelden voor elke taak)
- iOS 26, alleen iPhone, Swift 6 strikte concurrency. Wat alleen iOS 27 heeft achter `if #available(iOS 27.0, *)`.
- Alle teksten gewoon Nederlands; kopjes als gewone zin. Voorbeeldnamen alleen verzonnen (Jan, Piet, Klaas, Kees, Mark).
- Vormgeving zoals `Views/Stijl.swift`: effen kaarten (`Color.kaart`, `KaartHoek.buiten`, `.continuous`), systeemknoppen.
  Glas alleen voor wat boven de inhoud zweeft. `python3 tools/liquid-glass/check_glass.py apple --target 26.0 --strict` blijft schoon.
- Getallen en datums via `Opmaak` (nl_NL). Nooit `.formatted()` of `String(format:)` zonder die locale.
- Houd Swift-uitdrukkingen klein (de compiler bij GitHub geeft anders "unable to type-check").
- Kern-tests op Linux: `swift test` in de hoofdmap. De app zelf bouwt alleen bij GitHub (er is geen Mac hier).
- Nieuwe schermstand voor schermafbeeldingen: in `State/Proef.swift`, `StartScherm.opstartScherm()` en `scripts/schermen.sh`; bijwerken in `CLAUDE.md`.
- Toegankelijkheid: elke knop een duidelijke Nederlandse `accessibilityLabel`; knoppen minstens 44 pt hoog.

## Taak 1: één knop voor de invoerkeuze
Nu staan in de invoerregel van `SpelScherm` een menu ("Per pijl ⌄") én een schakelaar naast elkaar (`Views/InvoerKeuze.swift`).
Als de schakelaar uit staat leest het als "Per pijl", terwijl je op totaal invoert: verwarrend en druk.

Maak er één knop van: een `Menu` waarvan het label de huidige keuze toont met een symbool en een pijltje omlaag:
- `.totaal` → "Totaal", symbool `number`
- `.perPijl` → "Per pijl", symbool `target`
- `.finish` → "Bij finish", symbool `flag.checkered`

In het menu de drie keuzes (`ScoreInvoer.titel`) met een vinkje bij de huidige, zoals nu. De bevestigingsvraag bij het
wisselen met invoer blijft precies zoals nu. Label: subheadline, medium, accentkleur, minimaal 44 pt hoog, `.fixedSize()`,
`dynamicTypeSize(...xLarge)` blijft. Het label mag een zachte achtergrond krijgen (`Color.vlak` in een `Capsule`) zodat het
als knop herkenbaar is. Accessibility: label "Invoer", waarde de huidige keuze; id blijft `kiesInvoer`.
Haal de schakelaar (`perPijl`) weg en pas `DartsUITests` aan die de schakelaar gebruiken (via het menu kiezen, zoals de test
die al `kiesInvoer` gebruikt). `DartsApp.swift` en `SpelModel.zetPerPijl` alleen aanpassen als ze daardoor ongebruikt raken.

Controle: de UI-tests bij GitHub slagen; op de schermafbeeldingen `3-spel-twee`, `3p-per-pijl`, `3f-finish` en `3d-spel-vier`
staat één nette knop rechts in de invoerregel en past alles op één regel.

## Taak 2: "Nog een keer" op het beginscherm, en lichter laden
**Nog een keer.** Als er geen potje en geen toernooi openstaat, staat bovenaan het beginscherm (op de plek van de
Verder-kaart) een kaart om met één tik hetzelfde potje als de vorige keer te beginnen.
- Bewaar in `Voorkeuren` de instellingen van het laatst gestarte gewone potje (dus niet een toernooipotje):
  X01 `Instellingen` als JSON onder `darts.laatsteX01`, Cricket `CricketInstellingen` als JSON onder `darts.laatsteCricket`,
  en welke van de twee het laatst was (`laatsteIsCricket` bestaat al). Opslaan op het moment dat `NieuwPotjeScherm` start,
  en ook bij Revanche hoeft niets extra: dezelfde instellingen.
- De kaart (`kaartStijl()`), in de stijl van `VerderKaart` maar rustiger: bovenregel "Vorige potje" (secondary) met rechts
  de spelvorm ("501", "301 double-in", "Cricket", met "· best of 3 legs" of "· 3 sets" als dat meer dan 1 is, en
  "· Dartbot niveau 5" bij de bot); daaronder de namen ("Jan – Piet", bij de bot "Jan – Dartbot"); daaronder een volle
  knop "Nog een keer" met symbool `arrow.clockwise` (zelfde vorm als de knop in `VerderKaart`: capsule, accentkleur,
  tekst `Color(UIColor.systemBackground)`, minHeight 48). Id `nogEenKeer`.
- Tik: `OpenPotje.startX01`/`startCricket` met die instellingen, dan het spelscherm openen (zoals na het venster).
  De beginner wisselt: bij X01 en Cricket begint nu de speler ná de beginner van de vorige keer (als het spel die instelling
  kent; kijk in `Kern/Spel.swift` en `Kern/Cricket.swift` hoe de beginner heet). Bij de bot gewoon zoals bewaard.
- Als de kaart er staat, blijft "Nieuw potje" eronder als `.bordered` knop (zoals nu wanneer er iets openstaat).
- Geen bewaarde instellingen (nieuwe gebruiker of ongeldige JSON): geen kaart, scherm zoals nu.
- Proefstand: `-dartsProef opnieuw` = geen open potje, wel uitslagen zoals `leeg` niet heeft; bewaar vorige X01-instellingen
  Jan – Piet, 501, best of 3. Schermafbeelding `1e-start-opnieuw` (licht) en `1f-start-opnieuw-donker` (donker).
- Unit-test (DartsTests): opslaan en teruglezen van de laatste instellingen in `Voorkeuren` met een eigen `UserDefaults(suiteName:)`,
  en dat ongeldige JSON `nil` geeft.

**Lichter laden.** `StartScherm` haalt nu alle uitslagen op om er 5 te tonen. Gebruik een `Query` met `FetchDescriptor`
en `fetchLimit` 60 voor `Uitslag` (nieuwste eerst) en 6 voor `ToernooiUitslag`. Toernooipotjes worden in de lijst
verborgen, daarom 60 en niet 5. Gedrag blijft verder gelijk.

Controle: unit- en UI-tests bij GitHub slagen; schermafbeeldingen `1-start` (ongewijzigd), `1b-start-leeg` (geen kaart),
`1e-start-opnieuw` (kaart, netjes in licht en donker).

## Taak 3: uitslag delen als plaatje
Op de eindschermen van X01 (`EindeScherm`), Cricket (`CricketEindeScherm`) en het toernooi (`ToernooiEindeScherm`)
een knop "Deel uitslag" (`ShareLink`, symbool `square.and.arrow.up`) die een plaatje deelt.
- Het plaatje: een aparte, vaste weergave (geen knoppen) op `Color(UIColor.systemGroupedBackground)` in lichte stand,
  breedte 390 pt, met bovenaan klein "Darts" en de datum (`Opmaak`), dan de beker, "Jan wint!", de stand ("2 – 1 in legs")
  en dezelfde cijferkaart als op het scherm (`CijferKaart` voor X01; voor Cricket en toernooi wat dat scherm al toont).
  Altijd `environment(\.colorScheme, .light)` en `dynamicTypeSize(.large)` zodat het plaatje er altijd hetzelfde uitziet.
- Maken met `ImageRenderer` (scale 3) op de main actor; deel als `Image` met `SharePreview("Uitslag", image: …)`.
  Maak het plaatje één keer (bij verschijnen), niet bij elke herberekening van `body`.
- Plaats: onder de knoppen, boven "Laatste beurt terugdraaien": een knop `.bordered`, capsule, `.controlSize(.large)`,
  volle breedte, label `Label("Deel uitslag", systemImage: "square.and.arrow.up")`. Id `deelUitslag`.
  Bij een toernooipotje (alleen "Terug naar het toernooi") geen deelknop; bij het toernooi-eindscherm wel.
- Geen extra rechten of instellingen nodig (ShareLink).

Controle: tests bij GitHub slagen; schermafbeeldingen `4-einde`, `4c-einde-vier`, `9d-cricket-einde`, `7d-toernooi-einde`
tonen de knop netjes. Een UI-test tikt op `deelUitslag` en ziet het deelvenster verschijnen (en sluit het weer).
