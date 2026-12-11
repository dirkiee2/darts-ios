import XCTest

final class DartsUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    private func toets(_ app: XCUIApplication, _ score: String) {
        for c in score { app.buttons["toets\(c)"].tap() }
        app.buttons["toetsOK"].tap()
    }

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
        XCTAssertEqual(app.staticTexts["invoer"].label, "0")
        app.buttons["ongedaan"].tap()
        XCTAssertTrue(app.buttons["toetsOK"].exists)
    }

    /// Bij een open potje vraagt "Nieuw potje" eerst of dat potje gestopt mag worden.
    @MainActor
    func testNieuwPotjeVraagtBijOpenPotje() {
        let app = XCUIApplication()
        app.launchArguments = ["-dartsProef", "twee"]
        app.launch()

        // Annuleer in de vraag: het potje blijft.
        app.buttons["nieuwPotje"].tap()
        XCTAssertTrue(app.buttons["stoppenEnBeginnen"].firstMatch.waitForExistence(timeout: 5))
        // Naast de vraag tikken sluit hem zonder iets te kiezen (op iOS 26 heeft de vraag geen zichtbare Annuleer).
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.05, dy: 0.05)).tap()
        let nieuw = app.buttons["nieuwPotje"]
        let vrij = NSPredicate(format: "isHittable == true")
        expectation(for: vrij, evaluatedWith: nieuw)
        waitForExpectations(timeout: 5)
        XCTAssertTrue(app.buttons["verderSpelen"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["start"].exists)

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
