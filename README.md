# Darts voor iPhone

Een eenvoudige teller voor 501 (legs en sets, alleen of met z'n tweeën), gemaakt in SwiftUI voor iOS 26.
Je tikt per beurt het totaal van je drie pijlen in. De app toont je uitgooi-tip en je gemiddelde, en je kunt elke beurt ongedaan maken.

## Naar TestFlight

1. Voeg onder *Settings › Secrets and variables › Actions* de vier geheimen toe: `ASC_KEY_ID`, `ASC_ISSUER_ID`, `ASC_KEY_P8` en `APPLE_TEAM_ID` (dezelfde als bij Poule).
2. Registreer de bundle-ID `nl.dirkdarts.app` op developer.apple.com en maak in App Store Connect een app aan met die bundle-ID.
3. Start *Actions › Naar TestFlight › Run workflow*. Na zo'n 5 minuten bouwen en 5 tot 15 minuten verwerking bij Apple staat de build in TestFlight.

Bij elke push draait `ios.yml`: tests in de simulator en schermafbeeldingen (artefact *Schermafbeeldingen*).
