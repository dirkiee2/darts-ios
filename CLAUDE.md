# Darts — iPhone-app: uitleg voor Claude

Darts-app in SwiftUI: X01 (301/501/701, double-in, legs en sets, 1–4 spelers, stem en statistieken), toernooi, oefenspellen, Cricket (2–4 spelers) en een Dartbot-tegenstander. Dirk is de eigenaar. Hij is geen programmeur:
**praat Nederlands met hem, leg dingen simpel uit en houd technische details kort.**

Ontwerp: `docs/superpowers/specs/2026-12-11-darts-design.md`. Plan: `docs/superpowers/plans/2026-12-11-darts-app.md`.
Uitbreidingen (301/701, toernooi, oefenen, Cricket, Dartbot): `docs/superpowers/specs/2026-12-11-uitbreidingen-design.md` en `docs/superpowers/plans/2026-12-11-uitbreidingen.md`.

## Spelregels (altijd)
- Deze repository is **openbaar**: geen geheimen, geen persoonlijke gegevens. Voorbeeldnamen zijn verzonnen (Jan, Piet).
- Minimaal iOS 26, alleen iPhone, Swift 6. Wat alleen in iOS 27 bestaat altijd achter `if #available(iOS 27.0, *)`.
- Alle teksten in de app in gewoon Nederlands; kopjes als gewone zin.
- Vormgeving zoals de Poule-app (`Views/Stijl.swift`): gegroepeerde systeemachtergrond, effen kaarten (`Color.kaart`,
  `KaartHoek.buiten` = 26, `.continuous`), systeemknoppen. Glas alleen voor wat boven de inhoud zweeft (bovenbalk, legmelding).
  `python3 tools/liquid-glass/check_glass.py apple --target 26.0 --strict` moet schoon blijven.
- Uploaden naar TestFlight alleen als Dirk erom vraagt.

## Bouwen en testen
Er is geen Mac. Alles bouwt bij GitHub:
- `ios.yml` bij elke push: Liquid Glass-controle, unit- en UI-tests in de simulator, schermafbeeldingen (artefact *Schermafbeeldingen*; bekijk ze na elke wijziging aan de schermen).
- Kern testen op Linux: `swift test` in de hoofdmap (alleen `Kern/`, zonder SwiftUI).
- Hele CI vanaf de branch: `bash scripts/ci.sh` (start `ios.yml`, wacht ± 13 minuten, print fouten, zet de schermafbeeldingen in `shots/`).
- `naar-testflight.yml` met de hand: naar TestFlight (geheimen `ASC_KEY_ID`, `ASC_ISSUER_ID`, `ASC_KEY_P8`, `APPLE_TEAM_ID`). Buildnummer = runnummer.

## Opbouw
Alles onder `apple/Darts/`. Bewaard op het toestel: `darts.lopend` (X01), `darts.cricket`, `darts.toernooi` (lopende potjes, JSON; hooguit één potje tegelijk open, `OpenPotje` vraagt eerst), `darts.lopend.toernooiWedstrijd` (welke toernooiwedstrijd het X01-potje is; apart gehouden zodat het `darts.lopend`-formaat gelijk blijft) en SwiftData (`Uitslag`, `ToernooiUitslag`, `OefenUitslag`), geopend via `State/Opslag.swift` (één plek voor app én migratietest; lukt openen niet, dan terugval op alleen geheugen). Nieuw `@Model` of nieuw veld: altijd een standaardwaarde in de declaratie. `DartsTests/OudeSchemas.swift` bevat bevroren kopieën van de opslag van TestFlight-build 1 en 2 (niet aanpassen); `MigratieTests` bewijst dat die nog open gaat.

| Pad | Wat |
|---|---|
| `Kern/Spel.swift`, `SpelCijfers.swift` | Rekenkern zonder SwiftUI. `Instellingen` (startscore 301/501/701, legs, sets, beginner, double-in, dartbot-niveau). `beurten` bevat afgeronde beurten. Bij invoer per pijl bevat lopend maximaal twee pijlen en bewaart Beurt.worpen de echte worpen voor correcties (beide optioneel voor oudere potjes). X01Pijl.swift rekent double-in mee. `stand` speelt ze opnieuw af (rest, legs, sets, wie gooit, winnaar). Bust = 0 punten, 3 pijlen. Onmogelijke totalen worden geweigerd (`Invoerfout`), ook vóór je "in" bent bij double-in (dan alleen totalen met dubbel/Bull als eerste pijl). Beginner gaat om en om over het hele potje. `SpelCijfers`: extra cijfers per speler uit de beurten (eerste-9-gemiddelde, kansen en benut, minste pijlen, scorebereiken). |
| `Kern/Uitgooi.swift` | Uitgooi-tips 2–170 (berekend: minste pijlen, dan voorkeur T20/T19 en D20/D16), `kanUitgooien`, `minstePijlen`, `mogelijkeTotalen`, `mogelijkeDoubleInTotalen`. |
| `Kern/Cricket.swift`, `State/CricketModel.swift` | Cricket (2–4 spelers): `pijlen` is de bron. Het model bewaart het potje onder `darts.cricket`. `keer` springt na elke pijl terug naar enkel. |
| `Kern/Toernooi.swift`, `State/ToernooiModel.swift`, `ToernooiUitslag.swift` | Toernooi: poule (alle paren, vanaf 4 spelers nooit twee potjes achter elkaar), `NaPoule` (niets/finale/halve finales), ranglijst met onderlinge vergelijking. Model bewaart onder `darts.toernooi`; afgelopen toernooi als `ToernooiUitslag`, de potjes als `Uitslag` met `toernooiID`. |
| `Kern/Oefenen.swift`, `State/OefenModel.swift`, `OefenUitslag.swift` | Vijf oefenspellen (`OefenSoort`): Bob's 27, Rond de klok, Uitgooi-training (bereiken), Shanghai, Halve It. Score en record per naam en spel; bewaard bij "Nog een keer" of "Klaar", niet na ongedaan maken. |
| `Kern/Dartbot.swift`, `Toeval.swift` | Dartbot niveau 1–10 (gemiddelde 20…100): kiest per pijl een doel, kansen lopen lineair met het niveau. `Toeval` is een zaadbare generator (SplitMix64) zodat tests vast staan. |
| `Kern/Omroep.swift`, `State/Stem.swift` | `Omroep` bedenkt wat de stem zegt (Linux-testbaar); `Stem` spreekt het uit (nl-NL, onderbreekt een lopende zin, stopt bij ongedaan). Eén schakelaar voor X01, Cricket en Oefenen (`darts.stem`, knop `stem` in elke werkbalk). Een nieuw potje (`zet`) zwijgt de stem. |
| `State/SpelModel.swift` | Cijferblok-invoer, vraag "met hoeveel pijlen uitgegooid?" (alleen als het met minder dan 3 kan), bewaart het potje als JSON onder `darts.lopend`; `toernooiNummer` als het een toernooipotje is. Dartbot (speler 2 als `Instellingen.dartbot` gezet is): `botDenkt`, `botPijlen`, `wachtijd` (1,5 s; tests `.zero`), `botTaak` (geannuleerd bij stoppen, ongedaan, nieuw potje, scherm weg of stopvenster open). De bot plant en gooit alleen zolang het spelscherm in beeld is (`hervatBot`/`pauzeBot`). Ongedaan haalt jouw laatste beurt én de bot-beurt weg (`kanOngedaan`). De bot telt niet mee in de statistieken (`Uitslag.bot`). |
| `State/Uitslag.swift`, `Statistiek.swift` | SwiftData-model van een afgelopen potje (X01 of Cricket; `Uitslag.van(spel)`), bewaard bij Revanche of Klaar (`bewaarToernooipotje` vervangt een eerdere rij van dezelfde wedstrijd). `Afronden`: een potje met winnaar dat nog openstaat wordt bewaard (in het toernooi gezet) voordat een ander potje begint. `Statistiek`: cijfers per speler over alle potjes (naam zonder hoofdletters/spaties aan het eind), laatste 30 potjes in de grafiek, Cricket-regel. |
| `State/Voorkeuren.swift` | Laatste 8 namen (+ aparte oefennaam), startscore, legs, sets, aantal spelers, double-in, Cricket-instellingen, Dartbot aan/niveau, stem; `darts.*`-sleutels in UserDefaults. Ook de instellingen van het laatst gestarte gewone potje (`darts.laatsteX01`, `darts.laatsteCricket` als JSON, ongeldig = nil) voor de kaart "Nog een keer" op het beginscherm (`LaatstePotje`: beginner schuift op, bij Dartbot niet). |
| `State/Proef.swift`, `Views/ProefSchermen.swift` | Alleen voor tests en schermafbeeldingen, in een eigen opslag (raakt echte gegevens niet). `-dartsProef leeg|opnieuw|twee|een|vier|einde|eindevier|doublein|bot|bot-denkt|bot-uitgooi|cricket|cricket-drie|cricket-vier|cricket-einde|toernooi|toernooiklaar` (de bot wacht dan een uur). `opnieuw` = geen open potje, wel uitslagen en een bewaard vorig potje (Jan – Piet, 501, best of 3): toont de kaart Nog een keer. `-dartsScherm spel|cricket|nieuw|nieuw-bot|nieuw-vier|nieuw-cricket|uitslagen|uitslag|uitslag-cricket|statistieken|statistieken-cricket|statistieken-oefenen|toernooi|toernooinieuw|toernooieinde|oefenen|oefen-bobs27|oefen-klok|oefen-klokbijna|oefen-uitgooi|oefen-shanghai|oefen-halveit|oefen-eerste|oefen-einde`. Verder -dartsFinish YES (bij twee staat er één T20), -dartsPerPijl YES (bij twee staan er twee T20’s), `-dartsLegs 1`, `-dartsKeer 3` (Treble voorgekozen), `-dartsBotWacht <ms>` (UI-test). Nieuwe schermen: voeg hier én in `StartScherm` (`-dartsScherm`) en `scripts/schermen.sh` toe. |
| `Views/StartScherm.swift`, `StartTegels.swift` | Beginscherm: Verder spelen (X01, Cricket, toernooi), tegels onder Nieuw potje (potje, toernooi, oefenen), laatste uitslagen, statistieken. |
| `Views/NieuwPotjeScherm.swift`, `NieuwToernooiScherm.swift` | Vensters: spel (X01 301/501/701 of Cricket), spelers, legs, sets, wie begint, double-in; bij X01 met 1 speler ook Tegenstander (Niemand/Dartbot, niveau 1–10, double-in dan weg). Toernooi: spelers, potje-instellingen, na de poule. |
| `Views/SpelScherm.swift`, `EindeScherm.swift` | Spelers naast elkaar (`SpelerKaart`, kleiner bij 3–4), invoerregel, `SnelKnoppen`, `Cijferblok` of PijlInvoer, gekozen met de menuknop `kiesInvoer` (Totaal, Per pijl, Alleen bij finish; darts.scoreInvoer, terugval op darts.perPijl). Alleen bij finish schakelt per beurt automatisch. Scherm blijft aan. Einde van het potje met cijfers; bij een toernooipotje één knop terug naar het toernooi. |
| `Views/CricketScherm.swift`, `CricketBord.swift`, `CricketEindeScherm.swift` | Krijtbord met kolommen per speler en de getallen in het midden; knoppen minstens 64 pt, het bord krimpt mee. |
| `Views/ToernooiScherm.swift`, `ToernooiEindeScherm.swift` | Stand, volgende potje ("Wie begint?"), programma, knock-out; eindscherm met winnaar en eindstand. |
| `Views/OefenenScherm.swift`, `OefenSpelScherm.swift`, `OefenEindeScherm.swift` | Lijst van de vijf spellen met je beste score; schermvullend spel met grote knoppen; resultaat met record. |
| `Views/UitslagenScherm.swift`, `StatistiekenScherm.swift` | Lijst en detail van uitslagen (toernooi neemt zijn potjes mee); statistieken met grafiek, overzicht, Cricket en oefenen. |
| `Views/DeelUitslag.swift` | Knop "Deel uitslag" (`deelUitslag`, `ShareLink`) op de eindschermen van X01 (niet bij een toernooipotje), Cricket en toernooi: `DeelKnop` maakt één keer met `ImageRenderer` een plaatje (390 pt, lichte stand) van `DeelPotje` (X01 en Cricket) of `DeelToernooi` (in `DeelKader`, vaste beker zonder animatie). |
| `Views/Stijl.swift` | Kleuren, kaarten, kopjes, knopstijl en cijferopmaak. `Opmaak`: getallen en datums altijd met `Locale(identifier: "nl_NL")` (komma, 24 uur), ook op een telefoon met een andere regio; gebruik nooit `.formatted()` of `String(format:)` zonder die locale. |

Swift-compiler bij GitHub: houd uitdrukkingen klein, anders "unable to type-check".
Icoon opnieuw maken: `python3 scripts/maak-icoon.py apple/Darts/Assets.xcassets/AppIcon.appiconset/AppIcon.png`.
