import XCTest

/// Walks the security flows on a simulator with no wallet, in order: each test
/// leaves the wallet it made for the next one. PIN used throughout: 135790.
final class SecurityFlowTests: DrivenTestCase {
    let pin = "135790"

    func test1_NewWalletPINAndFaceID() {
        enrolFace(true)
        launch()
        waitFor(app.buttons["Create a new wallet"]).tap()
        waitFor(app.staticTexts["Recovery phrase"])
        shot("new-1-phrase")
        app.buttons["onboarding.written"].tap()
        for _ in 0 ..< 3 {
            waitFor(app.buttons["confirm.answer"]).tap()
            usleep(700_000)
        }

        waitFor(app.staticTexts["Create a PIN"])
        enterPIN(pin)
        waitFor(app.staticTexts["Confirm your PIN"])
        enterPIN(pin)

        let enable = waitFor(app.buttons["faceid.enable"], 20)
        shot("new-2-faceid-offer")
        // A face that doesn't match: the step says so and stays.
        enable.tap()
        allowFaceIDIfAsked()
        rejectFace()
        let cancel = springboard.buttons["Cancel"].firstMatch
        if cancel.waitForExistence(timeout: 5) { cancel.tap() }
        waitFor(text(containing: "wasn't turned on"), 20)
        shot("new-2b-faceid-declined")
        enable.tap()
        matchFace()
        waitFor(app.staticTexts["Your wallet is ready"], 20)
        shot("new-3-ready")
        app.buttons["ready.home"].tap()
        waitFor(app.buttons["Main wallet"], 20)

        // Lock, then Face ID opens it.
        openSecuritySettings()
        XCTAssertEqual(app.switches["Face ID"].value as? String, "1", "Face ID should be on after accepting the offer")
        shot("new-4-security")
        app.buttons["Lock now"].tap()
        waitFor(app.staticTexts["Enter PIN"])
        XCTAssertTrue(app.buttons["Unlock with Face ID"].exists)
        app.buttons["Unlock with Face ID"].tap()
        matchFace()
        waitFor(app.buttons["Main wallet"], 20)

        // Lock again; the PIN opens it too, and a wrong one doesn't.
        openSecuritySettings()
        app.buttons["Lock now"].tap()
        waitFor(app.staticTexts["Enter PIN"])
        declineFace()
        enterPIN("000000")
        waitFor(app.staticTexts["Wrong PIN"])
        XCTAssertFalse(isUnlocked)
        sleep(1)
        enterPIN(pin)
        waitFor(app.buttons["Main wallet"], 20)
    }

    /// Needs the wallet `test1` leaves behind.
    func test2_ChangePIN() {
        let newPIN = "246802"
        launch()
        waitFor(app.staticTexts["Enter PIN"])
        matchFace()
        waitFor(app.buttons["Main wallet"], 20)
        openSecuritySettings()

        // Cancel after the current PIN: nothing changes.
        app.buttons["Change PIN"].tap()
        waitFor(app.staticTexts["Enter your current PIN"])
        enterPIN(pin)
        waitFor(app.staticTexts["New PIN"])
        shot("change-1-new-pin")
        enterPIN(newPIN)
        waitFor(app.staticTexts["Confirm new PIN"])
        app.buttons["Cancel"].tap()
        waitFor(app.navigationBars["Security"])

        // For real this time.
        app.buttons["Change PIN"].tap()
        waitFor(app.staticTexts["Enter your current PIN"])
        enterPIN(pin)
        waitFor(app.staticTexts["New PIN"])
        enterPIN(newPIN)
        waitFor(app.staticTexts["Confirm new PIN"])
        enterPIN(newPIN)
        waitFor(app.staticTexts["PIN changed"], 20)
        shot("change-2-done")
        waitFor(app.navigationBars["Security"])

        app.buttons["Lock now"].tap()
        waitFor(app.staticTexts["Enter PIN"])
        declineFace()
        enterPIN(pin)
        waitFor(app.staticTexts["Wrong PIN"])
        sleep(1)
        enterPIN(newPIN)
        waitFor(app.buttons["Main wallet"], 20)
    }
}
