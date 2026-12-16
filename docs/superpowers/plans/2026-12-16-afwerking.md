# Afwerking na de ontwerpcontrole — plan

Bron: een ontwerpcontrole van alle 84 schermafbeeldingen (build 11). De bevindingen staan hieronder met hun code
(F = fout, O = ontwerp, G = gebruik); per punt is vastgelegd wat we doen.
Doel: spelen gaat sneller en met minder mistikken, de donkere stand is goed leesbaar en de teksten zijn overal hetzelfde.

## Globale eisen (gelden voor elke taak)
- iOS 26, alleen iPhone, Swift 6 strikte concurrency. Wat alleen iOS 27 heeft achter `if #available(iOS 27.0, *)`.
- Alle teksten in gewoon Nederlands; kopjes als gewone zin. Voorbeeldnamen alleen verzonnen (Jan, Piet, Klaas, Kees, Mark, Bartholomeus).
- Vormgeving zoals `Views/Stijl.swift`: effen kaarten, systeemknoppen. Glas alleen voor wat boven de inhoud zweeft.
  `python3 tools/liquid-glass/check_glass.py apple --target 26.0 --strict` blijft schoon.
- Getallen en datums via `Opmaak` (nl_NL). Houd Swift-uitdrukkingen klein.
- Bestaande accessibility-identifiers blijven bestaan (UI-tests en `scripts/schermen.sh` gebruiken ze). Als een test op
  een tekst zoekt die verandert, pas de test mee aan.
- Toegankelijkheid: elke knop een Nederlandse `accessibilityLabel`, knoppen minstens 44 pt.
- Kern-tests op Linux: `swift test`. De app bouwt alleen bij GitHub.

## Taak A1: spelscherm X01 — minder mistikken, terug binnen duimbereik, tips leesbaar
1. **G1, de OK-toets bij lege invoer.** Zolang er niets is ingetikt, is de OK-toets van het `Cijferblok` neutraal: dezelfde vorm,
   maar de vulling van een gewone cijfertoets (`Color.kaart`), met rand of tekst in `.primary`. De tekst blijft "0 punten",
   want 0 invoeren mag. Zodra er een getal staat, wordt hij groen zoals nu, met "60 punten".
   Daarbij: tikken op OK en op de snelknoppen wordt 0,4 s genegeerd direct nadat de beurt naar een andere speler is gegaan.
   Zo telt een dubbele tik niet als 0 voor de volgende speler. Dat zit in het model (`SpelModel`), met een tijdstip van
   de laatste spelerwissel. In tests staat het uit: een eigenschap `tikRust: Duration`, standaard 0,4 s; tests en `-dartsProef` gebruiken `.zero`.
   Unit-test: binnen de rusttijd wordt `snel`/bevestigen genegeerd, daarna niet.
2. **G2, terug binnen duimbereik.** Is de invoer leeg en kan er iets terug (`kanOngedaan`), dan wordt de ⌫-toets in het
   `Cijferblok` een terug-toets: symbool `arrow.uturn.backward`, `accessibilityLabel` "Laatste beurt terugdraaien",
   en die toets doet hetzelfde als de terug-knop in de werkbalk. Met invoer blijft hij ⌫. De werkbalk-knop blijft ook.
   Bij invoer per pijl (`PijlInvoer`): als daar een wis-toets zit, geldt dezelfde regel.
3. **O1, uitgooi-tips leesbaar op afstand.** Bij de speler die aan de beurt is, worden de tip-chips (T20 T20 D20) groter:
   `.title3`, semibold, ruimere padding. Ze blijven passen bij 2 spelers en bij 3–4 spelers (kleinere kaarten:
   daar één stap kleiner). Bij de andere spelers blijven ze klein en grijs.
4. **Dartbot-regel.** In X01 zegt de statusregel bij een denkende Dartbot nu "Even wachten…". Maak dat "Dartbot gooit…",
   grijs met een klein voortgangsteken, net als in Cricket (`CricketPijlRegel`).
5. **Beurtregel overal hetzelfde.** Eén vorm: "Naam · pijl 2 van 3" (kleine p, met middenpunt), in X01 (`SpelScherm`),
   Cricket (`CricketScherm`), Killer (`KillerScherm`) en Oefenen (`OefenModel`: "Ronde 3 van 7 · pijl 3 van 3" mag blijven).
6. **Wie aan de beurt is: overal ▶.** Gebruik ▶ (`play.fill`, accentkleur, klein) plus de groene rand, in X01, Cricket
   (nu ●) en Killer (nu niets). Gebruik in Cricket dezelfde maat als de bestaande stip, zodat het bord niet verschuift.
7. **F3, de Cricket-beurtregel.** Rechts in de regel staat nu los "15". Toon in plaats daarvan drie vakjes:
   "15 · – · –", met de pijlen van deze beurt en een "–" voor een nog niet gegooide pijl.
   De `botBeurt`-weergave ("Dartbot: T20 · 19 · mis") blijft zoals hij is. Id `cricketPijlen` blijft.
8. **F6, namen in Cricket bij 4 spelers.** Kop van de kolom: `minimumScaleFactor(0.6)` voordat de naam wordt afgekapt,
   en zo nodig twee regels. Controleer `9c-cricket-vier` en `9c3-cricket-vier-xxl`.

Controle: unit-test voor de rusttijd, UI-tests groen, schermafbeeldingen `3-spel-twee`, `3d-spel-vier`, `3f-finish`,
`3p-per-pijl`, `3f2-spel-bot-denkt`, `9-cricket`, `9c-cricket-vier` en `9k-killer` bekijken.

## Taak A2: donkere stand, eindschermen, woorden
1. **F2, contrast in de donkere stand.** Wit op het felle groen haalt in de donkere stand 2,7 : 1. Maak één nieuwe kleur
   `KnopGroen` (asset in `Assets.xcassets`): licht = gelijk aan de huidige accentkleur, donker = een dieper groen met
   minstens 4,5 : 1 contrast met wit (bijvoorbeeld ± #1E8C55; reken het na en zet de verhouding in je verslag).
   Gebruik hem (als `Color.knopGroen` in `Stijl.swift`) voor alle gevulde groene knoppen met witte tekst:
   - de OK-toets van het Cijferblok
   - Revanche, Start, Nog een keer, Verder spelen, Raak
   - de gekozen Enkel/Dubbel/Treble in Cricket
   - de groene knoppen in Oefenen
   Groene tekst en de groene rand van de actieve speler houden de felle accentkleur. Zoek alle plekken met
   `.borderedProminent`, `.tint(.accentColor)` of een groene vulling en neem ze mee.
2. **O2, O3, G7, de eindschermen** (`EindeScherm`, `CricketEindeScherm`, `KillerEindeScherm`):
   - "Deel uitslag" wordt een deel-icoon (`square.and.arrow.up`) rechtsboven op het blad (werkbalk), met
     `accessibilityLabel` "Deel uitslag". Id `deelUitslag` blijft.
   - Daardoor past de link "Laatste beurt terugdraaien" in beeld. Kijk of hij op de iPhone in beeld staat zonder te scrollen.
   - Onder de stand komt de spelvorm in secondary: "301 · eerst tot 1 leg", "501 double-in · eerst tot 3 legs",
     "Cricket · eerst tot 3 legs". Gebruik dezelfde tekst als in de uitslagenlijst; maak er één functie van.
   - Pas `testDeelUitslagOpEindscherm` aan als dat nodig is.
3. **F1 en woorden over legs.** Enkelvoud bij 1: "1 leg", "1 set". De bewoording wordt overal "eerst tot N legs"
   (of "sets"), in de uitslagenlijst, de kaart Vorig potje en het toernooi. Let op: "best of 3 legs" en "3 legs om te winnen"
   betekenen niet hetzelfde; controleer wat het getal echt is en zet het juiste. In het venster Nieuw potje blijft
   "Legs om te winnen" staan; dat is duidelijk.
4. **Terugdraaien heet overal "…terugdraaien".** "Laatste invoer ongedaan maken" in Oefenen wordt "Laatste ronde terugdraaien"
   of "Laatste pijl terugdraaien", wat het werkelijk doet.
5. **"Top" wordt "Hoogste".** Kort label: "Hoogste beurt", "Hoogste uit", of zo nodig korter, maar niet Engels.
6. **O7.** De scheidslijn "door" in de toernooistand wordt "naar de finale" of "naar de halve finale", afhankelijk van `NaPoule`.
7. **O8.** De kaart "Toernooi verder spelen" op het beginscherm krijgt dezelfde groene knop "Verder spelen" als de X01-kaart.
8. **O9.** In `OefenEindeScherm` is "Klaar" wit op bijna wit. Maak hem `.bordered` met de grijze vulling, zoals op het X01-eindscherm.
9. **F8.** In `ToernooiEindeScherm` snijdt de vaste knop "Klaar" de kaart Hoogtepunten hard af. Zet de knop in `safeAreaInset`
   of `safeAreaBar`, zodat de lijst eronder kan scrollen en helemaal te zien is.
10. **O4.** Op de oefenlijst krijgt elk spel één korte zin. De volledige uitleg staat achter een (i)-knop per spel
    (`.popover` of een klein blad), of bovenaan het spel. De beste score springt eruit.
11. **Klein:**
    - de OK-toets van Halve It zegt "0 punten" net als X01
    - `9p`: "Niveau 5 · ±2,1 marks" zonder regelbreuk, en X01 "gem. ±56" in dezelfde schrijfwijze
12. **F4, schermafbeeldingen.** `8h-oefen-einde-record` (licht) wordt gemaakt voordat het eindblad er staat. Laat
    `scripts/schermen.sh` wachten tot het eindblad er is, bijvoorbeeld met een extra wachttijd voor die schermen of
    een andere manier die past bij hoe het script werkt.

Controle: UI-tests groen, glascontrole schoon. Schermafbeeldingen bekijken in licht en donker:
- eindschermen: `4-einde`, `4b`, `9d`, `9m`
- `5b-uitslag-detail`, `1e-start-opnieuw`, `1c-start-toernooi`
- `7b-toernooi`, `7d-toernooi-einde`
- `8-oefenen`, `8i`, `8h-oefen-einde-record`
- `9p-nieuw-cricket-bot`
- alle donkere schermen met groene knoppen

## Niet in deze ronde
- Back-up en export van alle gegevens: komt in een eigen plan.
- Single out, per-leg-detail, eigen snelknoppen, handicap, teams.
- Halve It per pijl.
- Killer-hint en Killer-levens in één kleur.
