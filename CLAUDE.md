# Darts — iPhone-app: uitleg voor Claude

Darts-teller (501, legs en sets, 1 of 2 spelers) in SwiftUI. Dirk is de eigenaar. Hij is geen programmeur:
**praat Nederlands met hem, leg dingen simpel uit en houd technische details kort.**

Ontwerp: `docs/superpowers/specs/2026-12-11-darts-design.md`. Plan: `docs/superpowers/plans/2026-12-11-darts-app.md`.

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
| Pad | Wat |
|---|---|
| `Kern/Spel.swift` | Rekenkern zonder SwiftUI. `beurten` is de bron; `stand` speelt ze opnieuw af (rest, legs, sets, wie gooit, winnaar). Bust = 0 punten, 3 pijlen. Onmogelijke totalen worden geweigerd (`Invoerfout`). Wie de leg begint gaat om en om over het hele potje. |
| `Kern/Uitgooi.swift` | Uitgooi-tips 2–170 (berekend: minste pijlen, dan voorkeur T20/T19 en D20/D16), `kanUitgooien`, `minstePijlen`, `mogelijkeTotalen`. |
| `State/SpelModel.swift` | Cijferblok-invoer, vraag "met hoeveel pijlen uitgegooid?" (alleen als het met minder dan 3 kan), bewaart het lopende potje als JSON onder `darts.lopend`. Dartbot (speler 2 als `Instellingen.dartbot` gezet is): `botDenkt`, `botPijlen`, `wachtijd` (1,5 s; tests `.zero`), `botTaak` (wordt geannuleerd bij stoppen, ongedaan, nieuw potje, scherm weg of het stopvenster open). De bot plant en gooit alleen zolang het spelscherm in beeld is (`hervatBot`/`pauzeBot`, volle `wachtijd` na het openen). Ongedaan maken stopt ook de stem (ook zonder bot). Ongedaan haalt jouw laatste beurt én de bot-beurt weg (`kanOngedaan`). De bot telt niet mee in de statistieken (`Uitslag.bot`). |
| `State/Uitslag.swift` | SwiftData-model van een afgelopen potje (`Uitslag.van(spel)`), bewaard bij Revanche of Klaar. |
| `State/Voorkeuren.swift` | Laatste 8 namen, legs, sets en aantal spelers. |
| `State/Proef.swift` | `-dartsProef leeg|twee|een|einde`: voorbeeldpotjes in een eigen opslag (raakt echte gegevens niet). `-dartsScherm spel|nieuw|uitslagen` opent dat scherm. `-dartsLegs 1` voor de UI-test. `-dartsProef bot|bot-denkt|bot-uitgooi` (Dartbot-potje; de bot wacht dan een uur), `-dartsScherm nieuw-bot`, `-dartsBotWacht <ms>` (korte wachttijd voor de UI-test). |
| `Views/StartScherm.swift` | Beginscherm: Verder spelen, Nieuw potje, laatste uitslagen. |
| `Views/NieuwPotjeScherm.swift` | Venster: spelers, legs, sets, wie begint; bij X01 met 1 speler ook Tegenstander (Niemand/Dartbot, niveau 1–10, double-in dan weg). |
| `Views/SpelScherm.swift` | Spelers naast elkaar (`SpelerKaart`), invoerregel, `SnelKnoppen`, `Cijferblok`. Scherm blijft aan. |
| `Kern/Cricket.swift`, `State/CricketModel.swift` | Cricket (2–4 spelers): `pijlen` is de bron. Het model bewaart het lopende potje onder `darts.cricket` (los van `darts.lopend`; hooguit één potje tegelijk open, `OpenPotje` vraagt eerst). `keer` springt na elke pijl terug naar enkel. |
| `Views/CricketScherm.swift`, `CricketBord.swift`, `CricketEindeScherm.swift` | Krijtbord met kolommen per speler en de getallen in het midden; knoppen minstens 64 pt, het bord krimpt mee. Proefstanden `-dartsProef cricket|cricket-drie|cricket-vier|cricket-einde`, `-dartsScherm cricket|nieuw-cricket|uitslag-cricket|statistieken-cricket`, `-dartsKeer 3` (Treble voorgekozen). `ProefSchermen.swift` is alleen voor schermafbeeldingen. |
| `Views/EindeScherm.swift`, `Views/UitslagenScherm.swift` | Einde van het potje met cijfers; lijst en detail van uitslagen. |

Swift-compiler bij GitHub: houd uitdrukkingen klein, anders "unable to type-check".
Icoon opnieuw maken: `python3 scripts/maak-icoon.py apple/Darts/Assets.xcassets/AppIcon.appiconset/AppIcon.png`.
