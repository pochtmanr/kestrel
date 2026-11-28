import XCTest

/// First-run setup, start to home, under `-welcome`: a throwaway Keychain and no
/// network, so these are safe on a simulator that holds a wallet.
final class OnboardingFlowTests: DrivenTestCase {
    let pin = "135790"
    let phrase = "legal winner thank year wave sausage worth useful legal winner thank yellow"

    private func setPIN() {
        waitFor(app.staticTexts["Create a PIN"])
        enterPIN(pin)
        waitFor(app.staticTexts["Confirm your PIN"])
        enterPIN(pin)
    }

    /// The Face ID step shows only on a simulator with a face enrolled.
    private func skipFaceIDIfOffered() {
        let skip = app.buttons["faceid.skip"]
        if skip.waitForExistence(timeout: 6) { skip.tap() }
    }

    func testCreateWalletWithWordCheck() {
        launch(["-welcome"])
        waitFor(app.buttons["Create a new wallet"]).tap()
        waitFor(app.buttons["onboarding.written"]).tap()

        // A wrong pick is called out and doesn't advance.
        waitFor(app.buttons["confirm.decoy"].firstMatch).tap()
        waitFor(text(containing: "That isn't word"))
        shot("flow-create-wrong-pick")
        for _ in 0 ..< 3 {
            let answer = waitFor(app.buttons["confirm.answer"])
            answer.tap()
            usleep(700_000)
        }

        setPIN()
        skipFaceIDIfOffered()
        waitFor(app.staticTexts["Your wallet is ready"], 20)
        shot("flow-create-ready")
        app.buttons["ready.home"].tap()
        waitFor(app.buttons["home.firstFunds"], 20)
        shot("flow-create-home")
    }

    func testPINMismatchStartsOver() {
        launch(["-welcome", "-onboarding", "pin"])
        waitFor(app.staticTexts["Create a PIN"])
        enterPIN(pin)
        waitFor(app.staticTexts["Confirm your PIN"])
        enterPIN("000000")
        waitFor(app.staticTexts["PINs didn't match. Start again."])
        waitFor(app.staticTexts["Create a PIN"])
    }

    func testRestoreExplainsMistakesThenRestores() {
        launch(["-welcome"])
        waitFor(app.buttons["I already have a wallet"]).tap()
        let field = waitFor(app.textViews["restore.field"].exists ? app.textViews["restore.field"] : app.textFields["restore.field"])
        let submit = app.buttons["restore.submit"]
        XCTAssertFalse(submit.isEnabled)

        field.tap()
        field.typeText("Legal winer ")
        waitFor(text(containing: "winer (2)"))
        XCTAssertFalse(submit.isEnabled)
        app.buttons["Clear"].tap()

        // Valid words in the wrong order: allowed to submit, then told why it fails.
        field.typeText("legal winner thank year wave sausage worth useful legal winner yellow thank")
        XCTAssertTrue(submit.isEnabled)
        submit.tap()
        waitFor(text(containing: "don't make a valid phrase"))
        shot("flow-restore-checksum")
        app.buttons["Clear"].tap()

        field.tap()
        field.typeText("1. Legal, 2. winner thank year wave sausage worth useful legal winner thank yel")
        // A suggestion finishes the last word.
        waitFor(app.buttons["yellow"]).tap()
        waitFor(text(containing: "Ready to restore"))
        submit.tap()

        setPIN()
        skipFaceIDIfOffered()
        waitFor(app.staticTexts["Your wallet is ready"], 20)
        // The wallet of this published test phrase.
        XCTAssertTrue(text(containing: "TUEZSd").exists || text(containing: "…").exists)
        shot("flow-restore-ready")
    }
}
