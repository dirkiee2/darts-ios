# Darts — uitbreidingen (ontwerp)

*11 december 2026 · voor Dirk · bouwt voort op `2026-12-11-darts-design.md`*

## Waarom
De eerste versie (501, 1 of 2 spelers, legs en sets) werkt en staat op TestFlight. Dirk wil de app op het niveau
brengen van de bekende darts-apps (DartCounter, Russ Bray, Dartist, The Game Of Darts), en er één ding aan toevoegen
dat die apps niet goed doen: **een toernooiavond met vrienden** die de app helemaal regelt.

Dirk vindt **vormgeving en gebruiksgemak het belangrijkst**. Alles wat hieronder staat, moet even rustig en
duidelijk aanvoelen als de eerste versie: grote knoppen, in één blik zien wie er gooit, weinig tikken.

## Wat er komt (in deze volgorde gebouwd)
1. **301, 501 of 701, double-in, en 1 tot 4 spelers**
2. **Meer cijfers per potje:** gemiddelde van de eerste 9 pijlen, 100+ en 140+, beste leg, benutte uitgooikansen
3. **Statistieken over langere tijd:** per speler, met een grafiek
4. **Een stem die de score omroept**
5. **Toernooi:** poule, daarna finale of halve finales
6. **Oefenspellen:** Bob's 27, Rond de klok, Uitgooi-training, Shanghai, Halve It
7. **Cricket**
8. **Dartbot:** tegen de computer spelen

Elk onderdeel is een eigen stap met tests en schermafbeeldingen. Na elke stap moet de app werken.

## Geen doelen (nu niet)
- Automatisch tellen met de camera, online spelen, iCloud, accounts.
- iPad, Apple Watch, widgets.
- Per pijl invoeren bij 301/501/701. Daar blijft het één totaal per beurt.
- Cut-throat Cricket, Cricket tegen de dartbot, oefenspellen met meer spelers, een toernooi met Cricket.
- Een wedstrijd om de derde plaats in het toernooi.

## Wat zou het mislukt maken (ook als het technisch werkt)
- Bij 3 of 4 spelers kun je niet meer vanaf het bord zien wie er gooit en hoeveel hij over heeft.
- Er komen extra vragen of tikken bij een gewone beurt. Een beurt invoeren moet net zo snel blijven als nu.
- Het beginscherm wordt een rommelige verzameling knoppen.
- Het toernooischema klopt niet (iemand speelt twee keer tegen dezelfde, de stand rekent verkeerd, de verkeerde gaat door).
- Een tikfout in een toernooipotje is niet meer te herstellen.
- Bestaande uitslagen op Dirks telefoon gaan verloren na een update.

## Aanpak
Twee manieren overwogen:
- **A. Eén spel dat alles kan.** `Spel` uitbreiden tot het ook Cricket en de oefenspellen kent. Minder code, maar
  één groot kluwen: een fout bij Cricket kan 501 breken.
- **B. Losse spellen met een gedeelde basis (gekozen).** `Spel` (X01) blijft wat het is en krijgt alleen opties
  (startscore, double-in, meer spelers). Cricket en de oefenspellen worden losse rekenkernen in `Kern/`, ieder
  met eigen tests. Het toernooi is een laag bovenop gewone X01-potjes van twee spelers. De dartbot is een speler die
  zelf een beurt bedenkt en die via dezelfde `gooi` invoert.

B is gekozen (Claude, Dirk liet het "hoe" aan Claude) omdat het werkende potje dan veilig blijft en elk onderdeel los
te testen is.

**Bouwen:** Sonnet-agents bouwen per stap, een Opus-agent controleert elke stap, Claude doet de laatste controle,
ook van de schermafbeeldingen (keuze van Dirk). Werk gebeurt op de branch `claude/dreamy-brown-k8ulgg`. `ios.yml`
draait alleen vanzelf op `main` en bij pull requests, dus op de branch wordt hij met de hand gestart
(`workflow_dispatch`). Samenvoegen naar `main` en naar TestFlight alleen als Dirk erom vraagt.

## Algemene regels voor alle schermen
- Stijl zoals nu (`Views/Stijl.swift`): gegroepeerde achtergrond, effen kaarten (`Color.kaart`, hoek 26,
  `.continuous`), systeemknoppen, glas alleen voor wat boven de inhoud zweeft. `check_glass.py --strict` blijft schoon.
- Teksten in gewoon Nederlands, kopjes als gewone zin. Licht en donker. Dynamic Type mag niet breken
  (lange namen worden afgekapt, niet over elkaar heen).
- Alles moet passen op een iPhone 17 (kleinste gangbare scherm voor iOS 26) zonder scrollen tijdens het spelen.
- Ieder nieuw scherm krijgt een proefstand (`-dartsProef …`, `-dartsScherm …`) en schermafbeeldingen in
  `scripts/schermen.sh`, licht en donker voor de speelschermen.
- Elke invoer is ongedaan te maken (per beurt bij X01, per pijl bij Cricket en de oefenspellen).
- Het scherm blijft aan tijdens elk spel.

## 1. Startscore, double-in en 1 tot 4 spelers
**Nieuw potje** (venster) wordt:

```
Nieuw potje                         Annuleer   Start
Spel        [ 301 | 501 | 701 | Cricket ]
Spelers     [ 1 | 2 | 3 | 4 ]
  Jan                               (o)
  Piet                              (o)
Tegenstander  (alleen bij 1 speler)  Niemand / Dartbot ›   ← stap 8
Potje       Legs om te winnen   – 3 +
            Sets om te winnen   – geen +
Double-in   [schakelaar]                                  ← alleen bij X01
Wie begint  [ Jan | Piet | … ]
```

- Startscore 301, 501 of 701 (`Instellingen.startScore` bestaat al). Onthouden in `Voorkeuren`.
- **Double-in** (standaard uit): zolang een speler nog niet "in" is, tikt hij alleen de punten in die tellen
  (dus vanaf de dubbel; mis = 0). De eerste beurt met meer dan 0 punten zet hem "in". Op zijn kaart staat
  "Nog niet in" in plaats van de uitgooi-tip. *(Keuze Claude: zo komt er geen extra vraag bij.)*
- **1 tot 4 spelers.** Wie begint gaat om en om door de spelers, zoals nu bij 2.
- **Spelscherm met 3 of 4 spelers:** kaarten in een raster van 2 × 2 (bij 3: twee boven, één onder). Elke kaart
  toont naam, legs (en sets), de rest groot (minstens zo groot dat het vanaf een paar meter leesbaar is) en het
  gemiddelde. De uitgooi-tip staat alleen op de kaart van wie er gooit. De speler die gooit heeft de accentrand
  en het stipje, zoals nu. Snelknoppen en cijferblok blijven even groot als nu; de kaarten worden kleiner, niet
  de knoppen.
- Het bestaande scherm voor 1 en 2 spelers blijft hetzelfde.
- `Uitslag`, `EindeScherm` en de uitslagenlijst kunnen met 3–4 namen overweg (de cijferkaart krijgt 3–4 kolommen;
  de stand in de lijst wordt bijvoorbeeld "Jan wint · 3–1–0–2").

## 2. Meer cijfers per potje
Op het eindscherm en in de details van een uitslag komen er rijen bij:

| Rij | Betekenis |
|---|---|
| Gemiddelde | zoals nu (3-dart) |
| Eerste 9 | gemiddelde van de eerste drie beurten van elke leg |
| 100+ | beurten van 100 t/m 139 |
| 140+ | beurten van 140 t/m 179 |
| 180's | zoals nu |
| Hoogste beurt, hoogste uitgooi | zoals nu |
| Beste leg | minste pijlen waarmee de speler een leg won ("15 pijlen"), anders "–" |
| Uitgooi | benutte kansen, "3 van 8 (38%)" |

- **Uitgooikans** *(keuze Claude)*: een beurt telt als kans als de speler die begon op een rest die in één beurt
  uit te gooien is (`Uitgooi.kanUitgooien` en ≤ 170, en bij double-in alleen als hij al "in" is). Benut = de leg
  uitgegooid. Andere apps vragen na zo'n beurt "hoeveel pijlen op de dubbel?". Dat is preciezer maar kost bij elke
  kans een extra tik, en Dirk wil een snelle invoer. Dit cijfer komt er zonder één extra tik.
- Alles rekent `Spel` uit de beurten (geen nieuwe invoer). `Uitslag` bewaart de nieuwe cijfers.
- **SwiftData:** de nieuwe velden van `Uitslag` krijgen een standaardwaarde, zodat bestaande uitslagen op Dirks
  telefoon blijven werken (lichte migratie). Oude uitslagen tonen "–" waar een cijfer ontbreekt.

## 3. Statistieken over langere tijd
Nieuw scherm **Statistieken**, te openen vanaf het beginscherm.

```
Statistieken
[ Jan  ▾ ]                          (kies een speler)
┌ Gemiddelde ───────────────────────┐
│  lijngrafiek per potje, laatste   │
│  30 potjes, met lijn voor het     │
│  totaalgemiddelde                 │
└───────────────────────────────────┘
┌ Overzicht ────────────────────────┐
│ Potjes            24   gewonnen 15│
│ Gemiddelde        52,3            │
│ Beste gemiddelde  71,8            │
│ Eerste 9          58,0            │
│ Uitgooi           31%             │
│ 180's             6               │
│ Hoogste uitgooi   121             │
│ Beste leg         15 pijlen       │
└───────────────────────────────────┘
┌ Oefenen ──────────────────────────┐
│ Bob's 27        beste 412  (3×)   │
│ Rond de klok    beste 34 pijlen   │
│ ...                               │
└───────────────────────────────────┘
```

- Een speler is een naam (hoofdletters en spaties aan het eind tellen niet). De dartbot telt niet mee en staat niet
  in de lijst.
- Alleen X01-potjes tellen voor gemiddelde, eerste 9 enzovoort. Cricket krijgt een eigen regel (aantal potjes,
  gewonnen, beste marks per ronde).
- Grafiek met Swift Charts, in de accentkleur, rustig (geen rasterlijnen-overdaad). Met weinig gegevens
  (minder dan 2 potjes) een vriendelijke tekst in plaats van een lege grafiek.
- Toernooipotjes tellen gewoon mee.

## 4. Stem die de score omroept
- Met de ingebouwde iPhone-stem (`AVSpeechSynthesizer`), Nederlandse stem (`nl-NL`).
- Wat er gezegd wordt (X01): de score van de beurt ("Honderdtachtig!", "Zestig"), "Bust", en als de volgende speler
  op een uitgooibare rest staat: "Jan, je staat op tweeëndertig". Bij winst: "Jan wint de leg" / "de set" / "het
  potje". Bij Cricket en de oefenspellen alleen de belangrijke momenten (leg gewonnen, nieuw record).
- Aan/uit via een knop in de bovenbalk van het spelscherm (luidspreker-icoon), onthouden. Standaard aan.
- Praat ook als de stille modus aan staat, want er is een eigen aan/uit-knop. Muziek op de achtergrond gaat zachter
  tijdens het praten in plaats van te stoppen. *(Keuze Claude.)*
- Een nieuwe beurt onderbreekt een zin die nog loopt, zodat de stem nooit achterloopt.

## 5. Toernooi
**Waarvoor:** een avond met vrienden (meestal 4 tot 6), één telefoon op tafel. De app regelt wie tegen wie speelt,
houdt de stand bij en zegt wie er doorgaat.

**Opzetten** (venster "Nieuw toernooi"):
- Namen van 3 tot 8 spelers (zelfde namenkiezer als bij Nieuw potje).
- Spel: 301, 501 of 701.
- **Poulepotjes:** best of 1, 3, 5 of 7 legs (first to 1, 2, 3, 4). Standaard best of 3.
- **Na de poule:** "Alleen de poule", "Finale (top 2)" of "Halve finales (top 4)". Standaard: finale bij 3 of 4
  spelers, halve finales bij 5 of meer. Halve finales kan pas vanaf 5 spelers *(keuze Claude: met 4 spelers is
  een halve finale een herhaling van de poule)*.
- **Finale en halve finales:** best of 3, 5, 7, 9 of 11. Standaard twee langer dan de poule (best of 5 bij een
  poule van best of 3).

**Het toernooischerm:**

```
Toernooi                                   [⋯]
┌ Stand ───────────────────────────────────────┐
│    Speler   Gesp.  Gew.  Legs                │
│ 1  Jan        3     3    +5                  │
│ 2  Piet       3     2    +2                  │
│ 3  Klaas      3     1    −1     ─── door ─── │  (streep onder de laatste die doorgaat)
│ 4  Mark       3     0    −6                  │
└──────────────────────────────────────────────┘
┌ Volgende potje ──────────────────────────────┐
│ Klaas – Mark                     [ Start ]   │
└──────────────────────────────────────────────┘
Programma
  ✓ Jan – Piet        2–1
  ✓ Klaas – Mark      0–2
    Jan – Klaas
    ...
Finale
  1e poule – 2e poule   (namen zodra de poule klaar is)
```

- **Poule:** iedereen speelt één keer tegen iedereen. De volgorde wordt vooraf bepaald zo dat niemand twee potjes
  direct achter elkaar speelt als dat kan, en iedereen ongeveer even vaak aan de beurt is. Bij een oneven aantal zit
  er per ronde iemand over; dat is prima.
- **Volgende potje** staat altijd bovenaan met één grote Start-knop. Je mag ook een ander potje uit het programma
  kiezen (tikken).
- **Wie begint:** bij Start vraagt een klein venster "Wie begint?" met de twee namen. *(Keuze Claude: ze bepalen
  dat aan het bord, bijvoorbeeld door op de roos te gooien.)*
- Het potje speelt in het gewone spelscherm met 2 spelers (stem, ongedaan maken, alles werkt). Op het eindscherm
  staat in plaats van "Revanche" en "Klaar" één knop **"Terug naar het toernooi"**, plus "Laatste beurt
  terugdraaien" zoals nu.
- Stoppen met "Later verder" kan altijd. Het toernooi blijft bewaard (net als een lopend potje) en komt terug op het
  beginscherm als kaart "Toernooi verder spelen".
- **Stand:** gesorteerd op gewonnen potjes. Bij gelijk aantal (keuze van Dirk: het onderlinge resultaat gaat voor):
  1. de potjes tussen de spelers die gelijk staan (bij twee spelers: wie het onderlinge potje won; bij drie of meer:
     gewonnen potjes alleen tegen elkaar),
  2. dan het verschil in legs (alle poulepotjes),
  3. dan meer legs gewonnen,
  4. dan het hoogste gemiddelde in de poule. *(2–4: keuze Claude.)*
- **Knock-out:** zodra alle poulepotjes gespeeld zijn, verschijnen de namen. Halve finales: 1 tegen 4 en 2 tegen 3,
  daarna de finale. Finale (top 2): 1 tegen 2.
- **Een uitslag herstellen:** in het programma kun je een gespeeld potje vasthouden → "Uitslag aanpassen". Het
  potje gaat dan weer open op het moment waarop het eindigde, zodat je met "Ongedaan maken" terug kunt naar de
  tikfout en vanaf daar verder speelt. Het toernooi bewaart daarom alle beurten van elk potje. De oude `Uitslag`
  wordt vervangen door de nieuwe (nooit dubbel in de statistieken). Dat kan alleen zolang de volgende ronde nog niet
  begonnen is (een poulepotje dus alleen zolang er nog geen knock-outpotje gespeeld is). Vraagt eerst om
  bevestiging. *(Keuze Claude: een tikfout mag nooit een heel potje opnieuw kosten.)*
- **Einde:** na de finale een feestelijk eindscherm met de winnaar, de eindstand en een paar cijfers (hoogste
  gemiddelde, meeste 180's, hoogste uitgooi van het toernooi). Het toernooi komt bij de uitslagen (eigen regel met
  een bekertje), en elk potje telt mee in de statistieken.
- Het menu (⋯) bevat "Toernooi stoppen" (met bevestiging).
- Er is maar één toernooi tegelijk, en maar één lopend potje tegelijk (gewoon of uit het toernooi). Start je een
  potje terwijl er al een openstaat, dan vraagt de app eerst: "Er staat nog een potje open (Jan – Piet). Dat potje
  stoppen?" met "Stoppen en beginnen" en "Annuleer". Een toernooipotje dat zo gestopt wordt, gaat terug naar
  "nog te spelen". Dit geldt ook voor Nieuw potje (nu overschrijft dat stilletjes een open potje). *(Keuze Claude.)*
- **Bij de uitslagen** staat een toernooi als één regel met een bekertje ("Toernooi · Jan wint · 6 spelers"). Tik
  erop voor de eindstand en alle potjes. De losse toernooipotjes staan niet apart in de lijst, maar tellen wel mee
  in de statistieken (elke `Uitslag` weet bij welk toernooi hij hoort). *(Keuze Claude: anders verdrinkt de lijst
  na één avond in 15 regels.)*

## 6. Oefenspellen (alleen, 1 speler)
Nieuw scherm **Oefenen** met een lijst van de vijf spellen. Per spel: een uitleg in twee zinnen en je beste score.
Invoer is per pijl of per ronde met grote knoppen; de bovenkant toont het doel groot ("D16"), de score en de ronde.

| Spel | Regels | Invoer |
|---|---|---|
| **Bob's 27** | Start met 27. Ronde 1 t/m 20 op D1–D20, ronde 21 op de bull (dubbel = 50). Per raak + 2×n (bull: +50); drie keer mis − 2×n (bull: −50). Kom je op 0 of lager, dan is het afgelopen. | Per ronde: vier grote knoppen 0, 1, 2, 3 keer raak |
| **Rond de klok** | 1 t/m 20, daarna de bull. Een raak gaat naar het volgende getal. Score = aantal pijlen. | Per pijl: Raak / Mis |
| **Uitgooi-training** | Kies een bereik (2–40, 41–100, 101–170). 10 opgaven, telkens een willekeurige rest die uit te gooien is, met de tip erbij. Je hebt één beurt van 3 pijlen. Score = aantal gelukt van 10. | Per opgave: Uitgegooid / Niet uit |
| **Shanghai** | Ronde 1 t/m 7, elke ronde op dat getal. Enkel ×1, dubbel ×2, treble ×3. Enkel + dubbel + treble in één ronde = Shanghai: 100 punten bonus en een feestje, het spel gaat door. Score = totaal. *(Bonus: keuze Claude, alleen spelen kent geen "meteen winnen".)* | Per pijl: Mis / Enkel / Dubbel / Treble |
| **Halve It** | Doelen: 20, 16, een dubbel, 17, een treble, 18, bull. Je begint met 40. Raak je een doel in een ronde niet, dan halveert je score (naar beneden afgerond). Score = eindtotaal. *(Start 40: keuze Claude, zoals gebruikelijk.)* | Per ronde: de punten op dat doel intikken op het cijferblok (0 = gehalveerd) |

- Na afloop: score, je beste score, en "Nieuw record!" als het zo is (met de stem en een tikje van de telefoon).
- Elke afgemaakte oefening wordt bewaard (SwiftData, nieuw model) met naam, spel, datum en score. Je kiest de naam
  bij het starten (standaard de laatst gebruikte).
- Stoppen halverwege: niet bewaard. *(Keuze Claude: een oefening duurt een paar minuten.)*

## 7. Cricket
- 2 tot 4 spelers, kiezen in Nieuw potje ("Cricket"). Legs om te winnen 1–5 (geen sets).
- Getallen 15 t/m 20 en de bull. Drie keer raken (enkel = 1, dubbel = 2, treble = 3; bull: enkel 1, dubbel 2) sluit
  een getal. Raak je een getal dat jij hebt gesloten en een ander nog niet, dan krijg je de punten. Wie alles
  gesloten heeft en evenveel of meer punten heeft dan iedereen, wint de leg.
- **Spelscherm:** een bord met per getal een rij en per speler een kolom met streepjes (/, X, ⊗ zoals op een
  krijtbord) en bovenaan de punten. Wie gooit is gemarkeerd. Daaronder de invoer: een rij Enkel / Dubbel / Treble
  (één keuze, springt na elke pijl terug naar Enkel) en grote knoppen 20, 19, 18, 17, 16, 15, Bull, Mis. Na drie
  pijlen is automatisch de volgende aan de beurt. Ongedaan maken per pijl.
- Eindscherm met de winnaar en marks per ronde per speler. Bewaard bij de uitslagen.

## 8. Dartbot
- In Nieuw potje bij 1 speler en X01: "Tegenstander: Niemand / Dartbot". Bij Dartbot kies je een niveau van 1 tot 10
  met het verwachte gemiddelde erbij ("Niveau 5 · gem. ±56"). Niveau 1 gooit gemiddeld ongeveer 20, niveau 10 ongeveer 100, en ertussen
  gelijkmatig (ongeveer 20 + 8,9 per niveau erbij).
- De bot gooit per pijl (doel kiezen, dan raken of ernaast volgens zijn niveau), richt op T20 om te scoren en volgt
  de uitgooi-route als hij kan uitgooien. Hij mist dubbels vaker naarmate het niveau lager is, zodat zijn uitgooien
  er echt uitzien.
- Zijn beurt verschijnt na ongeveer 1,5 seconde vanzelf, met zijn drie pijlen kort in beeld ("T20 · 20 · 5 = 85").
  Ongedaan maken haalt jouw laatste beurt én de beurt van de bot weg.
- De bot heet "Dartbot" op het scherm en telt niet mee in de statistieken; jouw cijfers in die potjes wel.
- Unit-test: over vele gesimuleerde legs ligt het gemiddelde per niveau binnen ±5 van wat het venster belooft.

## Beginscherm
Met zoveel nieuws moet het beginscherm rustig blijven:

```
Darts
┌ Verder spelen ─────────────── ›┐   (als er een potje openstaat)
┌ Toernooi verder spelen ────── ›┐   (als er een toernooi openstaat)
[        + Nieuw potje          ]   (grote knop, zoals nu)
┌──────────┬──────────┬──────────┐
│ 🏆        │ 🎯        │ 📈        │   drie gelijke tegels
│ Toernooi │ Oefenen  │ Statistieken│
└──────────┴──────────┴──────────┘
Laatste uitslagen                Alles
  ...
```

## Opslag
- Lopend potje: zoals nu als JSON onder `darts.lopend`, uitgebreid met het soort spel (X01 of Cricket) en, als het een
  toernooipotje is, welk potje van het toernooi.
- Lopend toernooi: JSON onder `darts.toernooi`.
- Afgelopen: SwiftData. `Uitslag` krijgt nieuwe velden met standaardwaarden; nieuwe modellen voor een afgelopen
  toernooi en een oefening. Bestaande gegevens blijven werken.

## Aan de bouwer overgelaten
De precieze maten en kleuren binnen de stijl, animaties, iconen (SF Symbols), de opdeling in bestanden en de opzet van
de tests. De volgorde van de poulepotjes mag op elke manier gemaakt worden die aan de regels hierboven voldoet. De
manier waarop de dartbot "mist" (bijvoorbeeld via een spreiding rond het doel), zolang de gemiddelden kloppen.
