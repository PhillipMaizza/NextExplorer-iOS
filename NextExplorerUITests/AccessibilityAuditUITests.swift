#if os(iOS)
    import CoreModels
    import Localization
    import XCTest

    final class AccessibilityAuditUITests: UITestCase {
        private enum Look: CaseIterable {
            case standard
            case largeText
            case longWords

            var arguments: [String] {
                switch self {
                case .standard: []
                case .largeText: ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityL"]
                case .longWords: ["-AppleLanguages", "(de)"]
                }
            }
        }

        func testTheSignInScreen() throws {
            for look in Look.allCases {
                let app = launchApp(auth: .loggedOut, arguments: look.arguments)
                XCTAssertTrue(app.textFields[AccessibilityIdentifiers.Login.hostField].waitToAppear())
                try audit(app, "sign in, \(look)")
            }
        }

        func testTheTabs() throws {
            for look in Look.allCases {
                let app = launchApp(arguments: look.arguments)
                let tabs = TabBar(app: app)
                XCTAssertTrue(BrowseScreen(app: app).item(Fixture.folder).waitToAppear())
                try audit(app, "browse, \(look)")
                for (name, tab) in [
                    ("favorites", tabs.favorites), ("shared", tabs.shared), ("offline", tabs.downloads),
                    ("settings", tabs.settings),
                ] {
                    tapCenter(of: tab, in: app)
                    XCTAssertTrue(waitUntil(NSPredicate(format: "isSelected == true"), on: tab), name)
                    try audit(app, "\(name), \(look)")
                }
            }
        }

        func testAnOpenFolder() throws {
            for look in Look.allCases {
                let app = launchApp(arguments: look.arguments)
                openFolder(Fixture.folder, in: BrowseScreen(app: app))
                try audit(app, "folder, \(look)")
            }
        }

        func testAFolderThatFailsToLoad() throws {
            for look in [Look.standard, .largeText] {
                let app = launchApp(scenario: .error, arguments: look.arguments)
                XCTAssertTrue(BrowseScreen(app: app).retryButton.waitToAppear())
                try audit(app, "failed, \(look)")
            }
        }

        private func audit(_ app: XCUIApplication, _ screen: String) throws {
            var problems: [String] = []
            var checks: XCUIAccessibilityAuditType = [.hitRegion, .sufficientElementDescription, .trait]
            if !UITestDevice.isPad {
                checks.insert(.textClipped)
            }
            try app.performAccessibilityAudit(for: checks) { issue in
                if !self.isMistaken(issue) {
                    problems
                        .append(
                            "\(issue.compactDescription): \(issue.element?.label ?? "no element") \(issue.element?.frame ?? .zero)"
                        )
                }
                return true
            }
            XCTAssertEqual(problems, [], screen)
        }

        private func isMistaken(_ issue: XCUIAccessibilityAuditIssue) -> Bool {
            guard let element = issue.element else { return false }
            let scrollsItsText = element.elementType == .textField
            let isDrawnApartFromItsLabel = element.identifier == AccessibilityIdentifiers.Browse.filterChip
            let isFileName = !(element.label as NSString).pathExtension.isEmpty
            return switch issue.auditType {
            case .textClipped: scrollsItsText || isDrawnApartFromItsLabel
            case .sufficientElementDescription: isFileName
            default: false
            }
        }
    }
#endif
