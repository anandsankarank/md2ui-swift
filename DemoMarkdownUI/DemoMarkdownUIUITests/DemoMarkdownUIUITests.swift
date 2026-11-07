//
//  DemoMarkdownUIUITests.swift
//  DemoMarkdownUIUITests
//
//  Created by Anand Sankaran on 9/5/26.
//

import XCTest

final class DemoMarkdownUIUITests: XCTestCase {

    override func setUpWithError() throws {
        // Put setup code here. This method is called before the invocation of each test method in the class.

        // In UI tests it is usually best to stop immediately when a failure occurs.
        continueAfterFailure = false

        // In UI tests it’s important to set the initial state - such as interface orientation - required for your tests before they run. The setUp method is a good place to do this.
    }

    override func tearDownWithError() throws {
        // Put teardown code here. This method is called after the invocation of each test method in the class.
    }

    @MainActor
    func testExample() throws {
        // UI tests must launch the application that they test.
        let app = XCUIApplication()
        app.launch()
    }

    @MainActor
    func testNightlyVideoEvidenceWalkthrough() throws {
        let app = XCUIApplication()
        app.launch()

        // 1. Showcase Tab (Default) — scroll through the feature tour
        sleep(2)
        app.swipeUp()
        sleep(1)
        app.swipeUp()
        sleep(1)
        app.swipeDown()
        sleep(1)

        // 2. Guide Tab — switch to Syntax Guide and scroll
        let guideTab = app.tabBars.buttons["Guide"]
        if guideTab.waitForExistence(timeout: 3) {
            guideTab.tap()
            sleep(2)
            app.swipeUp()
            sleep(1)
            app.swipeDown()
            sleep(1)
        }

        // 3. Examples Tab — switch to Examples and inspect case studies
        let examplesTab = app.tabBars.buttons["Examples"]
        if examplesTab.waitForExistence(timeout: 3) {
            examplesTab.tap()
            sleep(2)
            app.swipeUp()
            sleep(1)
            app.swipeDown()
            sleep(2)
        }
    }

    @MainActor
    func testLaunchPerformance() throws {
        // This measures how long it takes to launch your application.
        measure(metrics: [XCTApplicationLaunchMetric()]) {
            XCUIApplication().launch()
        }
    }
}
