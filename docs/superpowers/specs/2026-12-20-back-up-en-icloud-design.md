# Back-up en iCloud — ontwerp

## Waarom
Dirk wil zijn scores van de ene telefoon naar de andere kunnen meenemen, zonder inloggen of eigen server.
Goedgekeurd: (2) automatisch via iCloud tussen eigen apparaten met hetzelfde Apple ID, en (3) een back-upbestand
dat je kunt exporteren en importeren (ook tussen telefoons van verschillende mensen).

## Doelen
- Alle afgelopen potjes (`Uitslag`), toernooien (`ToernooiUitslag`) en oefeningen (`OefenUitslag`) gaan mee.
- Geen account, geen server, geen gegevens bij ons: alleen het bestand dat de gebruiker zelf deelt, en de eigen iCloud.
- Niets dubbel na importeren of synchroniseren; verwijderen op de ene telefoon blijft verwijderd op de andere.

## Niet-doelen
- Lopende (nog niet afgelopen) potjes, instellingen, namenlijst en het toernooi-op-meerdere-borden worden niet meegenomen.
- Geen samenvoegen van spelersnamen (Jan en jan blijven zoals de statistieken ze nu al behandelen).

## Aanpak (gekozen)
Overwogen:
1. SwiftData met CloudKit-synchronisatie. Vraagt dat het CloudKit-schema eerst in de ontwikkelomgeving ontstaat en
   naar productie wordt uitgerold; dat lukt alleen met een ontwikkelversie op een Mac of telefoon. Er is geen Mac,
   en TestFlight gebruikt altijd productie. Valt af.
2. **Eén back-upformaat voor beide** (gekozen): de app schrijft automatisch een back-upbestand per toestel in de
   eigen iCloud Drive-map van de app (onzichtbaar in Bestanden) en leest de bestanden van de andere toestellen in.
   Hetzelfde formaat en dezelfde samenvoegregels gelden voor het handmatige back-upbestand. Geen CloudKit-schema nodig,
   alleen de iCloud Documents-mogelijkheid.
3. Alleen `NSUbiquitousKeyValueStore`: maximaal 1 MB, te klein voor jaren aan potjes. Valt af.

## Het bestand
- JSON, met `versie: 1`, `gemaakt` (datum), `toestel` (willekeurige id per installatie, nooit de toestelnaam),
  lijsten `uitslagen`, `toernooien`, `oefeningen` (platte gegevens, alle velden van de modellen) en `verwijderd`
  (sleutels van verwijderde items met de datum van verwijderen).
- Sleutel per item (om dubbel te herkennen):
  - toernooipotje: `t|<toernooiID>|<wedstrijd>`; bij gelijke sleutel wint de nieuwste `datum` (zo werkt "Uitslag aanpassen" door);
  - ander potje: `p|<soort>|<datum in ms>|<namen>`;
  - toernooi: `T|<id>`;
  - oefening: `o|<soort>|<datum in ms>|<naam>|<bereik>`.
- Onbekende versie of onleesbaar bestand: niets veranderen, nette melding.

## Samenvoegen
- iCloud: wat in een ander bestand staat en hier ontbreekt komt erbij, tenzij het hier (of daar) als verwijderd staat
  en het verwijderen later was dan het item; verwijderd-sleutels van de ander worden hier ook toegepast.
- Handmatig importeren is "terugzetten": alles uit het bestand dat hier ontbreekt komt erbij, ook als het hier ooit
  verwijderd was (die verwijdering wordt dan vergeten). Er wordt niets weggehaald.
- Verwijderen in Uitslagen legt de sleutel(s) vast als verwijderd (`darts.verwijderd`, UserDefaults).

## Wat de gebruiker ziet
- Beginscherm, onderaan: rij "Back-up en iCloud" (`gegevensKnop`) naar het scherm **Back-up en iCloud**:
  - schakelaar "Bewaar in iCloud" (`icloudSchakelaar`, standaard aan) met de regel eronder:
    "Je uitslagen staan op al je apparaten met hetzelfde Apple ID." en de status
    ("Bijgewerkt om 14:03", "Log in bij iCloud en zet iCloud Drive aan in Instellingen om dit te gebruiken", of "iCloud is nu niet bereikbaar");
  - knop "Maak een back-upbestand" (`exportKnop`, deelblad met het bestand "Darts back-up 20-12-2026.json");
  - knop "Zet een back-up terug" (`importKnop`, bestandskiezer) met daarna de melding
    "23 potjes, 1 toernooi en 4 oefeningen toegevoegd; 12 stonden er al." of "Dit bestand is geen back-up van Darts.";
  - korte uitleg onderaan: "Bij een nieuwe iPhone gaan je uitslagen ook mee met de gewone iPhone-back-up."
- In proefmodus raakt de app iCloud nooit aan.

## Opslag en randvoorwaarden
- iCloud-container `iCloud.nl.dirkdarts.app`, alleen iCloud Documents; entitlements-bestand in het project.
- Lezen en schrijven met `NSFileCoordinator`, niet op de main thread; bestanden die nog niet gedownload zijn worden
  aangevraagd en de volgende keer ingelezen.
- Schrijven: na een wijziging (een paar seconden later) en als de app naar de achtergrond gaat. Lezen: bij opstarten
  en als de app weer actief wordt.
- De TestFlight-workflow controleert na het exporteren dat de app de iCloud-entitlements echt heeft, anders faalt hij.
  Lukt het automatisch ondertekenen niet met iCloud, dan zet Dirk één keer iCloud aan bij de App ID in zijn
  Apple Developer-account (uitleg volgt dan).

## Testen
- Bestandsformaat, sleutels en samenvoegregels in `Kern/` (Linux-tests), inclusief verwijderen, "Uitslag aanpassen",
  dubbel importeren, onbekende versie.
- Omzetten tussen modellen en bestand en het toepassen op SwiftData in app-tests (CI).
- UI-test en schermafbeelding van het scherm Back-up en iCloud (proef: iCloud niet ingelogd).
- Echte synchronisatie test Dirk met twee apparaten (checklist).
