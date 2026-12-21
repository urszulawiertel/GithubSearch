//
//  GithubSearchUITests.swift
//  GithubSearchUITests
//
//  Created by Ula on 16/02/2026.
//

import XCTest

final class GithubSearchUITests: XCTestCase {

    private enum AccessibilityID {
        static let searchField = "search.usernameField"
        static let resultsTable = "search.resultsTable"
        static let emptyStateLabel = "search.emptyStateLabel"
        static let firstResultCell = "search.resultCell.101"
        static let detailsTitleLabel = "repoDetails.titleLabel"
        static let detailsSubtitleLabel = "repoDetails.subtitleLabel"
        static let detailsDescriptionLabel = "repoDetails.descriptionLabel"
        static let detailsLanguageValueLabel = "repoDetails.languageValueLabel"
        static let detailsStarsValueLabel = "repoDetails.starsValueLabel"
        static let detailsOwnerProfileButton = "repoDetails.ownerProfile"
    }

    private enum UITestScenario: String {
        case success
        case empty
        case offline
        case detailsSparse
        case detailsSectionFailure
    }

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    func testSearchingUsernameOpensRepositoryDetails() throws {
        let app = launchApp(for: .success)

        let searchField = app.searchFields[AccessibilityID.searchField]
        XCTAssertTrue(searchField.waitForExistence(timeout: 5))

        let resultsTable = app.tables[AccessibilityID.resultsTable]
        XCTAssertTrue(resultsTable.exists)

        searchField.tap()
        searchField.typeText("octocat")

        let resultCell = app.cells[AccessibilityID.firstResultCell]
        XCTAssertTrue(resultCell.waitForExistence(timeout: 5))
        resultCell.tap()

        let titleLabel = app.staticTexts[AccessibilityID.detailsTitleLabel]
        XCTAssertTrue(titleLabel.waitForExistence(timeout: 5))
        XCTAssertEqual(titleLabel.label, "ios-github-search")

        let subtitleLabel = app.staticTexts[AccessibilityID.detailsSubtitleLabel]
        XCTAssertEqual(subtitleLabel.label, "octocat/ios-github-search")

        let descriptionLabel = app.staticTexts[AccessibilityID.detailsDescriptionLabel]
        XCTAssertEqual(descriptionLabel.label, "UI test repository for the main search flow.")

        let languageValueLabel = app.staticTexts[AccessibilityID.detailsLanguageValueLabel]
        XCTAssertEqual(languageValueLabel.label, "Swift")

        let starsValueLabel = app.staticTexts[AccessibilityID.detailsStarsValueLabel]
        XCTAssertEqual(starsValueLabel.label, "★ 42")

        let ownerProfileButton = app.buttons[AccessibilityID.detailsOwnerProfileButton]
        let scroll = app.scrollViews.firstMatch
        for _ in 0..<8 where !ownerProfileButton.isHittable { scroll.swipeUp() }
        XCTAssertTrue(ownerProfileButton.isHittable)
        XCTAssertEqual(ownerProfileButton.label, "Open owner profile")
        for identifier in [
            "repoDetails.openOnGitHubButton",
            "repoDetails.copyCloneURL",
            "repoDetails.copyDefaultBranch",
            "repoDetails.copyFullName"
        ] {
            XCTAssertFalse(app.buttons[identifier].exists)
        }
    }

    func testCaptureRepositoryDetailStates() {
        for scenario in [UITestScenario.success, .detailsSparse, .detailsSectionFailure] {
            let app = launchApp(for: scenario)
            let field = app.searchFields[AccessibilityID.searchField]
            XCTAssertTrue(field.waitForExistence(timeout: 5))
            field.tap()
            field.typeText("octocat")
            let result = app.cells[AccessibilityID.firstResultCell]
            XCTAssertTrue(result.waitForExistence(timeout: 5))
            result.tap()
            XCTAssertTrue(app.staticTexts[AccessibilityID.detailsTitleLabel].waitForExistence(timeout: 5))

            if scenario != .detailsSparse {
                let scroll = app.scrollViews.firstMatch
                let anchor = app.staticTexts["repoDetails.licenseValueLabel"]
                XCTAssertTrue(anchor.exists)
                for _ in 0..<4 {
                    let height = scroll.frame.height
                    let targetY = scroll.frame.minY + height * 0.25
                    let distance = min(max(anchor.frame.midY - targetY, 0), height * 0.55)
                    if distance < 8 { break }
                    let start = scroll.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.8))
                    let end = scroll.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.8 - distance / height))
                    start.press(forDuration: 0.1, thenDragTo: end, withVelocity: .slow, thenHoldForDuration: 0.3)
                }
            }
            let attachment = XCTAttachment(screenshot: app.screenshot())
            attachment.name = "details-\(scenario.rawValue)"
            attachment.lifetime = .keepAlways
            add(attachment)
            let emptySummary = app.staticTexts["repoDetails.supplementaryEmptyLabel"]
            let readmeMessage = app.staticTexts["repoDetails.readmeMessageLabel"]
            switch scenario {
            case .detailsSparse:
                XCTAssertTrue(emptySummary.exists)
                XCTAssertFalse(readmeMessage.exists)
            case .detailsSectionFailure:
                XCTAssertFalse(emptySummary.exists)
                XCTAssertEqual(readmeMessage.label, "Couldn't load this section. Pull down to retry.")
            default:
                XCTAssertFalse(emptySummary.exists)
                XCTAssertTrue(app.staticTexts["repoDetails.readmePreviewLabel"].exists)
            }
            app.terminate()
        }
    }

    func testReadmeCanExpandAndCollapse() {
        let app = launchApp(for: .success)
        let field = app.searchFields[AccessibilityID.searchField]
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.tap()
        field.typeText("octocat")
        let result = app.cells[AccessibilityID.firstResultCell]
        XCTAssertTrue(result.waitForExistence(timeout: 5))
        result.tap()

        let button = app.buttons["repoDetails.expandReadme"]
        let preview = app.staticTexts["repoDetails.readmePreviewLabel"]
        let scroll = app.scrollViews.firstMatch
        for _ in 0..<8 where !button.isHittable { scroll.swipeUp() }
        XCTAssertTrue(button.isHittable)
        XCTAssertFalse(preview.label.contains("Full README final paragraph."))
        button.tap()
        XCTAssertEqual(button.label, "Show less")
        XCTAssertTrue(preview.label.contains("Full README final paragraph."))
        for _ in 0..<8 where !button.isHittable { scroll.swipeUp() }
        button.tap()
        XCTAssertEqual(button.label, "Show full README")
        XCTAssertFalse(preview.label.contains("Full README final paragraph."))
    }

    func testSearchingUsernameWithNoRepositoriesShowsEmptyState() throws {
        let app = launchApp(for: .empty)

        let searchField = app.searchFields[AccessibilityID.searchField]
        XCTAssertTrue(searchField.waitForExistence(timeout: 5))

        let resultsTable = app.tables[AccessibilityID.resultsTable]
        XCTAssertTrue(resultsTable.exists)

        searchField.tap()
        searchField.typeText("ghost-user")

        let emptyStateLabel = app.staticTexts[AccessibilityID.emptyStateLabel]
        XCTAssertTrue(emptyStateLabel.waitForExistence(timeout: 5))
        XCTAssertEqual(emptyStateLabel.label, "No public repositories found")

        XCTAssertFalse(app.cells[AccessibilityID.firstResultCell].exists)
    }

    func testSavedRepositorySurvivesRelaunchAndCanBeRemoved() {
        let app = openSavedListAfterRelaunch(scenario: .empty)
        let row = app.cells["saved.repository.101"]
        XCTAssertTrue(row.waitForExistence(timeout: 5))
        XCTAssertTrue(row.staticTexts["octocat/ios-github-search"].exists)
        row.swipeLeft()
        let delete = app.tables.buttons.firstMatch
        if delete.exists {
            delete.tap()
        }
        XCTAssertTrue(app.staticTexts["saved.empty"].waitForExistence(timeout: 5))
    }

    func testOfflineSavedDetailsRemovalUpdatesListOnReturn() {
        let app = openSavedListAfterRelaunch(scenario: .offline)
        let row = app.cells["saved.repository.101"]
        XCTAssertTrue(row.waitForExistence(timeout: 5))
        row.tap()

        let bookmark = app.buttons["repoDetails.toggleSaved"]
        XCTAssertTrue(bookmark.waitForExistence(timeout: 5))
        XCTAssertEqual(bookmark.label, "Remove from saved repositories")
        XCTAssertEqual(app.staticTexts[AccessibilityID.detailsTitleLabel].label, "ios-github-search")
        XCTAssertEqual(app.staticTexts[AccessibilityID.detailsSubtitleLabel].label, "octocat/ios-github-search")
        XCTAssertEqual(app.staticTexts["repoDetails.forksValueLabel"].label, "7")
        let scroll = app.scrollViews.firstMatch
        let message = app.staticTexts["repoDetails.readmeMessageLabel"]
        for _ in 0..<8 where !message.isHittable { scroll.swipeUp() }
        XCTAssertTrue(message.exists)
        XCTAssertFalse(app.buttons["repoDetails.expandReadme"].exists)
        bookmark.tap()
        XCTAssertEqual(bookmark.label, "Save repository")

        app.navigationBars.buttons["BackButton"].tap()
        XCTAssertTrue(app.staticTexts["saved.empty"].waitForExistence(timeout: 5))
        XCTAssertFalse(row.exists)
    }

    private func openSavedListAfterRelaunch(scenario: UITestScenario) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchEnvironment["UI_TEST_SCENARIO"] = UITestScenario.success.rawValue
        app.launchEnvironment["UI_TEST_SAVED_SUITE"] = "UITests.\(UUID().uuidString)"
        app.launch()

        let field = app.searchFields[AccessibilityID.searchField]
        field.tap()
        field.typeText("octocat")
        let result = app.cells[AccessibilityID.firstResultCell]
        XCTAssertTrue(result.waitForExistence(timeout: 5))
        result.tap()
        let bookmark = app.buttons["repoDetails.toggleSaved"]
        XCTAssertTrue(bookmark.waitForExistence(timeout: 5))
        bookmark.tap()
        XCTAssertEqual(bookmark.label, "Remove from saved repositories")

        app.terminate()
        app.launchEnvironment["UI_TEST_SCENARIO"] = scenario.rawValue
        app.launch()
        let saved = app.buttons["search.saved"]
        XCTAssertTrue(saved.waitForExistence(timeout: 5))
        XCTAssertEqual(saved.label, "Saved Repositories")
        saved.tap()
        return app
    }

    func testLaunchPerformance() throws {
        if #available(macOS 10.15, iOS 13.0, tvOS 13.0, watchOS 7.0, *) {
            measure(metrics: [XCTApplicationLaunchMetric()]) {
                XCUIApplication().launch()
            }
        }
    }

    private func launchApp(for scenario: UITestScenario) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchEnvironment["UI_TEST_SCENARIO"] = scenario.rawValue
        app.launch()
        return app
    }
}
