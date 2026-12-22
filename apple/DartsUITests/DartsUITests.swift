import XCTest

/// Gedeelde opzet en hulpjes. De tests staan in twee klassen, zodat ze bij GitHub op twee simulators tegelijk lopen.
class UITestBasis: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    func toets(_ app: XCUIApplication, _ score: String) {
        for c in score { app.buttons["toets\(c)"].tap() }
        app.buttons["toetsOK"].tap()
    }
}

/// X01, uitslagen en statistieken.
final class DartsUITests: UITestBasis {

    /// Een heel potje: nieuw potje (2 spelers, 1 leg), 180-180-141 uit, winnaar in beeld, klaar → uitslag op het beginscherm.
    @MainActor
    func testHeelPotje() {
        let app = XCUIApplication()
        app.launchArguments = ["-dartsProef", "leeg", "-dartsLegs", "1"]
        app.launch()

        app.buttons["nieuwPotje"].tap()
        XCTAssertTrue(app.buttons["start"].waitForExistence(timeout: 5))
        app.buttons["start"].tap()

        XCTAssertTrue(app.buttons["toetsOK"].waitForExistence(timeout: 5))
        toets(app, "180")
        app.buttons["toetsOK"].tap() // Speler 2 gooit 0
        toets(app, "180")
        app.buttons["toetsOK"].tap()
        toets(app, "141")

        let winnaar = app.staticTexts["winnaar"]
        XCTAssertTrue(winnaar.waitForExistence(timeout: 5))
        XCTAssertEqual(winnaar.label, "Speler 1 wint!")

        app.buttons["klaar"].tap()
        XCTAssertTrue(app.buttons["nieuwPotje"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Laatste uitslagen"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["verderSpelen"].exists)
    }

    @MainActor
    func testUitslagVerwijderenMetBevestiging() {
        let app = XCUIApplication()
        app.launchArguments = ["-dartsProef", "twee"]
        app.launch()
        let eerste = app.descendants(matching: .any)["laatsteUitslag0"].firstMatch
        XCTAssertTrue(eerste.waitForExistence(timeout: 8))
        eerste.tap()
        let prullenbak = app.buttons["verwijderUitslag"].firstMatch
        XCTAssertTrue(prullenbak.waitForExistence(timeout: 5))
        prullenbak.tap()
        let vraag = app.alerts.firstMatch
        XCTAssertTrue(vraag.waitForExistence(timeout: 5))
        vraag.buttons["Annuleer"].tap()
        XCTAssertTrue(vraag.waitForNonExistence(timeout: 5))
        prullenbak.tap()
        XCTAssertTrue(vraag.waitForExistence(timeout: 5))
        vraag.buttons["Verwijderen"].tap()
        XCTAssertTrue(app.buttons["nieuwPotje"].waitForExistence(timeout: 5))
        XCTAssertFalse(prullenbak.exists)
        XCTAssertTrue(app.buttons["verderSpelen"].exists)
    }

    @MainActor
    func testGegevensScherm() {
        let app = XCUIApplication()
        app.launchArguments = ["-dartsProef", "leeg", "-dartsScherm", "gegevens"]
        app.launch()
        XCTAssertTrue(app.switches["icloudSchakelaar"].waitForExistence(timeout: 8))
        XCTAssertTrue(app.buttons["exportKnop"].exists)
        XCTAssertTrue(app.buttons["importKnop"].exists)
    }

    @MainActor
    func testOverScherm() {
        let app = XCUIApplication()
        app.launchArguments = ["-dartsProef", "leeg"]
        app.launch()
        let over = app.buttons["overKnop"]
        XCTAssertTrue(over.waitForExistence(timeout: 8))
        over.tap()
        XCTAssertTrue(app.staticTexts["versie"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.descendants(matching: .any)["contactLink"].exists)
        app.buttons["privacyKnop"].tap()
        XCTAssertTrue(app.staticTexts["In het kort"].waitForExistence(timeout: 5))
    }

    @MainActor
    func testDeelUitslagOpEindscherm() {
        let app = XCUIApplication()
        app.launchArguments = ["-dartsProef", "einde", "-dartsScherm", "spel"]
        app.launch()
        let deel = app.buttons["deelUitslag"].firstMatch
        XCTAssertTrue(deel.waitForExistence(timeout: 10))
        // Tot het plaatje klaar is staat er een uitgeschakelde knop.
        XCTAssertTrue(deel.wait(for: \.isEnabled, toEqual: true, timeout: 10))
        deel.tap()
        let lijst = app.otherElements["ActivityListView"]
        let balk = app.navigationBars["UIActivityContentView"]
        let verschenen = lijst.waitForExistence(timeout: 8) || balk.waitForExistence(timeout: 2)
        XCTAssertTrue(verschenen, "het deelvenster opent")
        // Sluiten laten we aan het systeem: hoe het deelvenster dichtgaat verschilt per iOS-versie en is in de test niet betrouwbaar.
    }

    @MainActor
    func testNogEenKeerStartHetVolgendePotje() {
        let app = XCUIApplication()
        app.launchArguments = ["-dartsProef", "opnieuw"]
        app.launch()
        let kaart = app.buttons["nogEenKeerStart"]
        XCTAssertTrue(kaart.waitForExistence(timeout: 10))
        kaart.tap()
        XCTAssertTrue(app.buttons["kiesInvoer"].waitForExistence(timeout: 10))
        // De vorige keer begon Jan; nu begint Piet.
        let piet = app.descendants(matching: .any)["kaart1"].firstMatch
        XCTAssertTrue(piet.waitForExistence(timeout: 5))
        XCTAssertTrue(piet.isSelected)
    }

    @MainActor
    func testAlleenBijFinishPastAdviesAan() {
        let app = XCUIApplication()
        app.launchArguments = ["-dartsProef", "twee", "-dartsScherm", "spel"]
        app.launch()
        let menu = app.buttons["kiesInvoer"].firstMatch
        XCTAssertTrue(menu.waitForExistence(timeout: 8))
        menu.tap()
        let keuze = app.buttons["Alleen bij finish"].firstMatch
        XCTAssertTrue(keuze.waitForExistence(timeout: 5))
        keuze.tap()
        let treble = app.buttons["pijlKeer-Treble"]
        XCTAssertTrue(treble.waitForExistence(timeout: 5))
        let piet = app.descendants(matching: .any)["kaart1"].firstMatch
        for (totaal, tip) in [(60, "T20, D20"), (120, "D20")] {
            treble.tap()
            app.buttons["pijl-20"].tap()
            XCTAssertTrue(app.staticTexts["pijlTotaal"].wait(for: \.label, toEqual: "Totaal \(totaal)", timeout: 5))
            XCTAssertTrue(piet.label.contains("Uitgooi: \(tip)"), piet.label)
        }
        app.buttons["pijlKeer-Dubbel"].tap()
        app.buttons["pijl-20"].tap()
        XCTAssertTrue(app.buttons["toetsOK"].waitForExistence(timeout: 5))
    }

    @MainActor
    func testVoorbeeldEnSnelknoppen() {
        let app = XCUIApplication()
        app.launchArguments = ["-dartsProef", "twee", "-dartsScherm", "spel"]
        app.launch()
        XCTAssertTrue(app.buttons["toetsOK"].waitForExistence(timeout: 5))
        for score in [26, 41, 45, 60, 81, 85, 100, 140, 180] {
            XCTAssertTrue(app.buttons["snel\(score)"].isHittable)
        }
        app.buttons["toets6"].tap()
        app.buttons["toets0"].tap()
        XCTAssertTrue(app.staticTexts["Van 160 naar 100"].waitForExistence(timeout: 3))
        app.buttons["toetsOK"].tap()
        XCTAssertTrue(app.staticTexts["Jan gooit"].waitForExistence(timeout: 3))
        app.buttons["ongedaan"].tap()
        XCTAssertTrue(app.staticTexts["Piet gooit"].waitForExistence(timeout: 3))
    }

    @MainActor
    func testStatistiekenPotjeAantikken() {
        let app = XCUIApplication()
        app.launchArguments = ["-dartsProef", "twee", "-dartsScherm", "statistieken"]
        app.launch()
        let grafiek = app.descendants(matching: .any)["statistiekGrafiek"].firstMatch
        XCTAssertTrue(grafiek.waitForExistence(timeout: 5))
        grafiek.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        XCTAssertTrue(app.descendants(matching: .any)["gekozenPotje"].firstMatch.waitForExistence(timeout: 3))
    }

    @MainActor
    func testPerPijlEnTerugNaarTotaal() {
        let app = XCUIApplication()
        app.launchArguments = ["-dartsProef", "twee", "-dartsScherm", "spel"]
        app.launch()
        let menu = app.buttons["kiesInvoer"].firstMatch
        XCTAssertTrue(menu.waitForExistence(timeout: 8))
        menu.tap()
        let perPijl = app.buttons["Per pijl"].firstMatch
        XCTAssertTrue(perPijl.waitForExistence(timeout: 5))
        perPijl.tap()
        let treble = app.buttons["pijlKeer-Treble"]
        XCTAssertTrue(treble.waitForExistence(timeout: 5))
        treble.tap()
        app.buttons["pijl-20"].tap()
        app.buttons["pijl-5"].tap()
        let totaal = app.staticTexts["pijlTotaal"]
        XCTAssertTrue(totaal.wait(for: \.label, toEqual: "Totaal 65", timeout: 5))
        app.buttons["pijl-20"].tap()
        XCTAssertTrue(totaal.wait(for: \.label, toEqual: "Totaal 0", timeout: 5))
        let piet = app.descendants(matching: .any)["kaart1"].firstMatch
        XCTAssertTrue(piet.label.contains("75"), piet.label)
        XCTAssertTrue(piet.label.contains("vorige 85"), piet.label)
        app.buttons["ongedaan"].tap()
        XCTAssertTrue(totaal.wait(for: \.label, toEqual: "Totaal 65", timeout: 5))
        app.buttons["pijl-0"].tap()
        XCTAssertTrue(totaal.wait(for: \.label, toEqual: "Totaal 0", timeout: 5))
        menu.tap()
        let totaalKeuze = app.buttons["Totaal"].firstMatch
        XCTAssertTrue(totaalKeuze.waitForExistence(timeout: 5))
        totaalKeuze.tap()
        XCTAssertTrue(app.buttons["toetsOK"].waitForExistence(timeout: 5))
    }

    /// Onmogelijke score wordt geweigerd; ongedaan maken zet de score terug.
    @MainActor
    func testFoutEnOngedaan() {
        let app = XCUIApplication()
        app.launchArguments = ["-dartsProef", "twee", "-dartsScherm", "spel"]
        app.launch()

        XCTAssertTrue(app.buttons["toetsOK"].waitForExistence(timeout: 5))
        toets(app, "179")
        XCTAssertEqual(app.staticTexts["invoer"].label, "179")
        for _ in 0..<3 { app.buttons["toetsWis"].tap() }
        toets(app, "60")
        XCTAssertTrue(app.staticTexts["Jan gooit"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts["invoer"].label, "0")
        app.buttons["ongedaan"].tap()
        XCTAssertTrue(app.buttons["toetsOK"].exists)
    }

    /// Twee keer dezelfde naam: Start doet niet mee.
    @MainActor
    func testGelijkeNamenZettenStartUit() {
        let app = XCUIApplication()
        app.launchArguments = ["-dartsProef", "leeg"]
        app.launch()

        app.buttons["nieuwPotje"].tap()
        let tweede = app.textFields["naam1"]
        XCTAssertTrue(tweede.waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["start"].isEnabled)
        // Drie keer tikken kiest de hele naam; typen vervangt hem.
        tweede.tap()
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 5))
        tweede.tap(withNumberOfTaps: 3, numberOfTouches: 1)
        tweede.typeText("speler 1")
        XCTAssertEqual((tweede.value as? String)?.lowercased(), "speler 1")
        let uit = XCTNSPredicateExpectation(predicate: NSPredicate(format: "isEnabled == false"),
                                            object: app.buttons["start"])
        XCTAssertEqual(XCTWaiter().wait(for: [uit], timeout: 5), .completed)
    }

    /// Bij een open potje vraagt "Nieuw potje" eerst of dat potje gestopt mag worden.
    @MainActor
    func testNieuwPotjeVraagtBijOpenPotje() {
        let app = XCUIApplication()
        app.launchArguments = ["-dartsProef", "twee"]
        app.launch()

        app.buttons["nieuwPotje"].tap()
        let stoppen = app.buttons["stoppenEnBeginnen"].firstMatch
        XCTAssertTrue(stoppen.waitForExistence(timeout: 5))
        stoppen.tap()
        XCTAssertTrue(app.buttons["start"].waitForExistence(timeout: 5))
        // Annuleer in het venster: het oude potje is er nog.
        app.buttons["annuleerNieuw"].tap()
        XCTAssertTrue(app.buttons["verderSpelen"].waitForExistence(timeout: 5))
    }

}

/// Toernooi, oefenen, Cricket, Dartbot en Killer.
final class SpelsoortUITests: UITestBasis {
    // MARK: Toernooi

    /// Typt een naam in een leeg tekstveld van het venster "Nieuw toernooi".
    private func vulNaam(_ app: XCUIApplication, _ i: Int, _ naam: String) {
        let veld = app.textFields["toernooiNaam\(i)"].firstMatch
        XCTAssertTrue(veld.waitForExistence(timeout: 5))
        veld.tap()
        veld.typeText(naam + "\n")
    }

    /// Eén leg waarin de eerste gooier wint: 180, 0, 180, 0, 141.
    private func speelLeg(_ app: XCUIApplication) {
        XCTAssertTrue(app.buttons["toetsOK"].waitForExistence(timeout: 5))
        toets(app, "180")
        app.buttons["toetsOK"].tap()
        toets(app, "180")
        app.buttons["toetsOK"].tap()
        toets(app, "141")
    }

    /// Start het volgende potje (eerste naam begint), speelt `legs` legs en gaat terug naar het toernooi.
    private func speelToernooiPotje(_ app: XCUIApplication, legs: Int) {
        let volgende = app.buttons["toernooiVolgende"].firstMatch
        XCTAssertTrue(volgende.waitForExistence(timeout: 10))
        volgende.tap()
        let wie = app.buttons["toernooiBeginner0"].firstMatch
        XCTAssertTrue(wie.waitForExistence(timeout: 5))
        wie.tap()
        for leg in 0..<legs {
            speelLeg(app)
            if leg < legs - 1 { XCTAssertTrue(app.buttons["toetsOK"].waitForExistence(timeout: 5)) }
        }
        let terug = app.buttons["terugNaarToernooi"].firstMatch
        XCTAssertTrue(terug.waitForExistence(timeout: 20))
        terug.tap()
    }

    /// Kiest "Best of 1" voor de poule en controleert dat de keuze echt vastligt (anders duurt elk potje 2 legs).
    private func kiesPouleBestOf1(_ app: XCUIApplication) {
        // Wacht tot het toetsenbord weg is; een tik terwijl het wegglijdt wordt nogal eens gemist.
        let weg = NSPredicate(format: "count == 0")
        let wacht = XCTNSPredicateExpectation(predicate: weg, object: app.keyboards)
        _ = XCTWaiter().wait(for: [wacht], timeout: 5)
        let bestOf1 = app.buttons["Best of 1"].firstMatch
        XCTAssertTrue(bestOf1.waitForExistence(timeout: 5))
        if !bestOf1.isHittable { app.swipeUp() }
        for _ in 0..<2 where !bestOf1.isSelected {
            bestOf1.tap()
            _ = bestOf1.waitForExistence(timeout: 1)
        }
        XCTAssertTrue(bestOf1.isSelected, "Best of 1 is niet gekozen")
    }

    /// Een heel toernooi met 4 spelers: 6 poulepotjes (best of 1), de finale (best of 3), eindscherm en uitslag.
    @MainActor
    func testToernooiVierSpelers() {
        let app = XCUIApplication()
        app.launchArguments = ["-dartsProef", "leeg", "-dartsLegs", "1"]
        app.launch()

        let tegel = app.buttons["tegelToernooi"].firstMatch
        XCTAssertTrue(tegel.waitForExistence(timeout: 5))
        tegel.tap()

        for (i, naam) in ["Jan", "Piet", "Klaas", "Mark"].enumerated() { vulNaam(app, i, naam) }
        kiesPouleBestOf1(app)
        app.buttons["toernooiStart"].firstMatch.tap()

        for _ in 0..<6 { speelToernooiPotje(app, legs: 1) }
        // De finale is best of 3 (poule + 2): de eerste die twee legs wint. Wie begint wint steeds een leg.
        speelToernooiPotje(app, legs: 3)

        let winnaar = app.staticTexts.matching(NSPredicate(format: "label ENDSWITH %@", " wint het toernooi!")).firstMatch
        XCTAssertTrue(winnaar.waitForExistence(timeout: 10))
        let naam = winnaar.label.replacingOccurrences(of: " wint het toernooi!", with: "")
        XCTAssertTrue(["Jan", "Piet", "Klaas", "Mark"].contains(naam), "Onverwachte winnaar: \(naam)")
        app.buttons["toernooiKlaar"].firstMatch.tap()

        XCTAssertTrue(app.buttons["nieuwPotje"].waitForExistence(timeout: 5))
        let regel = app.staticTexts["Toernooi · \(naam) wint · 4 spelers"].firstMatch
        XCTAssertTrue(regel.waitForExistence(timeout: 5))
        // De 7 toernooipotjes staan niet los in de lijst.
        let losse = app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", " – "))
        XCTAssertEqual(losse.count, 0)
    }

    /// Toernooi op meerdere borden (nagebootst, zonder netwerk): een potje is bezig op een ander bord, één potje is vrij.
    /// Het vrije potje starten opent het spelscherm.
    @MainActor
    func testBordenVrijEnBezig() {
        let app = XCUIApplication()
        app.launchArguments = ["-dartsProef", "borden", "-dartsScherm", "toernooi"]
        app.launch()

        let alle = app.descendants(matching: .any)
        XCTAssertTrue(alle["bordenStatus"].firstMatch.waitForExistence(timeout: 10))
        XCTAssertTrue(alle["toernooiBezig0"].firstMatch.exists)
        XCTAssertTrue(alle["toernooiVrij0"].firstMatch.exists)

        let start = app.buttons["toernooiStart0"].firstMatch
        XCTAssertTrue(start.exists)
        if !start.isHittable { app.swipeUp() }
        start.tap()
        let wie = app.buttons["toernooiBeginner0"].firstMatch
        XCTAssertTrue(wie.waitForExistence(timeout: 5))
        wie.tap()
        XCTAssertTrue(app.buttons["toetsOK"].waitForExistence(timeout: 5))
    }

    /// Het venster "Nieuw toernooi" heeft de schakelaar "Op meerdere borden", standaard uit.
    @MainActor
    func testNieuwToernooiSchakelaarStandaardUit() {
        let app = XCUIApplication()
        app.launchArguments = ["-dartsProef", "leeg", "-dartsScherm", "toernooinieuw"]
        app.launch()

        let schakelaar = app.switches["toernooiBorden"].firstMatch
        XCTAssertTrue(app.navigationBars.firstMatch.waitForExistence(timeout: 10))
        for _ in 0..<5 where !schakelaar.exists || !schakelaar.isHittable {
            (app.tables.firstMatch.exists ? app.tables.firstMatch : app.collectionViews.firstMatch).swipeUp()
        }
        XCTAssertTrue(schakelaar.waitForExistence(timeout: 5))
        XCTAssertEqual(schakelaar.value as? String, "0")
    }

    /// Een toernooipotje starten terwijl er een gewoon potje openstaat: eerst de vraag, dan het toernooipotje.
    @MainActor
    func testToernooiMetOpenPotje() {
        let app = XCUIApplication()
        app.launchArguments = ["-dartsProef", "toernooi"]
        app.launch()

        app.buttons["nieuwPotje"].tap()
        XCTAssertTrue(app.buttons["start"].waitForExistence(timeout: 5))
        app.buttons["start"].tap()
        XCTAssertTrue(app.buttons["toetsOK"].waitForExistence(timeout: 5))
        toets(app, "60")
        app.buttons["stop"].tap()
        let later = app.buttons["Later verder"].firstMatch
        XCTAssertTrue(later.waitForExistence(timeout: 5))
        later.tap()

        let tegel = app.buttons["tegelToernooi"].firstMatch
        XCTAssertTrue(tegel.waitForExistence(timeout: 5))
        tegel.tap()
        let volgende = app.buttons["toernooiVolgende"].firstMatch
        XCTAssertTrue(volgende.waitForExistence(timeout: 5))
        volgende.tap()
        app.buttons["toernooiBeginner0"].firstMatch.tap()
        let stoppen = app.buttons["stoppenEnBeginnen"].firstMatch
        XCTAssertTrue(stoppen.waitForExistence(timeout: 5))
        stoppen.tap()
        XCTAssertTrue(app.buttons["toetsOK"].waitForExistence(timeout: 5))

        // Het toernooipotje is nu het open potje, niet het gewone potje.
        app.buttons["stop"].tap()
        let later2 = app.buttons["Later verder"].firstMatch
        XCTAssertTrue(later2.waitForExistence(timeout: 5))
        later2.tap()
        XCTAssertTrue(app.navigationBars.buttons.firstMatch.waitForExistence(timeout: 5))
        app.navigationBars.buttons.firstMatch.tap()
        let verder = app.buttons["verderSpelen"].firstMatch
        XCTAssertTrue(verder.waitForExistence(timeout: 5))
        XCTAssertTrue(verder.label.contains("Klaas"), "Open potje: \(verder.label)")
        XCTAssertFalse(verder.label.contains("Speler 1"))
    }

    /// Oefenen: Rond de klok één raak van het einde (proef), record, "Nog een keer", stoppen; de score staat dan op de kaart.
    @MainActor
    func testOefenenRondDeKlok() {
        let app = XCUIApplication()
        app.launchArguments = ["-dartsProef", "twee", "-dartsScherm", "oefen-klokbijna"]
        app.launch()

        let raak = app.buttons["oefenKnop-Raak"]
        XCTAssertTrue(raak.waitForExistence(timeout: 10))
        raak.tap()
        let score = app.staticTexts["oefenEindScore"]
        XCTAssertTrue(score.waitForExistence(timeout: 5))
        XCTAssertEqual(score.label, "21 pijlen")
        XCTAssertTrue(app.staticTexts["nieuwRecord"].exists)

        app.buttons["nogEenKeer"].tap()
        XCTAssertTrue(app.staticTexts["oefenDoel"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts["oefenDoel"].label, "1")

        app.buttons["stop"].tap()
        app.buttons["Stoppen"].tap()
        XCTAssertTrue(app.buttons["stop"].waitForNonExistence(timeout: 10), "het spelscherm sluit")
        XCTAssertTrue(app.buttons["oefen-rondDeKlok"].waitForExistence(timeout: 5))
        let kaart = app.buttons["oefen-rondDeKlok"]
        XCTAssertTrue(kaart.label.contains("beste 21 pijlen"), "de nieuwe score is bewaard: \(kaart.label)")
    }

    // MARK: Cricket

    /// Eén pijl: kies enkel (1), dubbel (2) of treble (3) en tik dan het doel.
    private func pijl(_ app: XCUIApplication, _ keer: String, _ doel: String) {
        if keer != "Enkel" { app.buttons["cricketKeer-\(keer)"].tap() }
        app.buttons["cricketKnop-\(doel)"].tap()
    }

    private func mis(_ app: XCUIApplication, _ aantal: Int = 3) {
        for _ in 0..<aantal { app.buttons["cricketKnop-Mis"].tap() }
    }

    /// Een heel Cricket-potje: Nieuw potje, Cricket, 2 spelers, 1 leg; speler 1 sluit alles, speler 2 gooit mis.
    @MainActor
    func testCricketKort() {
        let app = XCUIApplication()
        app.launchArguments = ["-dartsProef", "leeg", "-dartsLegs", "1"]
        app.launch()

        app.buttons["nieuwPotje"].tap()
        XCTAssertTrue(app.buttons["start"].waitForExistence(timeout: 5))
        let cricket = app.buttons["Cricket"].firstMatch
        XCTAssertTrue(cricket.waitForExistence(timeout: 5))
        cricket.tap()
        XCTAssertFalse(app.steppers["botNiveau"].exists, "Dartbot hoort niet bij 2 spelers")
        app.buttons["start"].tap()

        XCTAssertTrue(app.buttons["cricketKnop-20"].waitForExistence(timeout: 5))
        for doel in ["20", "19", "18"] { pijl(app, "Treble", doel) }
        mis(app)
        for doel in ["17", "16", "15"] { pijl(app, "Treble", doel) }
        mis(app)
        pijl(app, "Dubbel", "Bull")
        pijl(app, "Enkel", "Bull")

        let winnaar = app.staticTexts["winnaar"]
        XCTAssertTrue(winnaar.waitForExistence(timeout: 5))
        XCTAssertEqual(winnaar.label, "Speler 1 wint!")

        app.buttons["klaar"].tap()
        XCTAssertTrue(app.buttons["nieuwPotje"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Laatste uitslagen"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Cricket · 1–0"].firstMatch.waitForExistence(timeout: 5))
        let rijen = app.staticTexts.matching(NSPredicate(format: "label == %@", "Cricket · 1–0"))
        XCTAssertEqual(rijen.count, 1, "de uitslag is precies één keer bewaard")
        XCTAssertFalse(app.buttons["verderSpelen"].exists)
    }

    /// Bij een open Cricket-potje vraagt "Nieuw potje" eerst of het gestopt mag worden; de kaart zegt wat er openstaat.
    @MainActor
    func testCricketOpenPotjeVraag() {
        let app = XCUIApplication()
        app.launchArguments = ["-dartsProef", "cricket"]
        app.launch()

        let verder = app.buttons["verderSpelen"].firstMatch
        XCTAssertTrue(verder.waitForExistence(timeout: 5))
        XCTAssertTrue(verder.label.contains("Cricket"), "Open potje: \(verder.label)")
        XCTAssertTrue(verder.label.contains("Jan"))

        app.buttons["nieuwPotje"].tap()
        let stoppen = app.buttons["stoppenEnBeginnen"].firstMatch
        XCTAssertTrue(stoppen.waitForExistence(timeout: 5))
        stoppen.tap()
        XCTAssertTrue(app.buttons["start"].waitForExistence(timeout: 5))
        app.buttons["annuleerNieuw"].tap()
        XCTAssertTrue(app.buttons["verderSpelen"].waitForExistence(timeout: 5))

        // Het potje openen, een pijl terugdraaien en weer stoppen.
        app.buttons["verderSpelen"].firstMatch.tap()
        XCTAssertTrue(app.buttons["cricketKnop-15"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["· pijl 2 van 3"].exists)
        app.buttons["ongedaan"].tap()
        XCTAssertTrue(app.staticTexts["· pijl 1 van 3"].waitForExistence(timeout: 5), "de laatste pijl is teruggedraaid")
        XCTAssertTrue(app.buttons["stop"].exists)
    }

    // MARK: Dartbot

    /// 1 speler plus Dartbot: jij gooit 60, de bot antwoordt vanzelf; ongedaan maken haalt allebei weg.
    @MainActor
    func testDartbotKort() {
        let app = XCUIApplication()
        app.launchArguments = ["-dartsProef", "leeg", "-dartsBotWacht", "300"]
        app.launch()

        app.buttons["nieuwPotje"].tap()
        XCTAssertTrue(app.buttons["start"].waitForExistence(timeout: 5))
        app.segmentedControls["aantalSpelers"].buttons["1"].tap()
        let tegenstander = app.segmentedControls["tegenstander"]
        XCTAssertTrue(tegenstander.waitForExistence(timeout: 5))
        tegenstander.buttons["Dartbot"].tap()
        XCTAssertFalse(app.switches["doubleIn"].exists, "double-in is er niet tegen Dartbot")
        app.buttons["start"].tap()

        XCTAssertTrue(app.buttons["toetsOK"].waitForExistence(timeout: 5))
        let jan = app.descendants(matching: .any)["kaart0"]
        let bot = app.descendants(matching: .any)["kaart1"]
        XCTAssertTrue(jan.waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["ongedaan"].isEnabled, "nog niets om ongedaan te maken")

        toets(app, "60")
        XCTAssertTrue(jan.label.contains("441"), "Jan: \(jan.label)")

        // De bot antwoordt vanzelf: zijn kaart krijgt een "vorige" beurt.
        let antwoord = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label CONTAINS 'vorige'"), object: bot)
        XCTAssertEqual(XCTWaiter().wait(for: [antwoord], timeout: 15), .completed, "Dartbot: \(bot.label)")
        XCTAssertTrue(app.staticTexts["Speler 1 gooit"].waitForExistence(timeout: 5))

        app.buttons["ongedaan"].tap()
        // Wacht tot de kaarten bijgewerkt zijn (de rest telt met een animatie terug).
        let janTerug = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label CONTAINS '501'"), object: jan)
        let botTerug = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label CONTAINS '501'"), object: bot)
        XCTAssertEqual(XCTWaiter().wait(for: [janTerug, botTerug], timeout: 5), .completed,
                       "na ongedaan: Jan \(jan.label) · Dartbot \(bot.label)")
        XCTAssertFalse(bot.label.contains("vorige"))
        XCTAssertFalse(app.buttons["ongedaan"].isEnabled)
    }

    /// Dartbot is aan de beurt (proefstand, hij wacht een uur): "Dartbot gooit…" en de knoppen staan uit.
    @MainActor
    func testCricketBotDenkt() {
        let app = XCUIApplication()
        app.launchArguments = ["-dartsProef", "cricket-bot-denkt", "-dartsScherm", "cricket"]
        app.launch()

        let beurt = app.staticTexts["cricketAanBeurt"]
        XCTAssertTrue(beurt.waitForExistence(timeout: 10))
        let bot = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label BEGINSWITH 'Dartbot'"), object: beurt)
        XCTAssertEqual(XCTWaiter().wait(for: [bot], timeout: 10), .completed, "Dartbot gooit: \(beurt.label)")
        XCTAssertTrue(beurt.label.contains("gooit"), beurt.label)
        XCTAssertFalse(app.buttons["cricketKnop-Mis"].isEnabled, "jij kunt niet gooien als Dartbot aan de beurt is")
        XCTAssertFalse(app.buttons["cricketKnop-20"].isEnabled)
    }

    /// Cricket tegen Dartbot (proefstand: Jan aan de beurt): jij gooit drie pijlen, dan gooit Dartbot de zijne,
    /// daarna is Jan weer aan de beurt; ongedaan haalt Dartbot en jouw laatste pijl weg.
    @MainActor
    func testCricketTegenDartbot() {
        let app = XCUIApplication()
        app.launchArguments = ["-dartsProef", "cricket-bot", "-dartsScherm", "cricket", "-dartsBotWacht", "0"]
        app.launch()

        XCTAssertTrue(app.buttons["cricketKnop-Mis"].waitForExistence(timeout: 5))
        let beurt = app.staticTexts["cricketAanBeurt"]
        XCTAssertTrue(beurt.waitForExistence(timeout: 5))
        XCTAssertEqual(beurt.label, "Jan")
        XCTAssertTrue(app.staticTexts["· pijl 1 van 3"].exists)

        mis(app)

        // Dartbot gooit zijn drie pijlen; daarna is Jan weer aan de beurt, op pijl 1.
        XCTAssertTrue(app.staticTexts["· pijl 1 van 3"].waitForExistence(timeout: 30), "Jan weer aan de beurt: \(beurt.label)")
        XCTAssertEqual(beurt.label, "Jan")
        XCTAssertTrue(app.buttons["cricketKnop-Mis"].isEnabled)

        // Ongedaan: Dartbot zijn pijlen en jouw laatste pijl zijn weg, dus Jan staat op pijl 3.
        app.buttons["ongedaan"].tap()
        XCTAssertTrue(app.staticTexts["· pijl 3 van 3"].waitForExistence(timeout: 10), "Jan staat weer op pijl 3")
        XCTAssertEqual(beurt.label, "Jan")
        XCTAssertTrue(app.buttons["cricketKnop-Mis"].isEnabled)
    }

    // MARK: Killer

    /// Killer met 3 spelers: eigen dubbel maakt killer, dubbel van een ander kost een leven, ongedaan, stoppen.
    @MainActor
    func testKillerKort() {
        let app = XCUIApplication()
        app.launchArguments = ["-dartsProef", "leeg"]
        app.launch()

        app.buttons["tegelKiller"].tap()
        XCTAssertTrue(app.textFields["killerNaam0"].waitForExistence(timeout: 5))
        // Standaard 4 spelers: één minder geeft er 3.
        if app.textFields["killerNaam3"].exists {
            let min = app.buttons["killerAantal-Decrement"]
            if min.waitForExistence(timeout: 5) {
                min.tap()
            } else {
                app.steppers["killerAantal"].buttons.element(boundBy: 0).tap()
            }
        }
        XCTAssertFalse(app.textFields["killerNaam3"].exists, "nu 3 spelers")
        XCTAssertTrue(app.buttons["killerStart"].isEnabled)
        app.buttons["killerStart"].tap()

        let kaart0 = app.descendants(matching: .any)["killerKaart0"]
        let kaart1 = app.descendants(matching: .any)["killerKaart1"]
        XCTAssertTrue(kaart0.waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["killerMis"].exists)
        XCTAssertFalse(kaart0.label.contains("killer"))

        // Speler 1 raakt zijn eigen dubbel: killer.
        kaart0.tap()
        XCTAssertTrue(kaart0.label.contains("killer"), "Speler 1: \(kaart0.label)")
        // Daarna de dubbel van speler 2: die verliest een leven.
        kaart1.tap()
        XCTAssertTrue(kaart1.label.contains("2 levens"), "Speler 2: \(kaart1.label)")
        XCTAssertTrue(app.staticTexts["killerPijlen"].exists)

        app.buttons["ongedaan"].tap()
        XCTAssertTrue(kaart1.label.contains("3 levens"), "na ongedaan: \(kaart1.label)")

        app.buttons["stop"].tap()
        let beeindig = app.buttons["Potje beëindigen"]
        XCTAssertTrue(beeindig.waitForExistence(timeout: 5))
        beeindig.tap()
        XCTAssertTrue(app.buttons["nieuwPotje"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["verderSpelen"].exists)
    }
}
