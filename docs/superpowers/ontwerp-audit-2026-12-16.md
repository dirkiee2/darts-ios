# Ontwerp-audit Darts (iPhone) — 84 schermafbeeldingen

Beoordeeld: alle bestanden in `shots/` (licht, donker, grote tekst), plus de bijbehorende views in `apple/Darts/Views/`.
Algemeen oordeel: de app is al heel rustig en strak. Eén vormtaal (effen kaarten, kapselknoppen, glas alleen in de bovenbalk), grote cijfers, en weinig tikken per beurt. De punten hieronder zijn vooral afwerking en een paar echte gebruiksrisico's tijdens een potje.

Legenda: **Impact** hoog/middel/laag · **Moeite** klein/middel/groot. Paden zijn relatief aan `apple/Darts/`.

---

## 1. Fouten

| # | Scherm | Wat | Impact | Moeite | Voorstel |
|---|---|---|---|---|---|
| F1 | `5b-uitslag-detail` | Voetregel zegt **"501 · 1 legs om te winnen"** (taalfout). Bij Cricket is het wel goed opgelost. | middel | klein | `Views/UitslagenScherm.swift:288` (en de sets-regel op 287): enkelvoud bij 1 ("1 leg", "1 set"), net als de Cricket-tak op regel 284. |
| F2 | `3b`, `3e`, `3f3`, `3h2`, `3p-per-pijl-donker`, `4b`, `8f2`, `9b`, `9o2`, `7c`, `8h2` | Donkere stand: witte tekst op het felle groen (`AccentColor` dark = 0.20/0.70/0.43, gemeten #33B36E) heeft maar **2,7 : 1** contrast. Geldt voor "0 punten", "Revanche", "Start", "Raak", "Nog een keer", "Enkel"-keuze. In licht is het 5,0 : 1 (goed). | hoog | klein | Houd het felle groen voor groene *tekst* op zwart, maar gebruik voor gevulde knoppen in donker een donkerder groen (± #1E8C55, ≥ 4,5 : 1 met wit) of zwarte tekst op het felle groen. Eén extra kleur (`Color.knopGroen`) in `Views/Stijl.swift` / asset `KnopGroen.colorset`, en die als `.tint` op de prominente knoppen en de OK-toets van `Cijferblok`. |
| F3 | `9-cricket`, `9f`, `9j`, `9o3` | Rechts in de regel "Jan  Pijl 2 van 3" staat een los getal **"15"** (of "20" bij Dartbot). Dat is de eerste pijl van deze beurt, maar het leest als een score. | middel | klein | `Views/CricketScherm.swift` (`pijlenTekst`): toon drie vakjes zoals bij X01 per pijl (`15 · – · –`) of zet er "Deze beurt:" voor. |
| F4 | `8h-oefen-einde-record` (licht) | De schermafbeelding toont het spel (Ronde 7 van 7) **zonder** het eindblad "Nieuw record!"; de bovenbalk staat ook lager (midden in een animatie). De donkere versie is wel goed. Het artefact klopt dus niet met zijn naam. | laag | klein | In `scripts/schermen.sh` / de UI-test voor deze shot wachten tot het eindblad (bijv. id van "Nog een keer") bestaat vóór de foto. Ook `8d-halveit` (licht) staat een paar punten lager dan de rest: zelfde oorzaak waarschijnlijk. |
| F5 | `9l-killer-nieuw` | Scheidingslijnen zijn korte streepjes alleen onder de D-knoppen (lijn begint bij het laatste element in de rij); rijen zijn erg hoog; "Wie begint" heeft geen kopje en een grotere tussenruimte dan de rest. | laag | klein | `Views/NieuwKillerScherm.swift`: `.alignmentGuide(.listRowSeparatorLeading) { _ in 0 }` op de rij, D-knop als compacte `Menu` met normale rijhoogte, "Wie begint" onder het kopje Levens of een eigen kopje "Begin". |
| F6 | `9c-cricket-vier`, `9c2`, `9c3-cricket-vier-xxl` | Namen afgekapt: "Bart…", "Bar…", "Kla…". Juist bij vier spelers wil je zien wie waar staat. | middel | klein | `Views/CricketBord.swift`: naam in twee regels toestaan of `minimumScaleFactor(0.6)` vóór afkappen; actieve speler mag de volle naam onder het bord tonen (staat er al: "Bartholomeus Pijl 2 van 3"). |
| F7 | `4d-einde-vier-groot`, `7e-toernooi-groot`, `7f-toernooi-ax` | Grote tekst: "Gemidd…", "Top uitg…", "Bartholo…", "Bartholome…" afgekapt terwijl er ruimte over is in de naamkolom. | laag | middel | `Views/Stijl.swift` (`CijferKaart`): bij grote tekst de tabel kantelen (per speler een blok) of labels twee regels laten nemen. `ToernooiScherm`: naamkolom flexibel maken, cijferkolommen `fixedSize`. |
| F8 | `7d-toernooi-einde` | De kaart "Hoogtepunten" wordt hard afgesneden door de vaste knop "Klaar" ("Meeste 180's" half zichtbaar). | laag | klein | `Views/ToernooiEindeScherm.swift`: `safeAreaInset` met achtergrond/`scrollEdgeEffect` (iOS 26 systeem-randvervaging) zodat de inhoud zacht onder de knop verdwijnt. |
| F9 | `3s-spel-spraak` | In de proefmodus is bovenin het Dynamic Island zichtbaar (op geen enkel ander scherm). Kan wijzen op een actieve audiosessie/microfoon-indicator terwijl de proefmodus "nooit microfoon" belooft. | laag | klein | Controleren in `State/Spraak.swift` / `Stem.swift` of in proefmodus geen `AVAudioSession` geactiveerd wordt. Mogelijk alleen een simulator-artefact. |

### Ongelijke woorden en tekens (klein, maar zichtbaar)
| Scherm(en) | Wat | Voorstel |
|---|---|---|
| `4-einde` / `9d` / `9m` / `8h2`, `8i` | Terug-knop heet "Laatste beurt terugdraaien", "Laatste pijl terugdraaien" én "Laatste invoer ongedaan maken" (`OefenEindeScherm.swift:36`). | Overal "…terugdraaien" (of overal "ongedaan maken"). |
| `3f-finish`, `9-cricket`, `9k-killer`, `8c-shanghai` | "Piet · Pijl 2 van 3", "Jan  Pijl 2 van 3" (zonder punt), "Mark · pijl 2 van 3" (kleine p), "Ronde 3 van 7 · pijl 3 van 3". | Eén vorm: "Naam · pijl 2 van 3" (`SpelScherm.swift:266`, `CricketScherm.swift:213`, `KillerScherm.swift:158`, `OefenModel.swift:112`). |
| `3-spel-twee`, `9-cricket`, `9k-killer` | Wie aan de beurt is: ▶ bij X01, ● bij Cricket, niets bij Killer. | Eén teken (▶) overal, plus de groene rand. |
| `2-nieuw`, `1e-start-opnieuw`, `7-toernooi-nieuw`, `7b` | "Legs om te winnen 3" in Nieuw potje, maar "best of 3 legs" op de kaart Vorig potje en "Best of 3" in het toernooi. | Kies één taal: "Eerst tot 3 legs" of "Best of 5"; liefst beide in de uitlegregel. |
| `4-einde` vs `4c-einde-vier` | "Hoogste beurt/uitgooi" en "1 van 1 (100%)" bij 2 spelers; "Top beurt/uitgooi" en "100%" bij 4. | Bewust ingekort (`kortLabel`, `Stijl.swift:188`), maar "Top" is Engels. Kort tot "Hoogste" / "Hoogste uit" of "Max. beurt". |
| `3f2-spel-bot-denkt` vs `9o3` | X01: statusregel "Even wachten…" (groen) terwijl de kaart "Dartbot gooit…" zegt. Cricket zegt in de regel "Dartbot gooit…". | `SpelScherm.swift:334`: ook "Dartbot gooit…", grijs met voortgangsteken, zoals Cricket. |
| `2-nieuw-bot` vs `9p-nieuw-cricket-bot` | "gem. ±56" (zonder spatie) tegenover "± 2,1 marks per ronde" (met spatie, breekt over twee regels). | Zelfde schrijfwijze; Cricket korter: "Niveau 5 · ±2,1 marks". |
| `8d-halveit` | OK-toets zegt alleen "0" (klein), X01 zegt "0 punten". | `OefenSpelScherm.swift:170`: "0 punten". |
| `9c4-cricket-drie` | Titel "Cricket" zonder leg, X01 met 1 leg toont wél "Leg 1" (`3c`). | Gelijk trekken (bij 1 leg geen legnummer, ook bij X01). |

---

## 2. Ontwerp

| # | Scherm | Wat | Impact | Moeite | Voorstel |
|---|---|---|---|---|---|
| O1 | `3-spel-twee`, `3d-spel-vier`, `3f-spel-bot` | Uitgooi-tip-chips (T20 T20 D20) zijn klein (± 17 pt) en op 2–3 m nauwelijks leesbaar; dit is juist wat je vanaf de oche wilt zien. | middel | klein | Bij de speler aan de beurt de chips groter (title3, semibold); bij de anderen mogen ze klein en grijs blijven (zoals nu). `SpelerKaart` in `SpelScherm.swift`. |
| O2 | `4-einde`, `4b`, `9d`, `9m` | Drie volle-breedte knoppen onder elkaar (Revanche, Klaar, Deel uitslag) + terug-link buiten beeld. "Deel uitslag" weegt even zwaar als "Klaar". | middel | klein | "Deel uitslag" als deel-icoon rechtsboven op het blad (of als kleine link naast de terug-link). Dan past de terug-link wél in beeld. `EindeScherm.swift`, `CricketEindeScherm.swift`, `KillerEindeScherm.swift`. |
| O3 | `4-einde`, `4c` | Eindscherm noemt de spelvorm niet (301/501, double-in, legs). `4c` (301 in 9 pijlen met gem. 100,3) lijkt daardoor op een rekenfout. | laag | klein | Onder "1 – 0 in legs": "301 · eerst tot 1 leg" (dezelfde tekst als `spelvorm` in `UitslagenScherm`). |
| O4 | `8-oefenen`, `8e-oefenen-groot` | Elke oefenkaart toont de volledige spelregels; de lijst wordt lang (Halve It valt buiten beeld) en de "beste"-score verdrinkt. | middel | klein | Eén korte zin per spel (bijv. "Dubbel 1 t/m 20 en bull, start op 27") en de volledige uitleg achter een (i)-knop of bovenaan het spelscherm bij ronde 1. `OefenenScherm.swift`. |
| O5 | `9k-killer`, `9k2`, `9n` | Onder de knop "Mis" (± 70 pt) staat ± 20 % van het scherm leeg; de kaarten-als-knop hebben geen aanwijzing. | middel | klein | "Mis" naar de onderkant en hoger maken (≥ 90 pt); korte hint boven de kaarten bij de eerste pijl: "Tik op de kaart van wiens dubbel je raakt". `KillerScherm.swift`. |
| O6 | `9k-killer` | Levens van killers zijn rood, van niet-killers groen. Rood leest als "gevaar/bijna dood". | laag | klein | Levens altijd in één kleur (groen = vol, leeg rondje = kwijt); de killer-status staat al als label met vizier. |
| O7 | `7b-toernooi`, `7c` | Scheidslijn in de stand met alleen het woord "door" (`ToernooiScherm.swift:352`) is onduidelijk. | laag | klein | "naar de halve finale" / "naar de finale" (afhankelijk van `NaPoule`). |
| O8 | `1c-start-toernooi` | Kaart "Toernooi verder spelen" heeft geen groene knop, de X01-/Cricket-kaart wel ("Verder spelen"). | laag | klein | Zelfde opbouw: kop + volgende wedstrijd + groene knop "Verder spelen". `StartScherm.swift`. |
| O9 | `8i-oefen-einde-eerste` | "Klaar" is wit op een bijna wit blad: de knop is nauwelijks te zien. | laag | klein | `.bordered` met systeemgrijze vulling (zoals op `4-einde`) in plaats van wit. `OefenEindeScherm.swift`. |
| O10 | `5b-uitslag-detail`, `9g-uitslag-cricket` | Detail is kaal: titel alleen datum (geen tijd), geen spelvorm bovenin, onderaan veel leegte. | laag | middel | Tijd in de titel; zie ook "Ontbrekend" N2 (per-leg overzicht). |

---

## 3. Gebruik (tijdens een echt potje)

| # | Scherm | Wat | Impact | Moeite | Voorstel |
|---|---|---|---|---|---|
| G1 | `3-spel-twee`, `3c`, `3d`, `3h` | De grote groene knop zegt **"0 punten"** zolang er niets is ingetikt. Wie na "60 → OK" per ongeluk nog eens tikt (of dubbel tikt), boekt meteen 0 voor de volgende speler. Grote, felle knop = grote kans op mistikken. | hoog | klein | Lege invoer: knop neutraal (grijs) met "Geen score"; pas groen zodra er een getal staat. Plus: tikken op OK/snelknoppen ± 0,4 s negeren direct na een spelerwissel. `SpelScherm.swift:245` + `SpelModel.bevestig/snel`. |
| G2 | alle spelschermen | Terugdraaien zit alleen rechtsboven in de glazen balk: ver van de duim en klein (± 44 pt). Juist na een mistik wil je snel terug. | hoog | klein | Bij lege invoer wordt de ⌫-toets "Terug" (pijl-icoon) en draait de laatste beurt terug. Bij per-pijl/Cricket/Killer: lang drukken op "Mis" of een kleine terug-knop links naast "Mis". Toolbar-knop blijft. |
| G3 | `3-spel-twee` (snelknoppen) | Snelknoppen boeken direct (1 tik) maar zijn 44 pt hoog en strak tegen elkaar en tegen de 1-2-3-rij. Vaste lijst (26, 41, 45, 60, 81, 85, 100, 140, 180). | middel | klein | Iets meer ruimte tussen snelknoppen en cijferblok (12 pt), en korte bevestiging (legmelding "Piet · 60 punten" staat er al — zorg dat die altijd verschijnt). Zie N4 voor eigen snelknoppen. |
| G4 | `3f-finish`, `3p-per-pijl` | Per pijl: na de eerste pijl staat de tip op de kaart al goed (100 → T20 D20), maar de vakjes T20/–/– en de tip lijken niet op elkaar. | laag | klein | Volgende aangeraden pijl in het lege vakje tonen als grijze voorinvulling ("D20"); één tik bevestigt. |
| G5 | `8d-halveit` | Halve It vraagt "Punten op dit doel": je moet zelf 17 × 3 + 17 uitrekenen terwijl je aan het gooien bent. | middel | middel | Zelfde invoer als Shanghai: per pijl Mis/Enkel/Dubbel/Treble (bij Dubbel/Treble/Bull-rondes alleen Mis/Raak); de app rekent. `OefenSpelScherm.swift`. |
| G6 | `8b-bobs27` | Bob's 27 toont alleen de score; niet wat je kunt winnen/verliezen. | laag | klein | Onder "D6": "+12 per raak · −12 bij 0×". |
| G7 | `4-einde` | "Laatste beurt terugdraaien" staat onder de vouw (onder Deel uitslag). Wie de uitgooi verkeerd invoerde, vindt hem niet. | middel | klein | Opgelost door O2, of de link boven de knoppen zetten. |
| G8 | `9-cricket`, `9c-cricket-vier` | Elke dubbel/treble = 2 tikken, en de keuze springt terug naar Enkel (goed). Geen extra punt, wel: de cijferknoppen zijn bij Cricket groot (≥ 64 pt), dat is prima. | — | — | Geen actie; ter info: Cricket-invoer is goed. |

---

## 4. Ontbrekend (kort, op volgorde)

| # | Wat | Waarom | Impact | Moeite |
|---|---|---|---|---|
| N1 | **Back-up/export** van uitslagen, oefenscores en toernooien (één bestand via het deelblad, en terugzetten met "Openen met Darts"). | Geen account, geen cloud: wie een nieuwe telefoon koopt, verliest alles. DartCounter-gebruikers verwachten hun geschiedenis te houden. | hoog | middel |
| N2 | **Uitslag per leg** in het detail: per leg pijlen, gemiddelde, uitgooi, wie begon (en een klein scoreverloop). | DartCounter's "match details" is een van de meest gebruikte schermen. De gegevens (`beurten`) zijn er al. | middel | middel |
| N3 | **Uitgooien zonder dubbel** (enkel uit) als instelling naast double-in. | Veel thuisspelers/kinderen spelen "single out"; DartCounter heeft Single/Double/Master out. | middel | middel |
| N4 | **Eigen snelknoppen** (lang drukken op een snelknop om hem te wijzigen). | Elke speler heeft zijn eigen vaste scores (bijv. 57, 95). | laag | klein |
| N5 | **Handicap per speler** (andere startscore, bijv. 301 tegen 501). | Voor ongelijke tegenstanders thuis; past bij "licht en gezellig". | laag | middel |
| N6 | **Teams (2 tegen 2)** bij X01. | Veel gevraagd in cafés/thuis, maar raakt de rekenkern flink. | laag | groot |

---

## Top 8 (beste waarde voor de moeite)

1. Donkere stand: groene knoppen met wit erop naar ≥ 4,5 : 1 contrast (aparte vul-kleur) — F2, `Stijl.swift` + asset.
2. "0 punten"-mistik voorkomen: grijze "Geen score"-knop bij lege invoer + tikken kort negeren na spelerwissel — G1, `SpelScherm.swift:245`, `SpelModel`.
3. Terugdraaien binnen duimbereik: ⌫ wordt "Terug" bij lege invoer (en vergelijkbaar bij per pijl/Cricket/Killer) — G2.
4. Taalfout "1 legs om te winnen" herstellen — F1, `UitslagenScherm.swift:288`.
5. Cricket: los getal "15" vervangen door drie pijlvakjes zoals X01 — F3, `CricketScherm.swift`.
6. Woorden en tekens gelijktrekken (terugdraaien, "· pijl 2 van 3", ▶, "Dartbot gooit…", best of/legs om te winnen, "Top") — lijst onder Fouten.
7. Eindscherm opschonen: "Deel uitslag" als icoon, terug-link in beeld, spelvorm onder de stand — O2, O3, G7.
8. Back-up/export van alle gegevens via het deelblad — N1.
