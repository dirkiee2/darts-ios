# Back-up en iCloud — bouwplan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Uitslagen, toernooien en oefeningen meenemen naar een andere telefoon: automatisch via de eigen iCloud Drive van de app, en met de hand via een back-upbestand.

**Architecture:** Eén bestandsformaat (`Kern/Backup.swift`, platte Codable-gegevens + sleutels + samenvoegregels, Linux-testbaar). De app zet SwiftData-modellen om naar dat formaat en past een samenvoegresultaat toe (`State/Gegevens.swift`). `State/ICloudSync.swift` schrijft per toestel een bestand in de iCloud-container en leest die van andere toestellen. Scherm `Views/GegevensScherm.swift`.

**Tech Stack:** Swift 6, SwiftUI, SwiftData, Foundation (`FileManager` ubiquity container, `NSFileCoordinator`), XCTest.

**Spec:** `docs/superpowers/specs/2026-12-20-back-up-en-icloud-design.md`

## Global Constraints
- iOS 26 minimum, alleen iPhone, Swift 6 met `SWIFT_STRICT_CONCURRENCY: complete`. Wat alleen iOS 27 heeft achter `if #available(iOS 27.0, *)`.
- Teksten in gewoon Nederlands, kopjes als gewone zin; de exacte teksten staan in de spec ("Wat de gebruiker ziet").
- Vormgeving volgens `Views/Stijl.swift`; glascontrole `python3 tools/liquid-glass/check_glass.py apple --target 26.0 --strict` blijft schoon. Datums en getallen via `Opmaak` (nl_NL).
- Openbare repo: alleen verzonnen namen (Jan, Piet, Klaas, Kees). Nooit de toestelnaam opslaan of versturen.
- Bestaande opslag blijft leesbaar: geen wijziging aan de `@Model`-klassen behalve eventueel nieuwe velden met standaardwaarde; `MigratieTests` en `OudeSchemas.swift` niet aanpassen.
- iCloud-container `iCloud.nl.dirkdarts.app`, alleen iCloud Documents. Proefmodus (`-dartsProef`) raakt iCloud nooit.
- Bestandsversie `1`. UserDefaults-sleutels: `darts.icloud` (Bool, standaard aan), `darts.verwijderd` (JSON), `darts.toestel` (UUID).
- Kern-tests op Linux: `export PATH=/tmp/claude-0/s/497884010398/scratchpad/swift/swift-6.2-RELEASE-ubuntu24.04/usr/bin:$PATH && swift test` (nieuwe testbestanden in `sources` van `Package.swift`). App bouwt alleen bij GitHub; controleer app-bestanden met `swiftc -parse`. Houd SwiftUI-uitdrukkingen klein.
- Nieuwe schermen: in `State/Proef.swift`, `StartScherm` (`-dartsScherm`), `scripts/schermen.sh` en `CLAUDE.md`.

## Review Focus
1. **Hetzelfde bestand twee keer importeren** of twee toestellen die elkaars bestanden steeds inlezen: niets dubbel. → Task 1 en 2.
2. **Verwijderen op toestel A**, daarna synchroniseren met B die het item nog heeft: het komt niet terug op A en verdwijnt op B. → Task 1.
3. **"Uitslag aanpassen" van een toernooipotje** op A: B krijgt de nieuwe uitslag, niet beide. → Task 1.
4. **Kapot, leeg of vreemd bestand** (andere app, andere versie): nette melding, niets veranderd. → Task 1 en 2.
5. **Geen iCloud-account of geen entitlements**: app werkt gewoon door, scherm zegt het rustig, niets crasht. → Task 3.

---

### Task 1: Rekenkern — bestandsformaat, sleutels en samenvoegen (Linux)

**Files:**
- Create: `apple/Darts/Kern/Backup.swift`
- Create: `apple/DartsTests/BackupTests.swift` (toevoegen aan `sources` in `Package.swift`)

**Interfaces:**
- Produces (alles `Codable, Equatable, Sendable`):
  - `struct UitslagGegevens` met precies de opgeslagen velden van `Uitslag` (lees `State/Uitslag.swift`: `datum, namen, winnaar, sets, legs, gemiddeldes, hoogste, honderdTachtigs, hoogsteUitgooi, setsNodig, legsPerSet, startScore, doubleIn, eersteNegen, honderdPlus, honderdVeertigPlus, besteLeg, uitgooiKansen, uitgooiBenut, toernooiID, toernooiWedstrijd, soort, marksPerRonde, bot`) en `var sleutel: String`.
  - `struct ToernooiGegevens` met de velden van `ToernooiUitslag` (lees `State/ToernooiUitslag.swift`) en `var sleutel: String`.
  - `struct OefenGegevens` (`datum, naam, soort, score, bereik`) en `var sleutel: String`.
  - `struct Verwijdering { let sleutel: String; let datum: Date }`
  - `struct Backup { var versie: Int; var gemaakt: Date; var toestel: UUID; var uitslagen: [UitslagGegevens]; var toernooien: [ToernooiGegevens]; var oefeningen: [OefenGegevens]; var verwijderd: [Verwijdering] }` met `static let huidigeVersie = 1`.
  - `enum BackupFout: Error, Equatable { case onleesbaar, andereVersie }`
  - `enum BackupCodec { static func codeer(_ b: Backup) throws -> Data; static func decodeer(_ d: Data) throws -> Backup }` (ISO-8601 datums met fracties; andere versie → `.andereVersie`, rommel/leeg → `.onleesbaar`).
  - `struct Samenvoeging { var nieuweUitslagen: [UitslagGegevens]; var vervangUitslagen: [UitslagGegevens]; var weg: Set<String>; var nieuweToernooien: [ToernooiGegevens]; var nieuweOefeningen: [OefenGegevens]; var alAanwezig: Int }` — `vervangUitslagen` bevat toernooipotjes waarvan de nieuwe een latere `datum` heeft dan de bestaande met dezelfde sleutel; `weg` = sleutels die hier verwijderd moeten worden.
  - `enum Samenvoegen { static func sync(hier: Backup, daar: Backup) -> Samenvoeging; static func terugzetten(hier: Backup, bestand: Backup) -> Samenvoeging }`

Regels:
- Sleutels: toernooipotje `t|<toernooiID uuidString>|<wedstrijd>`; ander potje `p|<soort>|<Int(datum.timeIntervalSince1970*1000)>|<namen gescheiden door \u{1F}>`; toernooi `T|<id uuidString>`; oefening `o|<soort>|<ms>|<naam>|<bereik ?? "">`.
- `sync`: een item van daar komt erbij als de sleutel hier ontbreekt en er geen verwijdering (hier of daar) is met `datum >= item.datum` voor die sleutel. Een verwijdering van daar haalt het item hier weg als het item hier niet nieuwer is dan de verwijdering. Een toernooipotje met dezelfde sleutel en latere datum daar → `vervangUitslagen`. Gelijk = `alAanwezig`.
- `terugzetten`: alles uit `bestand` dat hier ontbreekt komt erbij (verwijderingen worden genegeerd), latere toernooipotjes vervangen; `weg` is altijd leeg.

- [ ] **Step 1: Schrijf de falende tests** in `BackupTests.swift`:
  - `testCodecHeenEnWeer` (alle drie soorten, verwijderingen; datums met milliseconden blijven gelijk).
  - `testCodecWeigert`: `Data()` en `Data("x".utf8)` → `.onleesbaar`; versie 2 → `.andereVersie`; geldige JSON van iets anders (`{"a":1}`) → `.onleesbaar`.
  - `testSleutels`: de vier vormen hierboven exact.
  - `testSyncVoegtToeEnTeltDubbel`: daar heeft 3 potjes waarvan 1 hier ook → 2 nieuw, `alAanwezig == 1`; nogmaals syncen na toepassen → 0 nieuw.
  - `testSyncVerwijderingWint`: hier verwijderd na de datum van het item, daar heeft het nog → niet toegevoegd; daar verwijderd, hier heeft het → in `weg`.
  - `testSyncNieuwerItemWintVanOudeVerwijdering`: verwijdering vóór de datum van het item → item komt erbij.
  - `testSyncToernooipotjeAangepast`: zelfde sleutel `t|…`, daar latere datum → in `vervangUitslagen`, niet in nieuw.
  - `testTerugzettenNegeertVerwijderingen`: hier verwijderd, bestand heeft het → komt erbij; `weg` leeg.
- [ ] **Step 2: Draai** `swift test --filter BackupTests` → faalt (types ontbreken).
- [ ] **Step 3: Bouw** `Kern/Backup.swift` (alleen Foundation).
- [ ] **Step 4: Draai** `swift test` → alles groen.
- [ ] **Step 5: Commit** ("Kern voor back-up: bestandsformaat, sleutels en samenvoegen").

### Task 2: App — omzetten, toepassen, verwijderingen en het scherm Back-up en iCloud (zonder iCloud)

**Files:**
- Create: `apple/Darts/State/Gegevens.swift`
- Create: `apple/Darts/Views/GegevensScherm.swift`
- Modify: `apple/Darts/Views/UitslagenScherm.swift` (verwijderingen vastleggen), `apple/Darts/Views/StartScherm.swift` (rij `gegevensKnop` onderaan, `-dartsScherm gegevens`), `apple/Darts/State/Proef.swift`, `scripts/schermen.sh`, `CLAUDE.md`
- Create: `apple/DartsTests/GegevensTests.swift`; Modify: `apple/DartsUITests/DartsUITests.swift`

**Interfaces:**
- Consumes: alles uit Task 1.
- Produces:
  - `extension UitslagGegevens { init(_ u: Uitslag) }`, `extension Uitslag { convenience init(_ g: UitslagGegevens) }`, idem voor `ToernooiUitslag`/`ToernooiGegevens` en `OefenUitslag`/`OefenGegevens`.
  - `enum Verwijderd { static func leg(_ sleutels: [String], in opslag: UserDefaults); static func lijst(_ opslag: UserDefaults) -> [Verwijdering]; static func vergeet(_ sleutels: Set<String>, in opslag: UserDefaults) }` (sleutel `darts.verwijderd`).
  - `@MainActor enum Gegevens { static func backup(context: ModelContext, opslag: UserDefaults) -> Backup; static func pasToe(_ s: Samenvoeging, context: ModelContext) throws; static func toestel(_ opslag: UserDefaults) -> UUID; static func importeer(_ data: Data, context: ModelContext, opslag: UserDefaults) -> String }` — `importeer` decodeert, roept `Samenvoegen.terugzetten` aan, past toe, vergeet de verwijderingen van wat terugkwam en geeft de meldtekst uit de spec terug ("23 potjes, 1 toernooi en 4 oefeningen toegevoegd; 12 stonden er al." — enkelvoud/meervoud kloppend, onderdelen met 0 weglaten; niets nieuw: "Alles uit dit bestand stond er al."; fout: "Dit bestand is geen back-up van Darts." of bij andere versie "Deze back-up komt uit een nieuwere versie van Darts.").
  - `GegevensScherm` volgens de spec (schakelaar en status komen in Task 3 echt werkend; zet hier al de UI met een `ICloudStatus`-weergave die Task 3 vult — zie Task 3 Interfaces; in deze task mag de schakelaar `darts.icloud` lezen/schrijven en de status "Log in bij iCloud in Instellingen om dit te gebruiken" tonen).
  - Export: tijdelijk bestand "Darts back-up dd-MM-yyyy.json" (datum via `Opmaak`/nl_NL) via `ShareLink`; import via `.fileImporter(allowedContentTypes: [.json])` met security-scoped toegang.

- [ ] **Step 1: Schrijf tests** `GegevensTests` (in-memory container zoals `UitslagTests`): heen-en-weer omzetten van alle velden; `importeer` twee keer → tweede keer "Alles uit dit bestand stond er al." en geen dubbele rijen; kapotte data → foutmelding en niets veranderd; verwijderen via `UitslagenScherm`-pad legt sleutels vast (test de functie die het scherm aanroept). UI-test `testGegevensScherm` in `DartsUITests`: `-dartsProef leeg -dartsScherm gegevens` → `icloudSchakelaar`, `exportKnop`, `importKnop` bestaan.
- [ ] **Step 2: Bouw** de bestanden; voeg `-dartsScherm gegevens` toe (schermafbeeldingen `8g-gegevens`, `8g2-gegevens-donker`) in Proef/StartScherm/schermen.sh/CLAUDE.md. Controleer `swiftc -parse`, `swift test`, glascontrole, `bash -n scripts/schermen.sh`.
- [ ] **Step 3: Commit** ("Back-upbestand: exporteren, terugzetten en scherm Back-up en iCloud").

### Task 3: iCloud — container, synchroniseren en controle in de TestFlight-workflow

**Files:**
- Create: `apple/Darts/Darts.entitlements`; Modify: `apple/project.yml` (`CODE_SIGN_ENTITLEMENTS: Darts/Darts.entitlements` bij target Darts)
- Create: `apple/Darts/State/ICloudSync.swift`; Modify: `apple/Darts/DartsApp.swift`, `apple/Darts/Views/GegevensScherm.swift`
- Modify: `.github/workflows/naar-testflight.yml` (controle entitlements na export), `CLAUDE.md`

**Interfaces:**
- Consumes: `Gegevens`, `Samenvoegen.sync`, `BackupCodec` (Task 1–2).
- Produces:
  - Entitlements: `com.apple.developer.icloud-container-identifiers` = [`iCloud.nl.dirkdarts.app`], `com.apple.developer.icloud-services` = [`CloudDocuments`], `com.apple.developer.ubiquity-container-identifiers` = [`iCloud.nl.dirkdarts.app`].
  - `enum ICloudStatus: Equatable { case uit, nietIngelogd, nietBereikbaar, bijgewerkt(Date), bezig }`
  - `@MainActor @Observable final class ICloudSync { init(opslag: UserDefaults, actief: Bool); var status: ICloudStatus; var aan: Bool (darts.icloud); func start(context: ModelContext); func appActief(); func appAchtergrond(); func gewijzigd() }` — `actief: false` in proefmodus (dan doet hij niets en is de status `.nietIngelogd`).
  - Schrijven: `<container>/Documents/darts-<toestel>.json` via `NSFileCoordinator` op een achtergrondtaak, 3 s na `gewijzigd()` en bij `appAchtergrond()`. Lezen: alle `darts-*.json` behalve het eigen bestand bij `start` en `appActief()`; niet-gedownloade bestanden met `startDownloadingUbiquitousItem` aanvragen. Per gelezen bestand `Samenvoegen.sync` + `Gegevens.pasToe`, daarna het eigen bestand opnieuw schrijven.
  - Containerpad ophalen met `FileManager.default.url(forUbiquityContainerIdentifier: "iCloud.nl.dirkdarts.app")` buiten de main thread; `ubiquityIdentityToken == nil` → `.nietIngelogd`; url nil (geen entitlement/geen netwerk) → `.nietBereikbaar`. Nooit crashen.
  - `gewijzigd()` aanroepen na elk bewaren van een uitslag/toernooi/oefening en na verwijderen en importeren (zoek de plekken: `Uitslag.bewaarToernooipotje`, `Afronden`, eindschermen, `BordenUitslagBewaarder`, `OefenModel`, `UitslagenScherm`). Eenvoudigste toegestane vorm: luisteren naar `ModelContext.didSave` (NotificationCenter) in `ICloudSync`.
  - Workflow `naar-testflight.yml`: na `-exportArchive` het `.ipa` uitpakken en met `codesign -d --entitlements :- Payload/Darts.app` controleren dat `iCloud.nl.dirkdarts.app` erin staat; zo niet: duidelijke foutregel "iCloud-entitlement ontbreekt: zet iCloud aan bij de App ID nl.dirkdarts.app (container iCloud.nl.dirkdarts.app)" en `exit 1`.

- [ ] **Step 1: Bouw** entitlements, project.yml, `ICloudSync`, koppeling in `DartsApp` (scenePhase) en het scherm (status-teksten uit de spec; "Bijgewerkt om HH:mm" via `Opmaak`). Proefmodus: `actief: false`.
- [ ] **Step 2: Test** wat zonder iCloud te testen is in `GegevensTests` of een nieuwe `ICloudSyncTests`: de samenvoeging van twee bestanden in een tijdelijke map (maak de map-functie injecteerbaar: `init(opslag:actief:map: (() -> URL?)? = nil)`), twee keer lezen geeft niets dubbel, eigen bestand wordt overgeslagen.
- [ ] **Step 3: Werk** de workflow-controle en `CLAUDE.md` bij (rij voor Backup/Gegevens/ICloudSync, sleutels, wat Dirk eventueel in het Apple Developer-account moet aanzetten).
- [ ] **Step 4: Controleer** `swiftc -parse`, `swift test`, glascontrole, YAML-geldigheid (`python3 -c "import yaml,sys;yaml.safe_load(open('.github/workflows/naar-testflight.yml'))"`), plist-geldigheid van het entitlements-bestand.
- [ ] **Step 5: Commit** ("iCloud: back-up per toestel in iCloud Drive en controle in de TestFlight-workflow"). Schrijf in het verslag de checklist voor Dirk (twee apparaten, zelfde Apple ID).
