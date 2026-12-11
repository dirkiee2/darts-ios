# Darts — ontwerp (iPhone-app)

*11 december 2026 · voor Dirk*

## Waarom
Dirk speelt 501 in legs en sets, soms alleen en soms met z'n tweeën. De telefoon ligt naast het bord. Hij wil een eigen teller die hij via TestFlight installeert, in dezelfde stijl als zijn andere apps (Poule, Skikaart).

## Doelen
- Snel een beurt invoeren: na drie pijlen één totaal intikken op een groot cijferblok.
- Met twee spelers staan beide scores **naast elkaar**, en het is in één blik te zien wie er aan de beurt is.
- Legs en sets bijhouden, met een winnaar aan het eind.
- Een uitgooi-tip bij 170 of minder.
- Een 3-dart-gemiddelde per speler, per potje.
- De laatste beurt ongedaan maken.
- Een potje wordt bewaard. Sluit je de app midden in een potje, dan gaat het daarna gewoon verder.

## Geen doelen (nu niet)
- Per pijl invoeren, cricket, 301 of andere spellen. Het rekenwerk wordt zo opgezet dat 301 later makkelijk toe te voegen is.
- Accounts, iCloud of online spelen.
- Spraak, camera of automatisch herkennen van pijlen.
- iPad, Apple Watch, widgets.

## Wat zou het mislukt maken (ook als het technisch werkt)
- Invoeren kost meer dan een paar tikken, of je moet nauwkeurig mikken op kleine knoppen terwijl je naast het bord staat.
- Je ziet vanaf een afstand niet goed wie er aan de beurt is of hoeveel hij nog over heeft.
- Een tikfout is niet te herstellen.

## Gekozen aanpak
- **Bouwen:** GitHub Actions, net als Poule en Skikaart. `ios.yml` draait bij elke push: Liquid Glass-controle, tests in de simulator en schermafbeeldingen. `naar-testflight.yml` start je met de hand en uploadt naar TestFlight, met dezelfde vier geheimen (`ASC_KEY_ID`, `ASC_ISSUER_ID`, `ASC_KEY_P8`, `APPLE_TEAM_ID`). Xcode Cloud viel af, want daarvoor moet je het eerst koppelen in Xcode op een Mac en de fouten zijn hier niet uit te lezen.
- **Opslag:** alleen op de iPhone (SwiftData). Geen account, geen internet.
- **Invoer:** één totaal per beurt (keuze A van Dirk).

## Hoe het eruitziet
De stijl is die van Poule (`Stijl.swift`): een gegroepeerde systeemachtergrond, effen kaarten met een hoek van 26 en `.continuous`, en systeemknoppen. Glas gebruik ik alleen voor wat boven de inhoud zweeft. Teksten zijn in het Nederlands, kopjes als gewone zin, en de app werkt in licht en donker.

**Schermen**
1. **Start**: de knop "Nieuw potje", een kaart "Verder spelen" als er een potje openstaat, en daaronder de laatste uitslagen.
2. **Nieuw potje** (een venster): 1 of 2 spelers, met namen die de app onthoudt. Daarna het aantal legs per set (first to 1–5), het aantal sets (first to 1–5, waarbij 1 betekent dat er alleen legs worden gespeeld), en wie begint. De beginscore staat vast op 501, met double-out.
3. **Spelen** (schermvullend):
   - Bovenin een kaart per speler (twee naast elkaar): de naam, legs en sets, een grote resterende score, het gemiddelde, de laatste beurt en de uitgooi-tip. De speler die aan de beurt is, krijgt een accentrand en een stipje.
   - Daaronder een invoerregel met het getal dat je intikt, en een groot cijferblok (1–9, ⌫, 0, OK) dat de onderste helft van het scherm vult.
   - Er zijn snelknoppen voor veelgegooide totalen (26, 41, 45, 60, 81, 85, 100, 140, 180).
   - In de bovenbalk (glas) staan Ongedaan maken en het menu (potje stoppen).
   - Ongeldige invoer (meer dan 180, of een onmogelijke score zoals 179) wordt geweigerd met een trilling.
   - Een bust (onder 0, op 1, of op 0 zonder dubbel volgens de tip) telt als 0. Gooi je precies 0, dan vraagt de app "Uitgegooid met hoeveel pijlen?" (1, 2 of 3) voor het gemiddelde. Wat je tikt, telt.
4. **Einde leg/set/potje**: een korte melding wie de leg heeft gewonnen. Aan het eind van het potje volgt een overzicht met de winnaar, de stand in sets en legs, het gemiddelde, het hoogste totaal, het aantal keer 180 en de hoogste uitgooi. Daarna kun je kiezen voor "Revanche" of "Klaar".
5. **Uitslagen**: een lijst met eerdere potjes. Tik je erop, dan zie je hetzelfde overzicht.

Het scherm blijft aan tijdens een potje (`isIdleTimerDisabled`), want de telefoon ligt naast het bord.

## Rekenen (los en getest)
- `Spel` (pure Swift, zonder SwiftUI) houdt de toestand van een potje bij: spelers, beurten, wie er gooit, legs en sets, wie de volgende leg begint (om en om), bust, winst, en ongedaan maken door de laatste beurt weg te halen en alles opnieuw uit te rekenen.
- `Uitgooi` geeft een vaste tabel van 2 tot en met 170 met de gebruikelijke routes. De scores die niet uit te gooien zijn (169, 168, 166, 165, 163, 162, 159) krijgen geen tip.
- Er zijn unit-tests voor alle regels hierboven.

## Opbouw
- Een nieuwe repo `dirkiee2/darts-ios` met dezelfde opbouw als poule-ios: `apple/project.yml` (XcodeGen), `apple/Darts/…`, `apple/DartsTests/…`, `apple/DartsUITests/…`, `tools/liquid-glass/check_glass.py`, `CLAUDE.md` (Nederlands) en `.github/workflows/`.
- iOS 26 minimaal, Swift 6, alleen iPhone. Bundle-ID `nl.dirkdarts.app` *(mijn keuze, moet uniek zijn bij Apple)*.
- Een app-icoon: een eenvoudig dartbord-motief, gegenereerd met een script *(mijn keuze)*.

## Wat Dirk zelf moet doen
1. De repo aanmaken op GitHub (dat kan ik vanaf hier niet).
2. Onder Settings › Secrets van de nieuwe repo dezelfde vier geheimen toevoegen als bij Poule.
3. Op developer.apple.com bij Identifiers de bundle-ID `nl.dirkdarts.app` registreren (App IDs, Explicit).
4. In App Store Connect een nieuwe app aanmaken met die bundle-ID. De naam in de App Store moet uniek zijn en "Darts" is vrijwel zeker bezet, dus kies bijvoorbeeld "Darts Teller Dirk". Onder het icoon op je telefoon staat gewoon "Darts". Daarna kan de eerste upload.

## Aan de bouwer overgelaten
De precieze maten en kleuren binnen de stijl van Poule, hoe de animaties eruitzien, en de opzet van de tests.
