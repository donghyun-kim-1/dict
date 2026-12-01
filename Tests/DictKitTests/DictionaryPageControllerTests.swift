import AppKit
import WebKit
import XCTest
@testable import DictKit

/// Drives the page controller with a real web view showing a local page.
final class DictionaryPageControllerTests: XCTestCase {
    @MainActor
    private func makeController(idleReleaseDelay: TimeInterval = 60) -> DictionaryPageController {
        let controller = DictionaryPageController(
            site: .localDictionary,
            idleReleaseDelay: idleReleaseDelay,
            openInBrowser: { _ in }
        )
        controller.loadViewIfNeeded()
        return controller
    }

    @MainActor
    private func waitForPage(_ controller: DictionaryPageController) async -> Bool {
        await waitUntil { controller.webView?.url != nil && controller.webView?.isLoading == false }
    }

    @MainActor
    func testFirstAppearanceLoadsThePageAndPreparesIt() async {
        let controller = makeController()
        XCTAssertNil(controller.webView, "nothing is created before the panel is first shown")

        controller.panelDidAppear()
        let loaded = await waitForPage(controller)
        XCTAssertTrue(loaded)
        guard let webView = controller.webView else { return XCTFail("no web view") }

        XCTAssertEqual(webView.url, DictionarySite.localDictionary.homePage)
        XCTAssertEqual(webView.superview, controller.view)
        XCTAssertEqual(webView.frame, controller.view.bounds)

        // The style override hides the site navigation…
        let display = await webView.string("getComputedStyle(document.querySelector('.Ngnb')).display")
        XCTAssertEqual(display, "none")
        // …and the search field ends up focused.
        var focused: String?
        let didFocus = await waitUntil(timeout: 5) {
            Task { @MainActor in focused = await webView.string("document.activeElement ? document.activeElement.id : ''") }
            return focused == "ac_input"
        }
        XCTAssertTrue(didFocus, "active element was \(focused ?? "nil")")
    }

    @MainActor
    func testWebViewFollowsTheContainerSize() async {
        let controller = makeController()
        controller.panelDidAppear()
        controller.view.setFrameSize(NSSize(width: 300, height: 200))
        XCTAssertEqual(controller.webView?.frame, controller.view.bounds)
    }

    @MainActor
    func testWebViewIsReleasedAfterStayingClosed() async {
        let controller = makeController(idleReleaseDelay: 0.3)
        controller.panelDidAppear()
        let loaded = await waitForPage(controller)
        XCTAssertTrue(loaded)
        let firstWebView = Weak(controller.webView)
        XCTAssertNotNil(firstWebView.object)

        let closedAt = Date()
        controller.panelDidDisappear()
        let released = await waitUntil(timeout: 5) { controller.webView == nil }
        XCTAssertTrue(released)
        XCTAssertGreaterThanOrEqual(Date().timeIntervalSince(closedAt), 0.25, "released before the delay")
        XCTAssertFalse(controller.view.subviews.contains { $0 is WKWebView })
        let deallocated = await waitUntil(timeout: 5) { firstWebView.object == nil }
        XCTAssertTrue(deallocated, "the old web view is still alive")

        // Opening the panel again builds a fresh web view and loads the page.
        controller.panelDidAppear()
        let reloaded = await waitForPage(controller)
        XCTAssertTrue(reloaded)
        XCTAssertEqual(controller.webView?.url, DictionarySite.localDictionary.homePage)
    }

    @MainActor
    func testReopeningCancelsThePendingRelease() async {
        let controller = makeController(idleReleaseDelay: 0.3)
        controller.panelDidAppear()
        let loaded = await waitForPage(controller)
        XCTAssertTrue(loaded)
        let webView = controller.webView

        controller.panelDidDisappear()
        controller.panelDidAppear()
        try? await Task.sleep(for: .milliseconds(700))
        XCTAssertNotNil(webView)
        XCTAssertTrue(controller.webView === webView, "the web view was replaced while the panel was open")
    }

    @MainActor
    func testAnOpenSignInWindowKeepsThePage() async {
        let controller = makeController(idleReleaseDelay: 0.3)
        controller.panelDidAppear()
        let loaded = await waitForPage(controller)
        XCTAssertTrue(loaded)

        let signIn = SignInWindowController(configuration: WKWebViewConfiguration(), title: "test", site: .naver)
        controller.adopt(signIn)
        controller.panelDidDisappear()
        try? await Task.sleep(for: .milliseconds(800))
        XCTAssertNotNil(controller.webView, "released while a sign-in window was open")

        signIn.dismiss()
        XCTAssertNil(controller.signInWindow)
        let released = await waitUntil(timeout: 5) { controller.webView == nil }
        XCTAssertTrue(released, "not released after the sign-in window closed")
    }

    @MainActor
    func testClosingTheSignInWindowReloadsOnNextAppearance() async {
        let controller = makeController()
        controller.panelDidAppear()
        let loaded = await waitForPage(controller)
        XCTAssertTrue(loaded)
        guard let webView = controller.webView else { return XCTFail("no web view") }
        _ = await webView.string("document.body.dataset.mark = 'stale'; 'ok'")

        let signIn = SignInWindowController(configuration: WKWebViewConfiguration(), title: "test", site: .naver)
        controller.adopt(signIn)
        controller.panelDidDisappear()
        signIn.dismiss()

        controller.panelDidAppear()
        // A reload produces a new document, so the mark set above disappears.
        var mark: String?
        let reloaded = await waitUntil(timeout: 5) {
            Task { @MainActor in mark = await webView.string("document.body ? (document.body.dataset.mark || 'fresh') : 'loading'") }
            return mark == "fresh"
        }
        XCTAssertTrue(reloaded, "mark was \(mark ?? "nil")")
        XCTAssertTrue(controller.webView === webView, "a reload should reuse the web view")
    }

    @MainActor
    func testPageIsLoadedAgainAfterItsProcessDied() async {
        let controller = makeController()
        controller.panelDidAppear()
        let loaded = await waitForPage(controller)
        XCTAssertTrue(loaded)
        guard let webView = controller.webView else { return XCTFail("no web view") }
        controller.panelDidDisappear()

        _ = await webView.string("document.body.dataset.mark = 'stale'; 'ok'")
        controller.webViewWebContentProcessDidTerminate(webView)
        controller.panelDidAppear()

        var mark: String?
        let reloaded = await waitUntil(timeout: 5) {
            Task { @MainActor in mark = await webView.string("document.body ? (document.body.dataset.mark || 'fresh') : 'loading'") }
            return mark == "fresh"
        }
        XCTAssertTrue(reloaded, "mark was \(mark ?? "nil")")
    }

    /// WebKit finds delegate methods by Objective-C selector. A Swift signature
    /// that is slightly off compiles, but is then silently never called.
    @MainActor
    func testWebKitCanSeeTheDelegateMethods() {
        let controller = makeController()
        for selector in [
            "webView:didStartProvisionalNavigation:",
            "webView:didFinishNavigation:",
            "webView:didFailNavigation:withError:",
            "webView:didFailProvisionalNavigation:withError:",
            "webViewWebContentProcessDidTerminate:",
            "webView:createWebViewWithConfiguration:forNavigationAction:windowFeatures:",
        ] {
            XCTAssertTrue(controller.responds(to: NSSelectorFromString(selector)), selector)
        }
    }

    @MainActor
    func testContainerSwallowsReturnButPassesOtherKeysOn() throws {
        final class Recorder: NSView {
            var received: [UInt16] = []
            override func keyDown(with event: NSEvent) { received.append(event.keyCode) }
        }
        func key(_ code: UInt16) throws -> NSEvent {
            try XCTUnwrap(NSEvent.keyEvent(
                with: .keyDown, location: .zero, modifierFlags: [], timestamp: 0, windowNumber: 0,
                context: nil, characters: "", charactersIgnoringModifiers: "", isARepeat: false, keyCode: code
            ))
        }
        // The recorder is the container's next responder, as the window would be.
        let recorder = Recorder()
        let container = PageContainerView()
        recorder.addSubview(container)

        container.keyDown(with: try key(36)) // Return
        container.keyDown(with: try key(76)) // Enter on the keypad
        XCTAssertEqual(recorder.received, [])

        container.keyDown(with: try key(0)) // A
        container.keyDown(with: try key(53)) // Escape
        XCTAssertEqual(recorder.received, [0, 53])
    }
}
