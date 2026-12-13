# Darts voor iPhone

Een dartsteller voor iPhone met 301, 501, 701, Cricket, toernooien en oefeningen, gemaakt in SwiftUI voor iOS 26.

Bij 301, 501 en 701 kun je een beurttotaal invoeren of **Per pijl** aanzetten. Dat kan bij een nieuw potje en tijdens het spelen. Tik voor een enkele score op het getal. Kies voor een dubbel of triple eerst **Dubbel** of **Treble**. De volgende pijl staat weer op **Enkel**. Voor 25, Bull (50) en Mis zijn er aparte knoppen.

De app telt mee en sluit de beurt na drie pijlen, een bust of een uitgooi. Met de terugpijl corrigeer je ook de laatste pijl van een afgeronde beurt. De app onthoudt de invoerstand en je onafgemaakte beurt.

## Naar TestFlight

1. Voeg onder *Settings › Secrets and variables › Actions* de vier geheimen toe: `ASC_KEY_ID`, `ASC_ISSUER_ID`, `ASC_KEY_P8` en `APPLE_TEAM_ID` (dezelfde als bij Poule).
2. Registreer de bundle-ID `nl.dirkdarts.app` op developer.apple.com en maak in App Store Connect een app aan met die bundle-ID.
3. Start *Actions › Naar TestFlight › Run workflow*. Na zo'n 5 minuten bouwen en 5 tot 15 minuten verwerking bij Apple staat de build in TestFlight.

Bij elke push draait `ios.yml`: tests in de simulator en schermafbeeldingen (artefact *Schermafbeeldingen*).
