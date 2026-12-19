# Toernooi op meerdere borden (meerdere telefoons) — ontwerp

## Waarom
Op een avond met vrienden staan er vaak twee dartborden. Nu loopt een toernooi op één telefoon en is er steeds één
"volgende potje", dus er speelt maar één bord tegelijk. Dirk wil dat meerdere telefoons met de app in hetzelfde toernooi
zitten, zodat beide borden tegelijk een potje spelen en bijhouden. Aan het eind is er één stand met alle cijfers.

Het moet blijven passen bij de app: licht, zonder account, zonder server en zonder internet.

## Doelen
- Twee of meer telefoons in dezelfde ruimte doen mee in één toernooi. Twee borden is het gewone geval, meer mag.
- **Alle telefoons zijn voor de gebruiker gelijk** (keuze van Dirk). Iedere telefoon toont dezelfde stand en hetzelfde
  programma, en iedere telefoon kan zelf het volgende vrije potje starten.
- Een potje wordt op één telefoon gespeeld zoals nu (X01-spelscherm, stem, spraak, alles). De uitslag gaat met alle
  beurten naar de andere telefoons. Stand en statistieken (gemiddelde, 180's, uitgooi) kloppen dus.
- Op de andere telefoons is de tussenstand van een lopend potje te zien ("Jan – Piet · 1–0, Jan op 140").
- Valt de verbinding weg, dan speelt het lopende potje gewoon door. De uitslag gaat vanzelf mee zodra de telefoons elkaar
  weer zien. Er gaat nooit een uitslag verloren en er wordt er nooit één dubbel geteld.

## Geen doel (nu niet)
- Op afstand spelen (andere stad), via internet of iCloud.
- Gewone losse potjes, Cricket of Killer over meerdere telefoons. Alleen het toernooi, en dat is X01.
- Een telefoon als scorebord aan de muur, zonder in te voeren.
- Overstappen van leider (zie hieronder) als de leidende telefoon voorgoed weg is.

## Anti-doelen (dan is het mislukt, ook als het technisch werkt)
- Twee telefoons spelen tegelijk hetzelfde potje, of een speler staat tegelijk op twee borden.
- Een uitslag raakt kwijt of telt dubbel.
- Meedoen kost meer dan een paar tikken. Geen codes overtypen, geen accounts, geen instellingen.
- Het gewone toernooi op één telefoon wordt ingewikkelder. Zonder "meerdere borden" blijft alles zoals het is.
- De app vraagt om toestemming voor het lokale netwerk terwijl je deze functie niet gebruikt.

## Beperkingen
- iOS 26 minimum, alleen iPhone, Swift 6 met strikte concurrency, alles in gewoon Nederlands. Vormgeving zoals de rest
  van de app (`Views/Stijl.swift`).
- Er is geen Mac. CI bij GitHub kan geen twee echte telefoons laten praten. De samenwerking zelf kan alleen Dirk testen,
  met twee iPhones via TestFlight. De rest moet daarom zonder netwerk testbaar zijn (zie Testen).
- Openbare repository: geen geheimen. Er gaat niets over internet en er wordt niets verzameld; het privacy-manifest blijft
  "geen gegevens".
- Bestaande opslag (`darts.toernooi`, `ToernooiUitslag`, `Uitslag`) blijft leesbaar. Een gewoon toernooi uit een oudere
  versie moet gewoon verder kunnen.

## Aanpakken die zijn overwogen
1. **Rechtstreeks tussen telefoons in de buurt (Network-framework: Bonjour en peer-to-peer wifi)** — gekozen. Telefoons
   vinden elkaar vanzelf en praten direct met elkaar, ook zonder router of internet (net als AirDrop). Live tussenstand
   en geen gescan. Nadeel: alleen in dezelfde ruimte, en iOS vraagt één keer toestemming voor het lokale netwerk.
2. **QR-codes over en weer.** Geen verbinding en geen toestemming nodig, maar twee keer scannen per potje, geen
   tussenstand, en een heel potje met alle beurten is groot voor een QR-code. Afgevallen: te veel gedoe tijdens het spelen.
3. **iCloud (CloudKit, gedeeld toernooi).** Werkt ook op afstand, maar iedereen moet in iCloud ingelogd zijn en internet
   hebben, en het is veel complexer. Past niet bij een lichte app zonder account. Afgevallen.

(MultipeerConnectivity is ook overwogen. Het lijkt op 1, maar het is een oudere API met delegates, die lastig samengaat met
Swift 6 en bekendstaat als minder betrouwbaar. Het Network-framework heeft de voorkeur.)

## Hoe het werkt voor de gebruiker
**Starten.** In het venster "Nieuw toernooi" komt een schakelaar **"Op meerdere borden"** (standaard uit), met een
voetregel: "Andere telefoons met de app in deze ruimte kunnen meedoen en tegelijk een potje bijhouden." Staat hij aan,
dan is deze telefoon na Start het toernooi waar anderen in kunnen. Pas dan vraagt iOS om toestemming voor het lokale netwerk.

**Meedoen.** Op het beginscherm van een andere telefoon staat, onder Nieuw potje, een knop **"Meedoen met een toernooi"**.
Die toont de toernooien in de buurt, bijvoorbeeld "Toernooi · Jan, Piet, Klaas, Kees · 501". Tik erop en je zit erin. Zie
je niets, dan staat er: "Geen toernooi gevonden. Zorg dat de andere telefoon het toernooi open heeft en in de buurt is."
Er komt geen code; de spelersnamen zijn genoeg om het goede toernooi te herkennen. Staat er op die telefoon al een potje
of toernooi open, dan vraagt de app eerst, zoals nu bij `OpenPotje`.

**Het toernooischerm op elke telefoon** is het bestaande scherm, met deze aanvullingen:
- Bovenaan een kleine regel over de verbinding: "3 telefoons verbonden". Op een meedoende telefoon die de leider kwijt is:
  "Verbinding met het toernooi kwijt — je lopende potje gaat gewoon door".
- **"Volgende potje"** wordt **"Vrije potjes"**: de eerstvolgende potjes die kunnen. Een potje is vrij als het nog niet
  gespeeld is, de spelers bekend zijn, het niet al op een bord loopt en geen van beide spelers op een ander bord bezig is.
  Bij twee borden staan er meestal één of twee. Elk heeft een knop **Start** (eerst "Wie begint?", zoals nu).
- **"Nu bezig"**: de potjes die op een telefoon lopen, met de tussenstand ("Bord van Piet's telefoon"; zie hieronder hoe
  een telefoon heet) en geen startknop.
- Programma en stand zoals nu, voor iedereen hetzelfde.

**Een potje spelen.** Na Start opent het gewone X01-spelscherm op die telefoon. Bij Klaar of Revanche gaat de uitslag naar
het toernooi. Revanche bestaat bij een toernooipotje niet; daar is één knop terug naar het toernooi, zoals nu. Daarna werken
stand en programma op alle telefoons bij.

**Tegelijk op Start.** Tikken twee telefoons tegelijk op hetzelfde vrije potje, dan krijgt één het. De andere ziet kort
"Dit potje is net op een ander bord begonnen" en blijft op het toernooischerm.

**Een gespeeld potje aanpassen** (bestaande functie "aanpassen/heropenen") kan op elke telefoon, met dezelfde regels als nu.
Het potje gaat dan open op de telefoon die tikte en geldt als "nu bezig".

**Einde.** Is het toernooi klaar, dan toont elke telefoon het eindscherm met winnaar en eindstand, en kan elke telefoon de
uitslag delen.

**Hoe heet een telefoon?** Elke telefoon krijgt in het toernooi een korte naam zodat je ziet waar een potje loopt. Gebruik
de naam van de speler die op die telefoon het laatst een toernooipotje startte; anders "Bord 1", "Bord 2" in volgorde van
meedoen. (Keuze van de bouwer mag eenvoudiger, als het maar herkenbaar is; geen toestelnaam, want die kan persoonlijk zijn.)

## Hoe het werkt achter de schermen
**Eén telefoon is de leider: de telefoon die het toernooi startte.** Voor de gebruiker zijn alle telefoons gelijk, maar
de leider houdt de officiële stand bij en beslist over elke wijziging. Zo kunnen twee telefoons elkaar niet tegenspreken.
- De leider adverteert het toernooi via Bonjour (eigen servicetype, bijvoorbeeld `_dartstoernooi._tcp`, met
  peer-to-peer aan) zolang het toernooi open is en de app actief is.
- Een meedoende telefoon maakt één verbinding met de leider. Meedoende telefoons praten niet met elkaar; alles gaat via
  de leider.
- **Berichten** (JSON, met een versienummer van het formaat):
  - meedoen → de leider antwoordt met het hele toernooi (`Toernooi`), de lijst "nu bezig" en een volgnummer.
  - "ik wil potje N starten" → de leider zegt ja of nee. Bij ja zet hij het potje op "bezig op telefoon X" en stuurt
    iedereen de nieuwe toestand.
  - tussenstand van een lopend potje (klein: legs en rest per speler, wie gooit). Niet bewaard en geen garantie; alleen
    voor de weergave.
  - uitslag van potje N, met het hele `Spel` → de leider verwerkt het met `Toernooi.verwerk`, haalt "bezig" weg en stuurt
    iedereen de nieuwe toestand. De leider bevestigt; tot die bevestiging bewaart de meedoende telefoon de uitslag en
    stuurt hem opnieuw na een herverbinding.
  - aanpassen/heropenen van potje N, en "ik stop met potje N" (het potje wordt afgebroken zonder uitslag) → zelfde
    patroon.
- **Elke wijziging bij de leider verhoogt het volgnummer.** Een meedoende telefoon toont altijd de laatste toestand van de
  leider. Een dubbele uitslag van hetzelfde potje (opnieuw verstuurd na een herverbinding) wordt herkend en één keer
  geteld: het potje is dan al gespeeld met hetzelfde spel.
- **Valt de leider weg** (app dicht, buiten bereik): meedoende telefoons spelen hun lopende potje uit, bewaren de uitslag
  en sturen hem zodra de leider terug is. Zolang de leider weg is, kan niemand een nieuw potje starten; de startknoppen zijn
  uit met de uitleg in de verbindingsregel. Een meedoende telefoon zoekt vanzelf opnieuw verbinding.
- **Valt een meedoende telefoon weg** terwijl hij een potje speelt: het potje blijft "bezig" op die telefoon. Komt hij niet
  terug, dan kan iemand op de leider het potje vrijgeven ("Potje vrijgeven" bij het potje in "Nu bezig", met een vraag of
  het zeker is). Wordt de uitslag daarna toch nog gestuurd, dan wint wat het eerst bij de leider binnenkomt; het andere
  wordt geweigerd met een melding op die telefoon.
- **Wie bewaart wat.** Het toernooi met de officiële stand wordt bewaard op de leider, zoals nu (`darts.toernooi`, bij het
  einde `ToernooiUitslag` met de potjes als `Uitslag`). Statistieken staan dus op de leider.
  Een meedoende telefoon bewaart:
  - een kopie van de laatste toestand, om na het herstarten van de app te kunnen tonen en opnieuw te verbinden;
  - een lopend potje en nog niet bevestigde uitslagen.

  Een meedoende telefoon slaat geen `ToernooiUitslag` en geen `Uitslag` op, zodat zijn eigen statistieken niet vol raken
  met halve toernooien. (Keuze; zie Open voor de bouwer.)
- **Een gewoon toernooi** (schakelaar uit) gebruikt geen netwerk. Het gedraagt zich precies als nu.

## Aanvullingen na de controle (keuzes van de ontwerper, door Dirk na te kijken)
- **Stoppen en verlaten.**
  - Op een meedoende telefoon heet "Toernooi stoppen" **"Toernooi verlaten"**: alleen deze telefoon gaat eruit, het
    toernooi loopt door. Heeft die telefoon nog een lopend potje of een uitslag die de leider nog niet bevestigde, dan
    waarschuwt de vraag daarvoor ("Je potje Jan – Piet is nog niet bij het toernooi aangekomen") en stelt hij voor eerst
    te wachten.
  - Op de leider blijft "Toernooi stoppen" bestaan en stopt het voor iedereen. Lopen er potjes op andere borden, dan noemt
    de vraag die. Meedoende telefoons zien daarna "Het toernooi is gestopt" en gaan terug naar het beginscherm. Een lopend
    potje op zo'n telefoon mag uitgespeeld worden, maar telt nergens meer mee.
- **Aanpassen of heropenen met meerdere borden.**
  - De leider bewaart het oude `Spel` naast "bezig", zolang het opnieuw gespeeld wordt. In de stand blijft de oude uitslag
    meetellen tot de nieuwe binnen is.
  - "Potje vrijgeven" van een heropend potje zet de oude uitslag terug.
  - Heropenen kan niet als het iets wist dat op dit moment op een bord gespeeld wordt. Een poulepotje kan dus niet heropend
    worden zolang er een knock-outpotje bezig is (aanvulling op `kanAanpassen`).
- **Welke potjes "vrij" zijn.**
  - De lijst toont de vrije potjes in de volgorde van het programma, maar hooguit zoveel als er telefoons zonder lopend
    potje zijn (minstens één).
  - Een potje met een speler die net klaar is op een ander bord schuift achter een vrij potje met uitgeruste spelers, als
    dat er is. Kan het niet anders, dan mag hij meteen weer.
  - Bij 4 spelers en 2 borden spelen dus vaak alle vier tegelijk; dat is prima.

## Testen
- **De rekenkern, zonder netwerk en testbaar op Linux** (`Kern/`): de toestand van een toernooi met meerdere borden:
  - welke potjes vrij zijn (geen speler op twee borden);
  - claimen (ja of nee bij gelijktijdigheid);
  - uitslag verwerken en dubbel herkennen;
  - vrijgeven;
  - volgnummers;
  - de berichten coderen en decoderen (met versie, en een onbekend of kapot bericht wordt netjes geweigerd).

  Uitgebreide unit-tests.
- **Het netwerk achter een eenvoudig protocol** (verbinding opzetten, versturen, ontvangen), zodat de modellen in tests met
  een nep-verbinding in het geheugen werken: twee of drie "telefoons" in één test.
- **Proefstanden voor schermafbeeldingen en UI-tests** die een tweede bord nabootsen zonder netwerk:
  - toernooischerm met één potje "nu bezig" op een ander bord en één vrij potje;
  - een meedoende telefoon zonder verbinding;
  - het meedoen-scherm met een gevonden toernooi en met niets gevonden.
- **De echte proef met twee iPhones doet Dirk**, met een korte checklist in het verslag: meedoen, tegelijk spelen, uitslag
  komt over, verbinding even weg, leider-app even dicht.

## Wat vastligt (beslissingen)
- Alle telefoons gelijk voor de gebruiker; achter de schermen beslist de startende telefoon (leider).
- **Het scherm van de leider blijft aan** zolang een toernooi op meerdere borden open is (keuze van Dirk), ook op het
  toernooischerm, zodat de leider bereikbaar blijft. Op het toernooischerm van de leider staat een korte tip: "Laat deze
  telefoon aan, liefst aan de lader: hij houdt het toernooi bij." Gaat de leider toch naar de achtergrond, dan geldt
  het gedrag bij "Valt de leider weg".
- Network-framework met Bonjour en peer-to-peer; alleen in dezelfde ruimte; geen account, geen internet, geen code.
- Alleen het toernooi (X01). Twee borden is het gewone geval, meer mag.
- Uitslag met het hele `Spel`, zodat de statistieken kloppen. De statistieken staan op de leider.
- Een gewoon toernooi blijft precies zoals het is; de toestemming voor het lokale netwerk wordt pas gevraagd bij gebruik.

## Open voor de bouwer
- Hoe de berichten precies heten en eruitzien (wel: JSON, versie, maximumgrootte), en hoe de verbinding wordt opgezet
  (`NWListener`/`NWBrowser`/`NWConnection` met een eenvoudige lengte-voorvoegsel-framing).
- De precieze tekst en plaats van de verbindingsregel en de vrije/bezig-kaarten, binnen de stijl van het bestaande toernooischerm.
- Hoe vaak de tussenstand wordt verstuurd (na elke beurt is genoeg).
- `Info.plist`: `NSLocalNetworkUsageDescription` (Nederlands, bijvoorbeeld "Om samen met andere telefoons in deze ruimte
  één toernooi bij te houden.") en `NSBonjourServices`.
- Of een meedoende telefoon na het einde de eindstand mag bewaren als `ToernooiUitslag` (nu: nee).
