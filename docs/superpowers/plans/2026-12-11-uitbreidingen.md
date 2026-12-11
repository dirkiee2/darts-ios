# Darts-uitbreidingen Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** De darts-app uitbreiden met 301/701, double-in, 1–4 spelers, meer cijfers, statistieken, een stem, een toernooi, oefenspellen, Cricket en een dartbot.

**Architecture:** De X01-kern (`Kern/Spel.swift`) krijgt alleen opties. Cricket, de oefenspellen, het toernooi en de dartbot zijn losse rekenkernen in `apple/Darts/Kern/` (alleen `Foundation`, getest op Linux met `swift test`). Elke kern krijgt een eigen `@Observable` model in `State/` en eigen schermen in `Views/`. Het toernooi is een laag bovenop gewone X01-potjes van twee spelers.

**Tech Stack:** Swift 6, SwiftUI (iOS 26), SwiftData, Swift Charts, AVFoundation (`AVSpeechSynthesizer`), XCTest. Bouw: XcodeGen + GitHub Actions (`ios.yml`). Rekenkern ook op Linux via `Package.swift` in de root.

**Spec:** `docs/superpowers/specs/2026-12-11-uitbreidingen-design.md` (lees hem helemaal; de schetsen en de "Keuze Claude"-regels zijn bindend). Ook `CLAUDE.md`.

## Global Constraints

- iOS 26 minimaal, alleen iPhone, Swift 6 met `SWIFT_STRICT_CONCURRENCY: complete`. iOS 27-API's alleen achter `if #available(iOS 27.0, *)`.
- Bestanden in `apple/Darts/Kern/` importeren **alleen `Foundation`** (geen SwiftUI, UIKit, SwiftData, AVFoundation): ze moeten op Linux compileren.
- Alle teksten in de app in gewoon Nederlands; kopjes als gewone zin. Code en namen in het Nederlands, zoals de bestaande code.
- Stijl uit `Views/Stijl.swift`: `dartsAchtergrond()`, `kaartStijl()`, `Color.kaart`, `KaartHoek.buiten` (26) / `.binnen` (14), `.continuous`, `DrukStijl`, `Bovenkop`, systeemknoppen. Glas (`glassEffect`) alleen voor wat boven de inhoud zweeft. `python3 tools/liquid-glass/check_glass.py apple --target 26.0 --strict` moet schoon blijven.
- Licht en donker; Dynamic Type mag lay-outs niet breken (lange namen `lineLimit(1)`).
- Spelschermen passen op een iPhone 17 zonder scrollen; het scherm blijft aan tijdens elk spel (`isIdleTimerDisabled`).
- Houd Swift-uitdrukkingen klein (GitHub-compiler: "unable to type-check"). Splits grote `body`'s in kleine `View`s of functies.
- Bestaande opgeslagen gegevens blijven werken: nieuwe velden in `Codable`-structs worden met `decodeIfPresent` gelezen; nieuwe `@Model`-velden hebben een standaardwaarde in de declaratie.
- Repository is openbaar: voorbeeldnamen Jan, Piet, Klaas, Mark, Kees, Wim, Henk, Bert.
- Geen TestFlight-upload, geen merge naar `main`. Werk op branch `claude/dreamy-brown-k8ulgg`.
- Commitberichten eindigen met:
  ```
  Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
  Claude-Session: https://claude.ai/code/session_01FPabRtBxTNXGSQze6uznni
  ```

## Werkwijze testen (geldt voor elke taak)

- **Rekenkern (Linux):** `export PATH=/tmp/claude-0/s/497884010398/scratchpad/swift/swift-6.2-RELEASE-ubuntu24.04/usr/bin:$PATH` en dan `swift test` in de repo-root. Nieuwe kern-testbestanden voeg je toe aan `sources:` van `DartsKernTests` in `Package.swift`. Kern-tests gebruiken `@testable import Darts`, net als nu.
- **App (iOS):** er is geen Mac. `scripts/ci.sh` (taak 1) start `ios.yml` op de branch, wacht en print het resultaat (± 13 minuten; draai hem met `run_in_background`). Een taak met schermen is pas af als `scripts/ci.sh` groen is. Taken zonder schermen draaien hem ook, tenzij er alleen Kern-bestanden zijn veranderd.
- **Schermafbeeldingen:** nieuwe schermen krijgen een regel in `scripts/schermen.sh`. `scripts/ci.sh` downloadt het artefact naar `shots/` (genegeerd door git). Bekijk elke nieuwe afbeelding met de Read-tool en vergelijk met de schets in de spec.

## Review Focus

1. **Oude opgeslagen gegevens na de update**: een lopend potje (`darts.lopend`, JSON zonder `doubleIn`) en bestaande `Uitslag`-rijen moeten na de update gewoon laden. Test in taak 2 (decode van oude JSON) en taak 5 (`Uitslag` zonder nieuwe velden → "–").
2. **Een open potje overschrijven**: Nieuw potje, een toernooipotje starten of Cricket starten terwijl er al iets openstaat, vraagt eerst om bevestiging. Test in taak 3 (UI-test) en taak 10 (UI-test).
3. **Ongedaan maken over een leg-grens en bij de dartbot**: ongedaan na een gewonnen leg herstelt de rest en het stipje; bij de dartbot haalt het jouw beurt én die van de bot weg; bij Cricket per pijl. Tests in taak 2, 14 en 16.
4. **Toernooi met een oneven aantal of 3 spelers**, en gelijke standen tussen 3 spelers (cirkel A>B>C>A). Tests in taak 8.
5. **Lange namen en 4 spelers op een klein scherm**: "Bartholomeus" en 4 spelers mogen niets laten overlappen. Proefstand `vier` gebruikt een lange naam (taak 3).

---

### Task 1: Testgereedschap (Linux-kern en CI vanaf de branch)

**Files:**
- Create: `Package.swift` (repo-root; staat al als werkversie in de werkmap, niet vastgelegd)
- Create: `scripts/ci.sh`
- Modify: `.gitignore` (voeg `.build/` en `shots/` blijft)
- Modify: `CLAUDE.md` (sectie "Bouwen en testen": twee regels over `swift test` en `scripts/ci.sh`)

**Interfaces:**
- Produces: `swift test` draait alle kern-tests; `scripts/ci.sh` → exit 0 bij groen, anders 1, en print de foutregels. Artefact in `shots/`.

- [ ] **Step 1:** `Package.swift` vastleggen zoals hij nu in de werkmap staat (target `Darts` = `apple/Darts/Kern`, testtarget `DartsKernTests` = `apple/DartsTests` met `sources: ["SpelTests.swift", "UitgooiTests.swift"]`).
- [ ] **Step 2:** `swift test` → verwacht: `Executed 15 tests, with 0 failures`.
- [ ] **Step 3:** `scripts/ci.sh` schrijven (bash, `set -euo pipefail`):
  1. `gh api -X POST repos/dirkiee2/darts-ios/actions/workflows/ios.yml/dispatches -f ref=<huidige branch>`
  2. wacht tot er een nieuwe run voor die branch is (`actions/workflows/ios.yml/runs?branch=…&event=workflow_dispatch&per_page=1`), en poll elke 30 s tot `status == completed` (max. 40 min)
  3. print per job de conclusie; bij een mislukte job de log (`actions/jobs/<id>/logs`) gefilterd op `error:|✘|failed|recorded an issue` (max. 80 regels)
  4. download het artefact `Schermafbeeldingen` (`actions/runs/<id>/artifacts`, dan `…/zip`) en pak het uit naar `shots/` (eerst leegmaken)
  5. exit 0 als de run `success` is, anders 1
- [ ] **Step 4:** `bash scripts/ci.sh` (achtergrond) → verwacht groen, en `shots/1-start.png` bestaat.
- [ ] **Step 5:** Commit: `Kern ook op Linux testen en CI vanaf de branch`.

---

## Deel 1 — 301/501/701, double-in en 1–4 spelers

### Task 2: X01-kern: double-in, 1–4 spelers, bust van de bot

**Files:**
- Modify: `apple/Darts/Kern/Spel.swift`
- Test: `apple/DartsTests/SpelTests.swift`

**Interfaces:**
- Produces:
  - `Instellingen.doubleIn: Bool = false`, `Instellingen.dartbot: Int? = nil` (niveau 1…10; als gezet is speler-index 1 de bot). Eigen `init(from:)` met `decodeIfPresent` voor `legsPerSet`, `sets`, `beginner`, `startScore`, `doubleIn`, `dartbot`. Memberwise init blijft werken met dezelfde volgorde + nieuwe parameters achteraan.
  - `Stand.isIn: [Bool]` (zonder double-in altijd `true`; reset per leg).
  - `Spel.gooiBust() throws -> Gebeurtenis` — legt een bust-beurt vast voor wie aan de beurt is (score 0, 3 pijlen, `bust: true`); gooit `.potjeIsKlaar` na afloop.
  - Bestaande `gooi(_:pijlen:)` ongewijzigd van vorm.

- [ ] **Step 1: Failing tests** in `SpelTests.swift`:
  - `testOudeJsonZonderNieuweVelden`: decodeer `{"instellingen":{"spelers":["A","B"],"legsPerSet":3,"sets":1,"beginner":0,"startScore":501},"beurten":[{"speler":0,"score":60,"bust":false,"pijlen":3,"uit":false}]}` → `stand.rest == [441, 501]`, `instellingen.doubleIn == false`, `instellingen.dartbot == nil`.
  - `testStartScore301en701`: 301 → `rest == [301]`; 701 → `[701]`.
  - `testDoubleInNulTotIn`: double-in, 1 speler, 501: `gooi(0)` → `.beurt`, `isIn == [false]`, rest 501; `gooi(40)` → `isIn == [true]`, rest 461.
  - `testDoubleInResetPerLeg`: na een gewonnen leg is `isIn` weer `[false, false]`.
  - `testVierSpelersBeurtvolgorde`: 4 spelers, beginner 2: `aanBeurt` loopt 2,3,0,1,2; na een leg van speler 2 begint speler 3.
  - `testGooiBust`: rest 32, `gooiBust()` → `.bust`, rest blijft 32, laatste beurt `bust == true`, `pijlen == 3`.
  - `testOngedaanOverLegGrens`: leg uitgooien, `ongedaan()` → rest van de winnaar terug op de uitgooi-rest, legs `[0, 0]`, `aanBeurt` weer de winnaar.
- [ ] **Step 2:** `swift test` → nieuwe tests falen (compileerfout op `doubleIn`/`gooiBust`/`isIn`).
- [ ] **Step 3:** Implementeer. `bereken` houdt `isIn` bij: bij `doubleIn` wordt een speler "in" bij zijn eerste beurt met `score > 0` in de leg; zonder double-in is iedereen meteen in.
- [ ] **Step 4:** `swift test` → alles groen.
- [ ] **Step 5:** Commit: `Rekenkern: 301/701, double-in en tot 4 spelers`.

### Task 3: Nieuw potje, spelscherm voor 3–4 spelers, open potje bevestigen

**Files:**
- Modify: `apple/Darts/State/Voorkeuren.swift` (`aantalSpelers` max 4, nieuw `startScore` (301/501/701, standaard 501), `doubleIn` (standaard false))
- Modify: `apple/Darts/Views/NieuwPotjeScherm.swift`
- Modify: `apple/Darts/Views/SpelScherm.swift` (raster bij 3–4, "Nog niet in", titel)
- Modify: `apple/Darts/Views/StartScherm.swift` (bevestiging bij open potje)
- Modify: `apple/Darts/Views/EindeScherm.swift`, `apple/Darts/Views/UitslagenScherm.swift`, `apple/Darts/State/Uitslag.swift` (3–4 namen; spelvormtekst met startscore)
- Modify: `apple/Darts/State/Proef.swift` (+ `vier`), `scripts/schermen.sh`, `apple/DartsUITests/DartsUITests.swift`

**Interfaces:**
- Consumes: Task 2 (`Instellingen.doubleIn`, `Stand.isIn`).
- Produces:
  - `NieuwPotjeScherm(voorkeuren:start:)` met `start: (Instellingen) -> Void` (Cricket komt in taak 14 als tweede callback).
  - `Uitslag.startScore: Int = 501`, `Uitslag.doubleIn: Bool = false` (gezet in `Uitslag.van`).
  - `UitslagRij`-titel: 3–4 spelers → "Jan wint · 4 spelers"; rechts de stand in legs/sets "3–1–0–2".
  - Proefstand `-dartsProef vier`: 501, spelers `["Jan", "Bartholomeus", "Klaas", "Mark"]`, een paar beurten gespeeld, Klaas aan de beurt.
  - `StartScherm`: "Nieuw potje" terwijl `model.bezig` → `confirmationDialog` "Er staat nog een potje open" met bericht "(namen) – dat potje stoppen?" en knoppen "Stoppen en beginnen" (destructive, id `stoppenEnBeginnen`) en "Annuleer". Pas daarna opent het venster. (Hergebruik deze dialoog in taak 10 en 14: maak er een `ViewModifier` `OpenPotjeVraag` van in `StartScherm.swift`.)

- [ ] **Step 1:** UI-test `testNieuwPotjeVraagtBijOpenPotje`: start met `-dartsProef twee`, tik `nieuwPotje` → `app.buttons["stoppenEnBeginnen"]` bestaat; tik hem → `app.buttons["start"]` verschijnt.
- [ ] **Step 2:** `NieuwPotjeScherm` volgens de schets in spec §1: sectie "Spel" met segmented 301/501/701 (Cricket volgt in taak 14), "Spelers" segmented 1/2/3/4, namen, "Potje" (legs/sets zoals nu), schakelaar "Double-in" met footer-uitleg, "Wie begint" (segmented bij 2, `Picker` menu bij 3–4). De `uitleg`-tekst noemt de gekozen startscore en, bij double-in, "je begint op een dubbel".
- [ ] **Step 3:** `SpelScherm`: bij 3–4 spelers een `Grid` van 2 kolommen met `SpelerKaart(compact: true)`: naam, stand, rest (minstens 44 pt, `.rounded`, `minimumScaleFactor(0.5)`), gemiddelde; de tip alleen bij `aanBeurt`. Bij `!stand.isIn[i]` staat in de tip-capsule "Nog niet in". Snelknoppen en cijferblok blijven gelijk; zet de kaarten in een vaste hoogte zodat het cijferblok minstens 4 × 48 pt houdt.
- [ ] **Step 4:** `EindeScherm`/`CijferKaart`: 3–4 kolommen; namen `lineLimit(1)` en `minimumScaleFactor(0.7)`. Standtekst "3 – 1 – 0 – 2 in legs".
- [ ] **Step 5:** `scripts/schermen.sh`: `3d-spel-vier` (licht), `3e-spel-vier-donker` (donker), `2b-nieuw` is al `2-nieuw`. Proefstand `vier` in `Proef.spel`.
- [ ] **Step 6:** `bash scripts/ci.sh` → groen. Bekijk `3d-spel-vier.png` en `2-nieuw.png`: niets overlapt, wie gooit is in één blik te zien.
- [ ] **Step 7:** Commit: `301/701, double-in en tot 4 spelers in de app`.

---

## Deel 2 — Meer cijfers

### Task 4: Kern-cijfers

**Files:**
- Modify: `apple/Darts/Kern/Spel.swift` (of nieuw `apple/Darts/Kern/SpelCijfers.swift` als `extension Spel`)
- Test: `apple/DartsTests/SpelCijfersTests.swift` (toevoegen aan `Package.swift`)

**Interfaces:**
- Produces (alle per speler-index):
  - `func eersteNegen(_ s: Int) -> Double` — gemiddelde (×3 per beurt) van de eerste 3 beurten van elke leg; 0 als er geen beurten zijn.
  - `func aantalTussen(_ s: Int, _ bereik: ClosedRange<Int>) -> Int` — `100...139` en `140...179`.
  - `func besteLeg(_ s: Int) -> Int?` — minste pijlen in een door `s` gewonnen leg (som van `pijlen` van zijn beurten in die leg).
  - `func uitgooiKansen(_ s: Int) -> (kansen: Int, benut: Int)` — kans = beurt die begon op een rest met `Uitgooi.kanUitgooien(rest)` en (bij double-in) speler al "in"; benut = beurt met `uit == true`.
  - Hulp: `static func verloop(_ i: Instellingen, _ beurten: [Beurt]) -> [(rest: Int, isIn: Bool, leg: Int)]` — per beurt de toestand vóór de beurt (gebruik dezelfde logica als `bereken`; maak `bereken` er niet langzamer van).

- [ ] **Step 1: Failing tests**:
  - `testEersteNegen`: 1 speler, beurten 100, 60, 140, 180 → eersteNegen = 100.0 (alleen de eerste 3: (100+60+140)/3).
  - `testEersteNegenPerLeg`: twee legs, eerste 3 beurten van elke leg tellen.
  - `testHonderdPlusEnHonderdVeertigPlus`: beurten 100, 139, 140, 179, 180, 99 → `aantalTussen(0, 100...139) == 2`, `(140...179) == 2`.
  - `testBesteLeg`: leg 1 in 9 pijlen (180,180,141 met 3 pijlen), leg 2 in 15 → `besteLeg == 9`; speler zonder gewonnen leg → `nil`.
  - `testBesteLegTeltUitgooiPijlen`: 1 speler, 140, 140, 140 (rest 81), dan 81 uit met `pijlen: 2` → `besteLeg == 11`.
  - `testUitgooiKansen`: 1 speler: 180, 180 (rest 141, kans), 100 (rest 41, kans), 0 (rest 41, kans), 41 uit → `(kansen: 3, benut: 1)`. Rest 169 telt niet als kans.
  - `testUitgooiKansenDoubleIn`: met double-in telt een beurt waarin de speler nog niet "in" was niet.
- [ ] **Step 2:** `swift test` → falen.
- [ ] **Step 3:** Implementeer.
- [ ] **Step 4:** `swift test` → groen.
- [ ] **Step 5:** Commit: `Rekenkern: eerste 9, 100+, 140+, beste leg en uitgooikansen`.

### Task 5: Cijfers bewaren en tonen

**Files:**
- Modify: `apple/Darts/State/Uitslag.swift`, `apple/Darts/Views/Stijl.swift` (`CijferRij.rijen`), `apple/Darts/Views/EindeScherm.swift`, `apple/Darts/Views/UitslagenScherm.swift`
- Test: `apple/DartsTests/UitslagTests.swift` (nieuw, iOS)

**Interfaces:**
- Consumes: Task 4.
- Produces — nieuwe `@Model`-velden op `Uitslag`, alle met standaardwaarde in de declaratie (lichte migratie):
  `eersteNegen: [Double] = []`, `honderdPlus: [Int] = []`, `honderdVeertigPlus: [Int] = []`, `besteLeg: [Int] = []` (0 = geen), `uitgooiKansen: [Int] = []`, `uitgooiBenut: [Int] = []`.
  `CijferRij.rijen(uitslag: Uitslag) -> [CijferRij]` en `CijferRij.rijen(spel: Spel) -> [CijferRij]` (vervangen de huidige `rijen(gemiddeldes:…)`), in deze volgorde: Gemiddelde, Eerste 9, Legs gewonnen, 100+, 140+, 180's, Hoogste beurt, Hoogste uitgooi, Beste leg ("9 pijlen"/"–"), Uitgooi ("3 van 8 (38%)" / "–" als 0 kansen). Ontbreekt een veld (oude uitslag: lege array), dan "–".

- [ ] **Step 1: Failing tests** (`UitslagTests`): `testUitslagBewaartNieuweCijfers` (`Uitslag.van(spel)` heeft de waarden uit Task 4); `testOudeUitslagToontStreepje` (Uitslag met lege arrays → rij "Eerste 9" waarden `["–","–"]`); `testUitgooiTekst` (3 van 8 → "3 van 8 (38%)").
- [ ] **Step 2:** Implementeer; `EindeScherm` en `UitslagDetail` gebruiken de nieuwe `rijen`.
- [ ] **Step 3:** `bash scripts/ci.sh` → groen; bekijk `4-einde.png` en `4b-einde-donker.png`: de kaart past en leest rustig.
- [ ] **Step 4:** Commit: `Meer cijfers op het eindscherm en bij de uitslagen`.

---

## Deel 3 — Statistieken

### Task 6: Statistieken per speler

**Files:**
- Create: `apple/Darts/State/Statistiek.swift`, `apple/Darts/Views/StatistiekenScherm.swift`, `apple/Darts/Views/StartTegels.swift`
- Modify: `apple/Darts/Views/StartScherm.swift`, `apple/Darts/State/Proef.swift` (meer proefuitslagen: ≥ 6 potjes van Jan over meerdere dagen), `scripts/schermen.sh` (`6-statistieken`, `6b-statistieken-donker`), `apple/Darts/Views/StartScherm.swift` (`-dartsScherm statistieken`)
- Test: `apple/DartsTests/StatistiekTests.swift`

**Interfaces:**
- Consumes: Task 5 (`Uitslag`-velden).
- Produces:
  - `struct SpelerStatistiek { naam: String; potjes: Int; gewonnen: Int; gemiddelde: Double; besteGemiddelde: Double; eersteNegen: Double; uitgooiPercentage: Double?; honderdTachtigs: Int; hoogsteUitgooi: Int; besteLeg: Int?; verloop: [(datum: Date, gemiddelde: Double)] }` (laatste 30 X01-potjes, oud → nieuw).
  - `enum Statistiek { static func namen(_ u: [Uitslag]) -> [String]; static func speler(_ naam: String, _ u: [Uitslag]) -> SpelerStatistiek }` — namen vergeleken na `trimmingCharacters(in: .whitespaces).lowercased()`; getoond in de spelling van de nieuwste uitslag; gesorteerd op aantal potjes (meeste eerst). Index `Uitslag.bot` (komt in taak 16; nu nog niet) wordt later uitgesloten — maak `namen`/`speler` zo dat een speler-index overgeslagen kan worden via een `func telt(_ u: Uitslag, _ i: Int) -> Bool` die nu altijd `true` geeft. Gemiddelde over potjes = totaal punten / totaal pijlen ×3 is niet beschikbaar → gebruik het gemiddelde van de potjesgemiddeldes. Alleen `soort == "x01"` (veld komt in taak 14; nu alle).
  - `StartTegels(tegels: [StartTegel])` met `StartTegel(titel:symbool:id:actie:)`: rij van gelijke kaarten (`kaartStijl`, SF Symbol boven, titel eronder, `DrukStijl`). Nu één tegel: Statistieken (`chart.line.uptrend.xyaxis`, id `tegelStatistieken`). Toernooi en Oefenen komen in taak 10 en 12 erbij (volgorde: Toernooi, Oefenen, Statistieken).
  - `StatistiekenScherm`: `Picker` (menu) met namen; kaart "Gemiddelde" met Swift Charts `LineMark` + `PointMark` in accentkleur, `RuleMark` voor het totaalgemiddelde (gestippeld, secundair); minder dan 2 potjes → tekst "Speel nog een potje, dan zie je hier hoe je gemiddelde verloopt."; kaart "Overzicht" met `LabeledContent`-achtige rijen zoals de schets; zonder uitslagen `ContentUnavailableView("Nog geen statistieken", systemImage: "chart.line.uptrend.xyaxis", description: Text("Speel een potje uit, dan staat het hier."))`.

- [ ] **Step 1: Failing tests**: `testNamenHoofdletterOngevoelig` ("Jan", "jan " → één naam "Jan" (nieuwste spelling)); `testSpelerTotalen` (3 potjes, 2 gewonnen, 180's opgeteld, hoogste uitgooi = max, beste leg = min zonder 0); `testVerloopOudNaarNieuw`.
- [ ] **Step 2:** Implementeer `Statistiek` en de schermen.
- [ ] **Step 3:** `bash scripts/ci.sh` → groen; bekijk `6-statistieken.png` (grafiek rustig, geen raster-overdaad) en `1-start.png` (tegel past bij de rest).
- [ ] **Step 4:** Commit: `Statistieken per speler met een grafiek`.

---

## Deel 4 — Stem

### Task 7: Stem die de score omroept

**Files:**
- Create: `apple/Darts/Kern/Omroep.swift`, `apple/Darts/State/Stem.swift`
- Modify: `apple/Darts/State/Voorkeuren.swift` (`stem: Bool`, standaard `true`), `apple/Darts/State/SpelModel.swift`, `apple/Darts/Views/SpelScherm.swift`, `apple/Darts/DartsApp.swift`
- Test: `apple/DartsTests/OmroepTests.swift` (Linux, toevoegen aan `Package.swift`)

**Interfaces:**
- Produces:
  - `enum Omroep { static func naBeurt(_ g: Gebeurtenis, score: Int, naam: String, volgende: (naam: String, rest: Int)?, alleen: Bool) -> String }`
    - `.beurt`: 180 → "Honderdtachtig!", 0 → "Geen score", anders `"\(score)"`. Plus, als `volgende` gegeven is en `Uitgooi.kanUitgooien(rest)`: `" \(naam), je staat op \(rest)."` (bij `alleen`: `" Je staat op \(rest)."`).
    - `.bust`: "Bust" + hetzelfde volgende-deel.
    - `.legGewonnen(i)`: `"\(naam) wint de leg"`; `.setGewonnen`: `"… wint de set"`; `.potjeGewonnen`: `"… wint het potje"`; bij `alleen`: "Uitgegooid!".
  - `@MainActor final class Stem { init(aan: Bool); var aan: Bool; func zeg(_ tekst: String) }` — `AVSpeechSynthesizer`, stem `AVSpeechSynthesisVoice(language: "nl-NL")`, `stopSpeaking(at: .immediate)` vóór elke nieuwe zin; audiosessie `.playback` met `.duckOthers` en `.mixWithOthers`, actief bij `zeg`, gedeactiveerd (`.notifyOthersOnDeactivation`) in `speechSynthesizer(_:didFinish:)`.
  - `SpelModel(opslag:stem:)` met `stem: Stem? = nil`; na elke geslaagde `gooi`/`uitgegooid` roept het `stem?.zeg(Omroep.naBeurt(…))` aan. In proefmodus en tests: `nil`.
  - `SpelScherm` toolbar: knop met `speaker.wave.2.fill` / `speaker.slash.fill`, label "Stem aan"/"Stem uit", id `stem`, zet `Voorkeuren.stem` en `Stem.aan`.

- [ ] **Step 1: Failing tests** (`OmroepTests`): `testHonderdTachtig`, `testGewoneScoreMetRest` (60, volgende Piet op 32 → "60 Piet, je staat op 32."), `testGeenRestBijNietUitTeGooien` (volgende op 169 → alleen "60"), `testBust`, `testLegEnPotje`, `testAlleen`.
- [ ] **Step 2:** `swift test` → falen; implementeer `Omroep`; `swift test` → groen.
- [ ] **Step 3:** Implementeer `Stem`, koppeling en knop.
- [ ] **Step 4:** `bash scripts/ci.sh` → groen; `3-spel-twee.png`: de stemknop staat rustig in de bovenbalk.
- [ ] **Step 5:** Commit: `Stem die de score omroept`.

---

## Deel 5 — Toernooi

### Task 8: Toernooi-kern

**Files:**
- Create: `apple/Darts/Kern/Toernooi.swift`
- Test: `apple/DartsTests/ToernooiTests.swift` (Linux)

**Interfaces:**
- Consumes: `Spel`, `Instellingen` (Task 2), `Spel.gemiddelde`.
- Produces:
  ```swift
  enum NaPoule: String, Codable, CaseIterable, Sendable { case niets, finale, halveFinales }
  enum Fase: String, Codable, Sendable { case poule, halveFinale, finale }
  struct Wedstrijd: Codable, Equatable, Identifiable, Sendable {
      let id: Int; let fase: Fase
      var a: Int?; var b: Int?          // speler-index; nil = nog onbekend (knock-out)
      var spel: Spel?                   // afgelopen potje (met alle beurten), nil = nog te spelen
      var winnaar: Int? { get }         // speler-index uit spel.stand.winnaar
  }
  struct StandRegel: Equatable, Sendable { let speler: Int; let gespeeld: Int; let gewonnen: Int; let legsVoor: Int; let legsTegen: Int; let gemiddelde: Double; var saldo: Int { legsVoor - legsTegen } }
  struct Toernooi: Codable, Equatable, Sendable {
      let id: UUID; let spelers: [String]; let startScore: Int
      let pouleBestOf: Int; let naPoule: NaPoule; let knockoutBestOf: Int
      private(set) var wedstrijden: [Wedstrijd]
      init(id: UUID = UUID(), spelers: [String], startScore: Int, pouleBestOf: Int, naPoule: NaPoule, knockoutBestOf: Int)
      static func standaardNaPoule(_ aantal: Int) -> NaPoule      // 3–4 → .finale, 5–8 → .halveFinales
      static func pouleVolgorde(_ aantal: Int) -> [(Int, Int)]
      var stand: [StandRegel] { get }                               // poule, gesorteerd
      var aantalDoor: Int { get }                                   // niets 0, finale 2, halveFinales 4
      var pouleKlaar: Bool { get }
      var volgende: Wedstrijd? { get }                              // eerste te spelen met bekende spelers
      func instellingen(_ id: Int, beginner: Int) -> Instellingen   // beginner = speler-index (a of b); legsPerSet = (bestOf+1)/2, sets 1
      mutating func verwerk(_ id: Int, _ spel: Spel)                // vastleggen; vult knock-out in zodra mogelijk
      func kanAanpassen(_ id: Int) -> Bool
      mutating func heropen(_ id: Int) -> Spel?                     // zet spel op nil en geeft het terug
      var winnaar: Int? { get }                                     // na de laatste wedstrijd
      var klaar: Bool { get }
  }
  ```
  - In het `Spel` van een wedstrijd zijn de spelers `[spelers[a], spelers[b]]`; `verwerk` vertaalt speler 0/1 terug naar `a`/`b`.
  - `wedstrijden` bij `init`: poule in `pouleVolgorde` (ids 0…), dan knock-out met `a`/`b` = nil: halveFinales → 2× `.halveFinale` + `.finale`; finale → 1× `.finale`.
  - `pouleVolgorde`: alle paren precies één keer; voor `aantal >= 4` speelt niemand twee wedstrijden direct na elkaar; zoek met diepte-eerst + terugzetten, kies bij elke stap het paar waarvan de spelers het langst niet gespeeld hebben (dan laagste index). Deterministisch.
  - **Stand-sortering** (spec §5): op `gewonnen`; gelijke groep → `rangschik(groep)`: tel gewonnen potjes alleen binnen de groep; splitst dat de groep, rangschik elke deelgroep opnieuw (recursief, met alleen hún onderlinge potjes); splitst het niet → op saldo, dan `legsVoor`, dan `gemiddelde`, dan speler-index.
  - Knock-out invullen zodra `pouleKlaar`: halve finales 1–4 en 2–3 (`a` = hoogst geplaatste), finale = winnaars (winnaar van HF1 is `a`); bij `.finale` 1–2.
  - `kanAanpassen`: poulewedstrijd alleen als nog geen knock-outwedstrijd een `spel` heeft; halve finale alleen als de finale nog geen `spel` heeft; finale altijd (tot het toernooi bij de uitslagen staat — dat regelt het model). `heropen` van een poulewedstrijd maakt ingevulde knock-out-spelers weer nil.

- [ ] **Step 1: Failing tests** (`ToernooiTests`; maak een helper `func speel(_ t: inout Toernooi, _ id: Int, winnaar: Int, legs: (Int, Int))` die een `Spel` maakt via `t.instellingen(id, beginner:)` en legs uitgooit met 180,180,141):
  - `testPouleVolgordeAllePaarEenKeer` voor 3…8 spelers (aantal = n(n−1)/2, elk paar 1×).
  - `testPouleVolgordeNooitTweeAchterElkaar` voor 4…8.
  - `testStandOpGewonnen`, `testGelijkOnderlingGaatVoor` (A en B 2 winst, B won van A → B boven A, ook als A beter saldo heeft).
  - `testDrieGelijkCirkelDanSaldo` (A>B, B>C, C>A, allen 2 winst; saldo beslist).
  - `testDrieGelijkMiniCompetitie` (4 spelers, A, B, C elk 2 winst, maar binnen de drie heeft C 2 winst → C eerst, dan A-B onderling).
  - `testHalveFinales1Tegen4En2Tegen3` (6 spelers), `testFinaleTop2` (4 spelers), `testNietsGeenKnockout`.
  - `testFinaleNaHalveFinales` (winnaars komen in de finale, `winnaar` en `klaar` kloppen).
  - `testInstellingenBestOf` (poule best of 3 → `legsPerSet == 2`, `sets == 1`; knock-out best of 5 → 3; beginner wordt 0 of 1 in het `Spel`).
  - `testKanAanpassen` en `testHeropenPouleMaaktKnockoutLeeg`.
  - `testStandaardNaPoule` (3,4 → finale; 5…8 → halveFinales).
  - `testCodableRondgang` (encode → decode → gelijk).
- [ ] **Step 2:** `swift test` → falen. **Step 3:** Implementeer. **Step 4:** `swift test` → groen.
- [ ] **Step 5:** Commit: `Rekenkern: toernooi met poule, stand en knock-out`.

### Task 9: Toernooi bewaren en koppelen aan uitslagen

**Files:**
- Create: `apple/Darts/State/ToernooiModel.swift`, `apple/Darts/State/ToernooiUitslag.swift`
- Modify: `apple/Darts/State/Uitslag.swift` (`toernooiID: UUID? = nil`, `toernooiWedstrijd: Int? = nil`), `apple/Darts/State/SpelModel.swift` (`toernooiWedstrijd`), `apple/Darts/DartsApp.swift` (ModelContainer met `ToernooiUitslag`; `ToernooiModel` in de environment)
- Test: `apple/DartsTests/ToernooiModelTests.swift`

**Interfaces:**
- Consumes: Task 8.
- Produces:
  - `SpelModel.toernooiWedstrijd: Int?` — bewaard onder `darts.lopend.toernooiWedstrijd` (los van de JSON van `Spel`, zodat oude opslag blijft werken); `start(_:toernooiWedstrijd: Int? = nil)`; `zet(nil)` wist het.
  - `@MainActor @Observable final class ToernooiModel { init(opslag: UserDefaults = .standard); private(set) var toernooi: Toernooi?; func begin(_ t: Toernooi); func stop(); func verwerk(_ id: Int, _ spel: Spel); func heropen(_ id: Int) -> Spel? }` — JSON onder `darts.toernooi`.
  - `@Model final class ToernooiUitslag { var id: UUID; var datum: Date; var namen: [String]; var volgorde: [Int] /* eindstand: winnaar, finalist, dan poulestand */; var startScore: Int; static func van(_ t: Toernooi, datum: Date = .now) -> ToernooiUitslag? }`.
  - `Uitslag.van(_ spel: Spel, toernooi: UUID? = nil, wedstrijd: Int? = nil, datum: Date = .now)`.

- [ ] **Step 1: Failing tests**: `testToernooiBewaardEnTeruggeladen`; `testSpelModelToernooiWedstrijdBewaard` (en oude `darts.lopend` zonder dat getal laadt met `nil`); `testToernooiUitslagVolgorde` (6 spelers, finale gespeeld → volgorde begint met winnaar, dan finalist).
- [ ] **Step 2:** Implementeer.
- [ ] **Step 3:** `bash scripts/ci.sh` → groen.
- [ ] **Step 4:** Commit: `Toernooi bewaren en uitslagen eraan koppelen`.

### Task 10: Toernooischermen

**Files:**
- Create: `apple/Darts/Views/NieuwToernooiScherm.swift`, `apple/Darts/Views/ToernooiScherm.swift`, `apple/Darts/Views/ToernooiEindeScherm.swift`
- Modify: `apple/Darts/Views/StartScherm.swift` (kaart "Toernooi verder spelen", tegel Toernooi, `OpenPotjeVraag`), `apple/Darts/Views/SpelScherm.swift` en `EindeScherm.swift` (toernooivariant), `apple/Darts/Views/UitslagenScherm.swift` (toernooiregels, losse toernooipotjes verbergen), `apple/Darts/State/Proef.swift` (+ `toernooi`: 6 spelers, 9 van 15 poulepotjes gespeeld; + `toernooiklaar`), `scripts/schermen.sh` (`7-toernooi-nieuw`, `7b-toernooi`, `7c-toernooi-donker`, `7d-toernooi-einde`), `apple/DartsUITests/DartsUITests.swift`

**Interfaces:**
- Consumes: Task 8, 9, `OpenPotjeVraag` (Task 3), `StartTegels` (Task 6).
- Produces: `-dartsScherm toernooi` opent het toernooischerm; `-dartsScherm toernooinieuw` het venster.

Gedrag (spec §5, alles bindend):
- **Nieuw toernooi** (venster, `Form`): Spelers (3–8 namen; "Speler toevoegen", verwijderen met veeg; namenkiezer zoals Nieuw potje; standaard laatste namen uit `Voorkeuren`), Spel (segmented 301/501/701), Poulepotjes (segmented "Best of 1/3/5/7", standaard 3), Na de poule (`Picker`: "Alleen de poule", "Finale (top 2)", "Halve finales (top 4)" — laatste alleen bij ≥ 5), Finale (`Picker` best of 3/5/7/9/11, standaard poule+2, verborgen bij "Alleen de poule"). Knop "Start" (id `toernooiStart`). Footer legt in één zin uit hoe de avond loopt.
- **Toernooischerm** (`NavigationStack`-bestemming vanaf het beginscherm): kaart "Stand" (`Grid`: plaats, naam, Gesp., Gew., Legs als "+5"/"−1"; een dunne lijn met "door" onder plaats `aantalDoor`); kaart "Volgende potje" met namen groot en één `.borderedProminent` capsule-knop "Start" (id `toernooiVolgende`); sectie "Programma" (gespeeld: vinkje + uitslag "2–1"; open: namen, tikken start dat potje via dezelfde route als "Start"; contextmenu op gespeeld + `kanAanpassen`: "Uitslag aanpassen" met bevestiging); sectie "Knock-out" met namen zodra bekend ("1e poule – 4e poule" daarvoor). Menu (`ellipsis.circle`): "Toernooi stoppen" (destructive, bevestiging).
- **Start van een wedstrijd**: `confirmationDialog` "Wie begint?" met de twee namen → `OpenPotjeVraag` als er een ander potje openstaat → `model.start(t.instellingen(id, beginner:), toernooiWedstrijd: id)` → `SpelScherm` (fullScreenCover).
- **Einde van een toernooipotje** (`EindeScherm` krijgt `toernooi: Bool`): in plaats van Revanche/Klaar één knop "Terug naar het toernooi" (id `terugNaarToernooi`) — bewaart `Uitslag.van(spel, toernooi:, wedstrijd:)`, roept `toernooiModel.verwerk` aan, `model.stop()`. "Laatste beurt terugdraaien" blijft.
- **Uitslag aanpassen**: verwijder de `Uitslag` met dat `toernooiID` + `toernooiWedstrijd`; `heropen` → `model.zet(spel)` met `toernooiWedstrijd`; open het spelscherm (het eindscherm staat dan meteen open; "Laatste beurt terugdraaien" werkt).
- **Toernooi klaar** (`klaar == true` na verwerken): `ToernooiEindeScherm` (sheet): beker, "Jan wint het toernooi!", eindstand, drie cijfers (hoogste gemiddelde in één potje met naam, meeste 180's, hoogste uitgooi), knop "Klaar" → `ToernooiUitslag` invoegen, `toernooiModel.stop()`.
- **Beginscherm**: kaart "Toernooi verder spelen" (onder "Verder spelen") met de volgende wedstrijd als ondertitel; tegel Toernooi (`trophy`, id `tegelToernooi`) opent het toernooi als er een loopt, anders het venster.
- **Uitslagen**: regels voor `ToernooiUitslag` ("Toernooi · Jan wint · 6 spelers", bekertje) gemengd op datum met gewone uitslagen; `Uitslag` met `toernooiID != nil` niet in de lijst; detail van een toernooi toont de eindstand en de potjes (`Uitslag`'s met dat `toernooiID`).

- [ ] **Step 1:** UI-test `testToernooiVierSpelers`: `-dartsProef leeg -dartsLegs 1`; tegel Toernooi → vul 4 namen → Poulepotjes "Best of 1" → `toernooiStart`; zes keer: `toernooiVolgende` → eerste naam bij "Wie begint?" → 180, 0, 180, 0, 141 → `terugNaarToernooi`; dan de finale op dezelfde manier → `app.staticTexts` "… wint het toernooi!" bestaat → "Klaar" → beginscherm toont een toernooiregel.
- [ ] **Step 2:** Implementeer de schermen.
- [ ] **Step 3:** `bash scripts/ci.sh` → groen; bekijk `7*-toernooi*.png` tegen de schets: stand leesbaar, "Volgende potje" springt eruit, niets overlapt bij 6 namen.
- [ ] **Step 4:** Commit: `Toernooi: poule, knock-out en eindstand`.

---

## Deel 6 — Oefenspellen

### Task 11: Oefen-kernen

**Files:**
- Create: `apple/Darts/Kern/Oefenen.swift`, `apple/Darts/Kern/Toeval.swift`
- Test: `apple/DartsTests/OefenenTests.swift` (Linux)

**Interfaces:**
- Produces:
  ```swift
  struct VasteToeval: RandomNumberGenerator, Codable, Sendable { init(zaad: UInt64) }   // SplitMix64
  enum OefenSoort: String, Codable, CaseIterable, Identifiable, Sendable {
      case bobs27, rondDeKlok, uitgooi, shanghai, halveIt
      var naam: String     // "Bob's 27", "Rond de klok", "Uitgooi-training", "Shanghai", "Halve It"
      var uitleg: String   // twee zinnen, uit de tabel in spec §6
      var hogerIsBeter: Bool  // rondDeKlok: false (minder pijlen is beter), rest true
  }
  protocol Oefening: Codable, Equatable, Sendable {
      var klaar: Bool { get }; var score: Int { get }
      var doelTekst: String { get }      // "D16", "Bull", "20", "Een dubbel", "81"
      var voortgang: String { get }      // "Ronde 5 van 21", "Opgave 3 van 10"
      mutating func ongedaan()
  }
  struct Bobs27: Oefening { init(); mutating func ronde(raak: Int) }              // raak 0...3
  struct RondDeKlok: Oefening { init(); mutating func pijl(raak: Bool) }          // score = aantal pijlen
  enum UitgooiBereik: String, Codable, CaseIterable, Sendable { case laag, midden, hoog; var bereik: ClosedRange<Int> } // 2...40, 41...100, 101...170
  struct UitgooiTraining: Oefening { init(bereik: UitgooiBereik, zaad: UInt64); let opgaven: [Int]; mutating func opgave(gelukt: Bool) }
  struct Shanghai: Oefening { init(); mutating func pijl(_ keer: Int); var shanghais: Int { get } }  // keer 0...3
  struct HalveIt: Oefening { init(); static let doelen: [String]; mutating func ronde(punten: Int) throws }  // Invoerfout.onmogelijk bij te veel
  ```
  - **Bob's 27**: score 27; ronde r (1…20) doel D r, waarde 2r; ronde 21 Bull, waarde 50. Raak k → +k·waarde; k = 0 → −waarde. Klaar na ronde 21 of zodra score ≤ 0.
  - **Rond de klok**: doelen 1…20 dan Bull (`doelTekst` "Bull"); klaar na raak op Bull.
  - **Uitgooi-training**: 10 opgaven, uniek, uit het bereik met `Uitgooi.kanUitgooien`, getrokken met `VasteToeval(zaad:)`; `doelTekst` = de rest; score = aantal gelukt.
  - **Shanghai**: rondes 1…7, 3 pijlen per ronde, punten = r·keer; enkel+dubbel+treble in één ronde → +100 en `shanghais += 1`; het spel gaat door.
  - **Halve It**: start 40; doelen `["20", "16", "Een dubbel", "17", "Een treble", "18", "Bull"]`; `punten > 0` → erbij; `0` → `score / 2` (naar beneden). Maximum per doel: 20→180, 16→144, dubbel→120, 17→153, treble→180, 18→162, Bull→150; voor een getal-doel moet `punten` een veelvoud van dat getal zijn; Bull: veelvoud van 25. Anders `throw Invoerfout.onmogelijk`.
  - Alle `ongedaan()` halen de laatste invoer weg (ook na `klaar`).

- [ ] **Step 1: Failing tests**: per spel minstens: normaal verloop tot klaar met de juiste score (Bob's 27: alle rondes 1× raak → 27 + Σ2r + 50 = 497; meteen 3× mis vanaf 27: −2, −4, −6, −8, −10 → klaar zodra ≤ 0, na ronde 5 (27−2−4−6−8−10 = −3)); Rond de klok 21 rakers → score 21, met missers meer; Uitgooi-training: opgaven uniek, in bereik, uitgooibaar, zelfde zaad → zelfde opgaven; Shanghai: 1,2,3 in ronde 1 → 6 + 100, `shanghais == 1`; Halve It: 0 in ronde 1 → 20; 61 op doel 20 → gooit; ongedaan herstelt overal; `VasteToeval` zelfde zaad → zelfde reeks.
- [ ] **Step 2:** `swift test` → falen. **Step 3:** Implementeer. **Step 4:** `swift test` → groen.
- [ ] **Step 5:** Commit: `Rekenkern: vijf oefenspellen`.

### Task 12: Oefenschermen en records

**Files:**
- Create: `apple/Darts/State/OefenUitslag.swift`, `apple/Darts/Views/OefenenScherm.swift`, `apple/Darts/Views/OefenSpelScherm.swift`
- Modify: `apple/Darts/DartsApp.swift` (ModelContainer + `OefenUitslag`), `apple/Darts/Views/StartScherm.swift` (tegel Oefenen, `target`, id `tegelOefenen`), `apple/Darts/State/Statistiek.swift` + `StatistiekenScherm.swift` (kaart "Oefenen"), `apple/Darts/State/Proef.swift`, `scripts/schermen.sh` (`8-oefenen`, `8b-bobs27`, `8c-shanghai-donker`, `8d-halveit`)
- Test: `apple/DartsTests/OefenUitslagTests.swift`

**Interfaces:**
- Consumes: Task 11, `Stem` (Task 7), `Cijferblok` (bestaand).
- Produces:
  - `@Model final class OefenUitslag { var datum: Date; var naam: String; var soort: String /* OefenSoort.rawValue */; var score: Int }`; `static func beste(_ soort: OefenSoort, naam: String, in: [OefenUitslag]) -> Int?` (houdt rekening met `hogerIsBeter`).
  - `Statistiek.oefenen(_ naam: String, _ u: [OefenUitslag]) -> [(soort: OefenSoort, beste: Int, aantal: Int)]`.
- **OefenenScherm**: lijst met per spel een kaart: naam, uitleg (2 regels, secundair), rechts "beste 412" voor de gekozen naam; bovenaan "Wie oefent?" (`Picker` menu met laatste namen, standaard de laatste). Uitgooi-training vraagt bij start het bereik (confirmationDialog "Welke uitgooien?" met "2 – 40", "41 – 100", "101 – 170").
- **OefenSpelScherm** (fullScreenCover, scherm blijft aan): bovenin een kaart met `doelTekst` groot (zelfde maat als de rest bij X01), `voortgang` en score; invoer per spel: Bob's 27 vier knoppen "0×", "1×", "2×", "3×" raak; Rond de klok "Mis" en "Raak" (Raak prominent); Uitgooi-training de route als tip + "Niet uit" en "Uitgegooid"; Shanghai "Mis", "Enkel", "Dubbel", "Treble"; Halve It het bestaande `Cijferblok` (OK = 0 als leeg, met fout-trilling bij `onmogelijk`). Knoppen minstens 64 pt hoog, gelijk verdeeld in de onderste helft. Toolbar: Stop (bevestiging "Oefening stoppen? Hij wordt niet bewaard."), Ongedaan maken.
  - Klaar → sheet met score, "Beste: …", "Nieuw record!" (+ `sensoryFeedback(.success)` en `Stem.zeg("Nieuw record!")`) → "Nog een keer" / "Klaar"; bewaart `OefenUitslag` bij verschijnen van de sheet.
  - `-dartsScherm oefenen` / `-dartsScherm oefen-bobs27` / `oefen-shanghai` / `oefen-halveit` openen de schermen (proef met een paar rondes gespeeld).

- [ ] **Step 1: Failing tests**: `testBesteHogerIsBeter`, `testBesteRondDeKlokMinder`, `testStatistiekOefenen`.
- [ ] **Step 2:** Implementeer.
- [ ] **Step 3:** `bash scripts/ci.sh` → groen; bekijk `8*.png`: doel groot en duidelijk, knoppen groot en gelijk.
- [ ] **Step 4:** Commit: `Oefenspellen met records`.

---

## Deel 7 — Cricket

### Task 13: Cricket-kern

**Files:**
- Create: `apple/Darts/Kern/Cricket.swift`
- Test: `apple/DartsTests/CricketTests.swift` (Linux)

**Interfaces:**
- Produces:
  ```swift
  struct CricketInstellingen: Codable, Equatable, Sendable { var spelers: [String]; var legs: Int = 1; var beginner: Int = 0 }   // 2…4 spelers, legs 1…5
  struct CricketPijl: Codable, Equatable, Sendable { let speler: Int; let doel: Int?; let keer: Int }  // doel 15…20 of 25, nil = mis
  struct CricketStand: Equatable, Sendable {
      var marks: [[Int: Int]]   // per speler: doel → 0…3
      var punten: [Int]; var legs: [Int]
      var aanBeurt: Int; var pijlInBeurt: Int   // 0…2
      var legNummer: Int; var winnaar: Int?
      var laatsteBeurt: [CricketPijl]            // pijlen van de lopende beurt
  }
  struct CricketSpel: Codable, Equatable, Sendable {
      static let doelen = [20, 19, 18, 17, 16, 15, 25]
      let instellingen: CricketInstellingen; private(set) var pijlen: [CricketPijl]
      init(_ i: CricketInstellingen)
      var stand: CricketStand { get }
      @discardableResult mutating func gooi(doel: Int?, keer: Int) throws -> Gebeurtenis  // .beurt / .legGewonnen / .potjeGewonnen; bull met keer 3 → Invoerfout.onmogelijk; na winst → .potjeIsKlaar
      mutating func ongedaan()
      func marksPerRonde(_ s: Int) -> Double   // alle raak-marks op 15–20/bull (ook scorende) / (pijlen / 3)
  }
  ```
  - Regels spec §7. Extra marks boven 3 scoren `extra × doel` (bull 25) als minstens één andere speler dat doel nog niet dicht heeft. Leg gewonnen zodra een speler alles dicht heeft en `punten >= max(anderen)` (meteen, ook midden in een beurt). Volgende leg: marks/punten op 0, beginner schuift één op. Beurt wisselt na 3 pijlen.

- [ ] **Step 1: Failing tests**: `testDrieMarksSluiten`, `testScorenAlleenAlsAnderOpen`, `testGeenPuntenAlsIedereenDicht`, `testBullGeenTreble`, `testWinstMetGelijkePunten`, `testGeenWinstMetMinderPunten`, `testBeurtWisseltNaDriePijlen`, `testOngedaanPerPijlOverBeurtgrens`, `testVolgendeLegAndereBeginner`, `testMarksPerRonde`, `testCodable`.
- [ ] **Step 2–4:** falen → implementeren → groen.
- [ ] **Step 5:** Commit: `Rekenkern: Cricket`.

### Task 14: Cricket in de app

**Files:**
- Create: `apple/Darts/State/CricketModel.swift`, `apple/Darts/Views/CricketScherm.swift`, `apple/Darts/Views/CricketEindeScherm.swift`
- Modify: `apple/Darts/Views/NieuwPotjeScherm.swift` (Cricket in de spel-keuze; dan 2–4 spelers, alleen legs, geen double-in/sets), `apple/Darts/Views/StartScherm.swift` (verder-kaart en `OpenPotjeVraag` houden rekening met Cricket), `apple/Darts/State/Uitslag.swift` (`soort: String = "x01"`, `marksPerRonde: [Double] = []`, `static func van(_ c: CricketSpel, datum: Date = .now) -> Uitslag?`), `apple/Darts/State/Statistiek.swift` (X01-cijfers alleen `soort == "x01"`; regel "Cricket: potjes, gewonnen, beste marks per ronde"), `apple/Darts/Views/UitslagenScherm.swift` (detail en rij voor Cricket: "Cricket · 2–1"), `apple/Darts/DartsApp.swift`, `apple/Darts/State/Proef.swift` (+ `cricket`), `scripts/schermen.sh` (`9-cricket`, `9b-cricket-donker`, `9c-cricket-vier`), UI-test
- Test: `apple/DartsTests/CricketModelTests.swift`

**Interfaces:**
- Consumes: Task 13, `Stem`, `OpenPotjeVraag`.
- Produces: `@MainActor @Observable final class CricketModel { init(opslag:stem:); private(set) var spel: CricketSpel?; var keer: Int /* 1…3, terug naar 1 na elke pijl */; func start(_:); func gooi(_ doel: Int?); func ongedaan(); func stop(); var bezig: Bool }` — JSON onder `darts.cricket`. `NieuwPotjeScherm(voorkeuren:start:startCricket:)`.
- **CricketScherm** (spec §7): bovenaan per speler een kolomkop (naam, punten groot, stipje/accentrand bij wie gooit, legs); daaronder een `Grid` met rijen 20…15, Bull en per speler het teken: 0 → leeg, 1 → "/", 2 → "✕", 3 → "⊗" (dicht: rij-label doorgestreept/gedimd als iedereen dicht heeft); onderaan segmented "Enkel / Dubbel / Treble" (Treble uit bij Bull) en een raster van grote knoppen 20, 19, 18, 17, 16, 15, Bull, Mis (minstens 56 pt hoog); "Pijl 2 van 3" en de pijlen van deze beurt ("T20 · 19") in een regel. Toolbar Stop/Ongedaan maken/Stem zoals bij X01. Legmelding met glas zoals bij X01. De stem zegt alleen "Jan wint de leg" / "Jan wint het potje".

- [ ] **Step 1: Failing tests** (`CricketModelTests`): `testKeerTerugNaarEnkel`, `testBewaardEnTeruggeladen`, `testUitslagCricket` (soort "cricket", marksPerRonde gevuld).
- [ ] **Step 2:** UI-test `testCricketKort`: Nieuw potje → Cricket → 2 spelers, 1 leg → speler 1 gooit Treble 20 ×… tot alles dicht (gebruik Treble op 20…15 en Dubbel+Enkel Bull; speler 2 drie keer Mis per beurt) → winnaar in beeld.
- [ ] **Step 3:** Implementeer.
- [ ] **Step 4:** `bash scripts/ci.sh` → groen; bekijk `9*.png`: bord in één blik leesbaar, knoppen groot.
- [ ] **Step 5:** Commit: `Cricket`.

---

## Deel 8 — Dartbot

### Task 15: Dartbot-kern

**Files:**
- Create: `apple/Darts/Kern/Dartbot.swift`
- Test: `apple/DartsTests/DartbotTests.swift` (Linux)

**Interfaces:**
- Consumes: `Uitgooi`, `VasteToeval` (Task 11).
- Produces:
  ```swift
  struct BotBeurt: Equatable, Sendable { let pijlen: [String]; let score: Int; let uit: Bool; let bust: Bool }  // pijlen als "T20", "5", "D16", "Bull", "25", "0"
  struct Dartbot: Sendable {
      let niveau: Int   // 1…10
      static func verwachtGemiddelde(_ niveau: Int) -> Int   // round(20 + (niveau − 1) · 80 / 9): 1→20, 5→56, 10→100
      func beurt(rest: Int, rng: inout some RandomNumberGenerator) -> BotBeurt
  }
  ```
  - Per pijl een doel: rest > 170 of geen route → T20 (bij rest ≤ 60 zonder route: een enkel die een even rest ≤ 40 overlaat); met `Uitgooi.route(rest)` → de eerste pijl van die route (opnieuw per pijl op de nieuwe rest).
  - Raak met kans afhankelijk van niveau en soort doel (treble/dubbel/bull lager dan enkel); mis → de enkel van hetzelfde getal of een buurgetal op het bord (volgorde 20, 1, 18, 4, 13, 6, 10, 15, 2, 17, 3, 19, 7, 16, 8, 11, 14, 9, 12, 5), dubbel mis → ook "0" (buiten het bord). Stem de kansen af met een tabel per niveau zodat de test hieronder slaagt.
  - Stopt na uitgooien (laatste pijl dubbel/Bull, rest 0) of bust (rest < 0, rest 1, of 0 zonder dubbel): `bust == true`, `score` = 0.

- [ ] **Step 1: Failing tests**: `testVerwachtGemiddelde` (1→20, 5→56, 10→100); `testGemiddeldePerNiveau` — voor niveau 1, 3, 5, 7, 10: 300 legs met `VasteToeval(zaad: 42)` van 501, gemiddelde (punten/pijlen×3) binnen ±5 van `verwachtGemiddelde`; `testUitgooiAlleenOpDubbel` (alle `uit`-beurten eindigen op "D…" of "Bull"); `testNooitMeerDanDriePijlen`; `testBustLaatRestStaan` (rest 2, alle pijlen gemist tot boven → `bust` of 0).
- [ ] **Step 2–4:** falen → implementeren/afstemmen → groen (`swift test` moet < 30 s blijven).
- [ ] **Step 5:** Commit: `Rekenkern: dartbot`.

### Task 16: Dartbot in de app

**Files:**
- Modify: `apple/Darts/Views/NieuwPotjeScherm.swift` (bij 1 speler en X01: "Tegenstander" Niemand/Dartbot + niveau-stepper "Niveau 5 · gem. ±56"; double-in uit en verborgen bij Dartbot — *keuze Claude, vastgelegd in deze plan*), `apple/Darts/State/Voorkeuren.swift` (`dartbotNiveau`, standaard 5), `apple/Darts/State/SpelModel.swift`, `apple/Darts/Views/SpelScherm.swift`, `apple/Darts/State/Uitslag.swift` (`bot: Int? = nil`), `apple/Darts/State/Statistiek.swift` (`telt` sluit `bot` uit), `apple/Darts/State/Proef.swift` (+ `bot`), `scripts/schermen.sh` (`3f-spel-bot`)
- Test: `apple/DartsTests/SpelModelTests.swift`

**Interfaces:**
- Consumes: Task 15, `Spel.gooiBust` (Task 2), `Instellingen.dartbot`.
- Produces:
  - `SpelModel.botDenkt: Bool`, `SpelModel.botPijlen: [String]?` (laatste botbeurt, ± 2 s in beeld), `SpelModel.wachtijd: Duration = .milliseconds(1500)` (tests zetten `.zero`).
  - Na elke beurt van de mens (en bij start als de bot begint): als `aanBeurt == 1` en `dartbot != nil` → `botDenkt = true`, na `wachtijd` `Dartbot(niveau:).beurt(rest:rng:)` → `spel.gooiBust()` of `spel.gooi(score, pijlen: pijlen.count)`; stem en melding zoals bij een mens. Invoer is uitgeschakeld zolang `botDenkt`.
  - `ongedaan()` met bot: haal beurten weg tot de laatste beurt van de mens weg is (dus bot-beurt + jouw beurt); annuleert een lopende bot-taak.
  - Spelernaam van de bot: "Dartbot".
  - `SpelScherm`: op de kaart van de bot onder de rest "T20 · 20 · 5" (de pijlen van zijn laatste beurt) en een `ProgressView` met "Dartbot gooit…" zolang `botDenkt`.

- [ ] **Step 1: Failing tests**: `testBotGooitNaMens` (wachtijd 0: na jouw beurt heeft de bot gegooid, `aanBeurt == 0`); `testOngedaanHaaltBeideWeg`; `testBotBegint`; `testUitslagMetBotTeltNiet` (Statistiek kent "Dartbot" niet, jij wel).
- [ ] **Step 2:** Implementeer.
- [ ] **Step 3:** `bash scripts/ci.sh` → groen; bekijk `3f-spel-bot.png`.
- [ ] **Step 4:** Commit: `Dartbot als tegenstander`.

---

### Task 17: Afronding

**Files:**
- Modify: `CLAUDE.md` (tabel "Opbouw": nieuwe bestanden in één regel elk; proefstanden en `-dartsScherm`-waarden), `docs/superpowers/specs/2026-12-11-darts-design.md` niet aanpassen.

- [ ] **Step 1:** CLAUDE.md bijwerken.
- [ ] **Step 2:** `swift test` → groen; `python3 tools/liquid-glass/check_glass.py apple --target 26.0 --strict` → schoon; `bash scripts/ci.sh` → groen.
- [ ] **Step 3:** Commit en push: `CLAUDE.md bijgewerkt voor de uitbreidingen`.
