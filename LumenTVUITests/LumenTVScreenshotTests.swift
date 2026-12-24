import XCTest

final class LumenTVScreenshotTests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor
    func testCaptureAppScreens() throws {
        let app = XCUIApplication()
        app.launchArguments = ["--demo-mode"]
        app.launch()

        // Wait briefly for Liquid Glass rendering to settle
        sleep(2)
        attachScreenshot(name: "01_live_home")

        // Channels tab (Grid)
        tapTab(app, labels: ["Channels"])
        sleep(1)
        attachScreenshot(name: "02_channels_grid")

        // Toggle to List view
        let toggleLayout = app.buttons["Toggle Layout"]
        if toggleLayout.waitForExistence(timeout: 3) {
            toggleLayout.tap()
            sleep(1)
            attachScreenshot(name: "03_channels_list")
        }

        // TV Guide tab
        tapTab(app, labels: ["Guide"])
        sleep(1)
        attachScreenshot(name: "04_epg_guide")

        // Library tab
        tapTab(app, labels: ["Library"])
        sleep(1)
        attachScreenshot(name: "05_library")

        // Open Settings sheet from Library
        let settingsButton = app.buttons["Settings"]
        if settingsButton.waitForExistence(timeout: 3) {
            settingsButton.tap()
            sleep(1)
            attachScreenshot(name: "06_settings")
            let doneBtn = app.buttons["Done"]
            if doneBtn.exists { doneBtn.tap() }
            sleep(1)
        }

        // Open Xtream Login sheet from Library
        let addSourceBtn = app.buttons["Xtream Login"]
        if addSourceBtn.waitForExistence(timeout: 3) {
            addSourceBtn.tap()
            sleep(1)
            attachScreenshot(name: "07_xtream_login")
            let cancelBtn = app.buttons["Cancel"]
            if cancelBtn.exists { cancelBtn.tap() }
            sleep(1)
        }

        // Search tab
        tapTab(app, labels: ["Search"])
        sleep(1)
        attachScreenshot(name: "08_search")

        // Return to Live and open Full Player via Watch Now (or MiniPlayerAccessory)
        tapTab(app, labels: ["Live"])
        sleep(1)
        let watchNow = app.buttons["Watch Now"].firstMatch
        let miniPlayer = app.otherElements["MiniPlayerAccessory"].firstMatch
        if watchNow.waitForExistence(timeout: 3) && watchNow.isHittable {
            watchNow.tap()
        } else if miniPlayer.waitForExistence(timeout: 3) {
            miniPlayer.tap()
        }
        sleep(2)
        attachScreenshot(name: "09_player_hud")

        // Toggle stream telemetry overlay
        let infoBtn = app.buttons["Stream Telemetry"].firstMatch
        if infoBtn.waitForExistence(timeout: 3) {
            infoBtn.tap()
            sleep(1)
            attachScreenshot(name: "10_player_telemetry")
        }
    }

    @MainActor
    private func tapTab(_ app: XCUIApplication, labels: [String]) {
        for label in labels {
            let tabButton = app.tabBars.buttons[label]
            if tabButton.exists {
                tabButton.tap()
                return
            }
            let anyButton = app.buttons[label].firstMatch
            if anyButton.exists {
                anyButton.tap()
                return
            }
        }
    }

    @MainActor
    private func attachScreenshot(name: String) {
        let screenshot = XCUIScreen.main.screenshot()
        let attachment = XCTAttachment(screenshot: screenshot)
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
