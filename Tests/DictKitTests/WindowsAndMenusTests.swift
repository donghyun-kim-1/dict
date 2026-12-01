import AppKit
import WebKit
import XCTest
@testable import DictKit

final class SignInWindowControllerTests: XCTestCase {
    @MainActor
    func testWebKitCanSeeTheDelegateMethods() {
        let controller = SignInWindowController(configuration: WKWebViewConfiguration(), title: "test", site: .naver)
        for selector in [
            "webView:decidePolicyForNavigationAction:decisionHandler:",
            "webViewDidClose:",
            "webView:createWebViewWithConfiguration:forNavigationAction:windowFeatures:",
            "windowWillClose:",
        ] {
            XCTAssertTrue(controller.responds(to: NSSelectorFromString(selector)), selector)
        }
    }

    /// Goes through WebKit itself: the page navigates, the controller decides.
    @MainActor
    func testNavigationPolicyIsAppliedByWebKit() async {
        var handedToSystem: [URL] = []
        let controller = SignInWindowController(
            configuration: WKWebViewConfiguration(),
            title: "test",
            site: .naver,
            openWithSystem: { handedToSystem.append($0) }
        )
        let webView = controller.webView
        let start = DictionarySite.local(html: "<html><body>sign in</body></html>").homePage
        webView.load(URLRequest(url: start))
        let loaded = await waitUntil { webView.url == start && !webView.isLoading }
        XCTAssertTrue(loaded, "web pages load")

        // A companion app scheme is handed to macOS and not loaded.
        _ = await webView.string("location.href = 'naversearchapp://login?session=1'; 'ok'")
        let handedOff = await waitUntil(timeout: 5) { !handedToSystem.isEmpty }
        XCTAssertTrue(handedOff)
        XCTAssertEqual(handedToSystem.map(\.absoluteString), ["naversearchapp://login?session=1"])

        // Any other app scheme is dropped.
        _ = await webView.string("location.href = 'someotherapp://open'; 'ok'")
        try? await Task.sleep(for: .milliseconds(500))
        XCTAssertEqual(handedToSystem.count, 1)
        XCTAssertEqual(webView.url, start)
    }

    @MainActor
    func testCloseIsReportedExactlyOnce() {
        let controller = SignInWindowController(configuration: WKWebViewConfiguration(), title: "test", site: .naver)
        var closes = 0
        controller.onClose = { closes += 1 }

        controller.webViewDidClose(controller.webView) // the page called window.close()
        controller.dismiss()
        XCTAssertEqual(closes, 1)
    }
}

final class MenuTests: XCTestCase {
    @MainActor
    private final class Target: NSObject {
        @objc func about() {}
        @objc func preferences() {}
    }

    @MainActor
    func testAppItems() {
        let target = Target()
        let items = MainMenu.appItems(target: target, about: #selector(Target.about), preferences: #selector(Target.preferences))
        let actions = items.filter { !$0.isSeparatorItem }
        XCTAssertEqual(actions.count, 3)
        XCTAssertEqual(actions.map(\.keyEquivalent), ["", "", ""], "the icon's menu shows no shortcuts")
        for item in actions {
            let action = try? XCTUnwrap(item.action)
            XCTAssertNotNil(action)
            XCTAssertTrue((item.target as AnyObject?)?.responds(to: item.action) == true, item.title)
        }
        XCTAssertTrue(actions[1].title.hasSuffix("..."))
    }

    func testClickKinds() {
        XCTAssertEqual(ClickKind(eventType: .leftMouseUp, modifierFlags: []), .primary)
        XCTAssertEqual(ClickKind(eventType: .rightMouseUp, modifierFlags: []), .secondary)
        XCTAssertEqual(ClickKind(eventType: .rightMouseDown, modifierFlags: []), .secondary)
        XCTAssertEqual(ClickKind(eventType: .leftMouseUp, modifierFlags: .control), .secondary)
        XCTAssertEqual(ClickKind(eventType: .leftMouseUp, modifierFlags: [.command, .shift]), .primary)
        // No event at all, as when the button is pressed through accessibility.
        XCTAssertEqual(ClickKind(eventType: nil, modifierFlags: []), .primary)
    }

    @MainActor
    func testMainMenuProvidesTheEditingShortcuts() {
        let target = Target()
        let menu = MainMenu.make(target: target, about: #selector(Target.about), preferences: #selector(Target.preferences))
        let equivalents = menu.items
            .compactMap(\.submenu)
            .flatMap(\.items)
            .filter { !$0.isSeparatorItem }
            .map { ($0.keyEquivalentModifierMask.contains(.shift) ? "shift+" : "") + $0.keyEquivalent }
        for expected in ["z", "shift+z", "x", "c", "v", "a", "w"] {
            XCTAssertTrue(equivalents.contains(expected), "missing ⌘\(expected)")
        }
        // About, Preferences and Quit are reachable from the menu only.
        XCTAssertFalse(equivalents.contains(","))
        XCTAssertFalse(equivalents.contains("q"))
    }
}
