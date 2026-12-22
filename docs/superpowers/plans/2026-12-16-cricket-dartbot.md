# Cricket tegen Dartbot (en een kortere titel bij double-in): plan

Doel: wie alleen is, kan ook Cricket spelen tegen Dartbot (niveau 1–10), net zo vanzelfsprekend als X01 tegen Dartbot.
Daarnaast een kleine verbetering: de titel van het X01-spelscherm wordt bij double-in of 301/701 afgekapt ("501 double-in ·…").

Regels die altijd gelden: zie `CLAUDE.md` (iOS 26, Swift 6, Nederlands, openbare repo, Liquid Glass-controle schoon,
uitdrukkingen klein houden). Bestaande opgeslagen potjes (`darts.cricket`, `darts.laatsteCricket`) moeten blijven openen.

## Taak C1: rekenkern (`Kern/`, Linux-testbaar)
- `CricketInstellingen` krijgt `var dartbot: Int? = nil`. Gezet = speler 2 (index 1) is Dartbot met dat niveau.
  Geldig alleen als `dartbot == nil` of (`1...10` en precies 2 spelers). Oude JSON zonder het veld decodeert als nil.
  Neem de nieuwe regel op in `CricketSpel.geldig`.
- Nieuw `Kern/CricketBot.swift`: `struct CricketBot { init(niveau:); func pijl(stand: CricketStand, ik: Int, rng: inout some RandomNumberGenerator) -> (doel: Int?, keer: Int) }`.
  - Doelkeuze (eenvoudig en voorspelbaar):
    1. Staat Dartbot achter of gelijk in punten en is er een getal dat hij dicht heeft (3 marks) terwijl de ander het nog
       open heeft: mik op de treble van het hoogste zo'n getal (Bull: op de bull) om te scoren.
    2. Anders: mik op het hoogste getal dat hij zelf nog open heeft (20 → 15, dan Bull); treble, bij Bull de bull.
    3. Alles dicht maar nog niet gewonnen (achter in punten): scoren zoals in 1.
  - Raakkans: dezelfde niveaukansen als `Dartbot` (maak `Dartbot.Kansen` `internal` en hergebruik hem, niet kopiëren).
    Mikken op treble N: treble met kans `treble`; anders met kans `enkel` een enkel N; anders een buurgetal op het bord
    (via de bordvolgorde) als enkel, wat telt als mis als het buurgetal geen Cricket-getal is; met kans `ernaast` naast het bord (mis).
    Mikken op de bull: bull (keer 2) met kans `bull`, anders 25 (keer 1) met kans `(enkel − bull) / 2`, anders mis.
  - Geeft altijd een geldige pijl voor `CricketSpel.gooi` (nooit 25 met keer 3).
- Tests (`DartsTests/CricketBotTests.swift`, ook in `Package.swift`): vaste `VasteToeval`-zaad.
  - Geldige pijlen bij duizenden worpen.
  - Gemiddelde marks per ronde stijgt met het niveau (niveau 1 < niveau 5 < niveau 10), ruwweg niveau 1 ≈ 0,8–1,4 en niveau 10 ≈ 3–4,5.
  - Een hele leg tegen zichzelf (bot tegen bot via `CricketSpel`) eindigt binnen een redelijk aantal pijlen (< 300) bij niveau 1 en 10.
  - Doelkeuze: met 20 open mikt hij op 20; achter in punten met 20 dicht en de ander open mikt hij op 20 om te scoren.
  - Oude JSON zonder `dartbot` opent nog; `dartbot` met 3 spelers wordt geweigerd.

## Taak C2: model (`State/CricketModel.swift` e.a.)
Zelfde gedrag als Dartbot in X01 (`SpelModel`): lees dat eerst en volg dezelfde namen en opbouw.
- `botDenkt`, `wachtijd` (standaard 1,5 s voor de eerste pijl, daarna ± 0,7 s per pijl zodat je de marks ziet verschijnen;
  tests `.zero`), `botTaak` (geannuleerd bij stoppen, ongedaan, nieuw potje, scherm weg of stopvenster open),
  `hervatBot()` / `pauzeBot()` (alleen gooien zolang het scherm in beeld is), `-dartsBotWacht <ms>` werkt ook hier.
- Dartbot gooit zijn drie pijlen één voor één via dezelfde weg als de mens (`spel.gooi`), zodat stem en meldingen werken.
- Invoer van de mens wordt geweigerd zolang Dartbot aan de beurt is.
- Ongedaan: haalt de pijlen van Dartbot ná jouw laatste pijl weg én jouw laatste pijl (`kanOngedaan` alleen als jij al gegooid hebt).
  Daarna plant Dartbot opnieuw als hij aan de beurt is.
- Revanche en "Nog een keer": precies zoals X01 met Dartbot (revanche wisselt de beginner; `LaatstePotje.volgende` laat de beginner bij Dartbot staan: voeg die uitzondering ook voor Cricket toe).
- `Uitslag.van(_ c: CricketSpel)` zet `u.bot = c.instellingen.dartbot`, zodat Dartbot niet in de statistieken telt
  (`Statistiek.telt` doet de rest; controleer de Cricket-regel in de statistieken).
- `Voorkeuren`: de laatste Cricket-instellingen valideren ook `dartbot` (nil of 1...10 met 2 spelers).

## Taak C3: schermen
- `NieuwPotjeScherm`: bij Cricket kan je ook 1 speler kiezen; dan verschijnt Tegenstander met alleen Dartbot en het niveau
  (Cricket alleen zonder tegenstander kan niet). De bestaande X01-keuze blijft precies zoals hij is. Uitleg-voettekst:
  "Hoe hoger het niveau, hoe beter Dartbot gooit." "Wie begint" werkt zoals bij X01 tegen Dartbot (lees `NieuwPotjeScherm` en volg dat precies); de tweede naam is "Dartbot".
- `CricketScherm`: kolomnaam "Dartbot"; in de beurtregel "Dartbot gooit…" met een klein voortgangsteken (zoals X01);
  knoppen uit (gedimd) zolang Dartbot aan de beurt is; `hervatBot` bij verschijnen, `pauzeBot` bij weggaan of stopvenster.
- Beginscherm-kaart "Verder spelen" en "Nog een keer" tonen "Dartbot" gewoon als tweede naam.
- `Proef`: `-dartsProef cricket-bot` (Jan tegen Dartbot niveau 5, halverwege een leg, Jan aan de beurt) en
  `-dartsScherm nieuw-cricket-bot` (venster Nieuw potje met Cricket, 1 speler). Schermafbeeldingen in `scripts/schermen.sh`:
  `9o-cricket-bot`, `9o2-cricket-bot-donker`, `9p-nieuw-cricket-bot`. Ook in de tabel van `CLAUDE.md`.
- UI-test `testCricketTegenDartbot`: start via de proef (met `-dartsBotWacht 0`), gooi drie pijlen, controleer dat Dartbot
  daarna zijn beurt gooit en dat Jan weer aan de beurt is; ongedaan zet Jan terug vóór zijn laatste pijl.

## Taak C4: titel X01-spelscherm
- `SpelScherm.titel`: alleen "Leg 2" of "Set 1 · Leg 2" (of "Afgelopen"). De spelvorm ("301", "701", "501 double-in")
  gaat als ondertitel met `.navigationSubtitle(...)` (iOS 26), alleen als het niet gewoon 501 is.

## Controle
`swift test` groen, glas-controle schoon, CI groen op `xcode-27`, schermafbeeldingen bekeken (licht/donker, Cricket met
Dartbot, venster, X01 double-in titel). Opus-review per taak; laatste controle door de hoofdsessie. TestFlight alleen als Dirk het vraagt.
