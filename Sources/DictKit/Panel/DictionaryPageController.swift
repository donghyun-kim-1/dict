import AppKit
import Carbon.HIToolbox
import WebKit

/// Shows the dictionary website and looks after the web view's lifetime.
///
/// A loaded page keeps a few hundred megabytes alive in WebKit's helper processes,
/// so the web view is thrown away once the panel has been closed for a while and
/// built again the next time it opens.
@MainActor
final class DictionaryPageController: NSViewController {
    private let site: DictionarySite
    private let idleReleaseDelay: TimeInterval
    private let openInBrowser: (URL) -> Void

    private(set) var webView: WKWebView?
    private(set) var signInWindow: SignInWindowController?
    private let spinner = NSProgressIndicator()

    /// `false` until the page has been asked for in the current web view.
    private var hasRequestedPage = false
    /// Set when a sign-in window closes: the page must be fetched again to show
    /// the signed-in state.
    private var needsReloadForNewSession = false
    private var isPanelVisible = false
    private var idleTimer: Timer?

    init(
        site: DictionarySite,
        idleReleaseDelay: TimeInterval = 60 * 60,
        openInBrowser: @escaping (URL) -> Void = { NSWorkspace.shared.open($0) }
    ) {
        self.site = site
        self.idleReleaseDelay = idleReleaseDelay
        self.openInBrowser = openInBrowser
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("DictionaryPageController is created in code")
    }

    override func loadView() {
        let container = PageContainerView(frame: NSRect(origin: .zero, size: DictionaryPanel.contentSize))

        spinner.style = .spinning
        spinner.controlSize = .regular
        spinner.isDisplayedWhenStopped = false
        spinner.translatesAutoresizingMaskIntoConstraints = false
        container.addSubview(spinner)
        NSLayoutConstraint.activate([
            spinner.centerXAnchor.constraint(equalTo: container.centerXAnchor),
            spinner.centerYAnchor.constraint(equalTo: container.centerYAnchor),
        ])

        view = container
    }

    // MARK: Panel visibility

    func panelDidAppear() {
        isPanelVisible = true
        idleTimer?.invalidate()
        idleTimer = nil

        let webView = installWebViewIfNeeded()
        if !hasRequestedPage {
            loadHomePage(in: webView)
        } else if needsReloadForNewSession {
            spinner.startAnimation(nil)
            webView.reload()
        }

        // Wait a turn so the panel's window is key before taking keyboard focus.
        Task { @MainActor [weak self] in
            self?.focusSearchField()
        }
    }

    func panelDidDisappear() {
        isPanelVisible = false
        scheduleIdleRelease()
    }

    // MARK: Web view lifetime

    private func installWebViewIfNeeded() -> WKWebView {
        if let webView { return webView }

        let configuration = WKWebViewConfiguration()
        if let styleScript = Self.styleInjectionScript(for: site.styleOverrides) {
            configuration.userContentController.addUserScript(styleScript)
        }

        let webView = WKWebView(frame: view.bounds, configuration: configuration)
        webView.autoresizingMask = [.width, .height]
        webView.navigationDelegate = self
        webView.uiDelegate = self
        view.addSubview(webView, positioned: .below, relativeTo: spinner)
        self.webView = webView
        return webView
    }

    private func loadHomePage(in webView: WKWebView) {
        hasRequestedPage = true
        spinner.startAnimation(nil)
        webView.load(URLRequest(url: site.homePage))
    }

    private func scheduleIdleRelease() {
        idleTimer?.invalidate()
        let timer = Timer(timeInterval: idleReleaseDelay, repeats: false) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.releaseWebViewIfIdle()
            }
        }
        // Nothing depends on the exact moment, so let the system batch the wake-up.
        timer.tolerance = min(60, idleReleaseDelay / 10)
        RunLoop.main.add(timer, forMode: .common)
        idleTimer = timer
    }

    private func releaseWebViewIfIdle() {
        idleTimer = nil
        guard !isPanelVisible else { return }
        // The sign-in window was opened by this page and may still call back into
        // it, so the page has to outlive the window. Look again later.
        guard signInWindow == nil else {
            scheduleIdleRelease()
            return
        }
        guard let webView else { return }

        webView.navigationDelegate = nil
        webView.uiDelegate = nil
        webView.stopLoading()
        webView.removeFromSuperview()
        self.webView = nil
        spinner.stopAnimation(nil)
        hasRequestedPage = false
        needsReloadForNewSession = false
    }

    private func focusSearchField() {
        guard isPanelVisible, let webView else { return }
        view.window?.makeFirstResponder(webView)
        webView.evaluateJavaScript(site.searchFieldFocusScript)
    }

    /// A script that adds `css` to every page as soon as its document exists.
    private static func styleInjectionScript(for css: String) -> WKUserScript? {
        guard !css.isEmpty,
              let encoded = try? JSONEncoder().encode(css),
              let literal = String(data: encoded, encoding: .utf8)
        else { return nil }
        let source = """
        (() => {
            const sheet = document.createElement('style');
            sheet.textContent = \(literal);
            (document.head || document.documentElement).appendChild(sheet);
        })();
        """
        return WKUserScript(source: source, injectionTime: .atDocumentEnd, forMainFrameOnly: true)
    }

    // MARK: Sign-in window

    private func presentSignInWindow(configuration: WKWebViewConfiguration) -> WKWebView {
        signInWindow?.dismiss()

        let window = SignInWindowController(
            configuration: configuration,
            title: Text.appName,
            site: site
        )
        adopt(window)
        window.present()
        return window.webView
    }

    /// Treats `window` as the open sign-in window until it closes.
    func adopt(_ window: SignInWindowController) {
        window.onClose = { [weak self, weak window] in
            guard let self, self.signInWindow === window else { return }
            self.signInWindow = nil
            self.needsReloadForNewSession = true
        }
        signInWindow = window
    }
}

extension DictionaryPageController: WKNavigationDelegate {
    func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
        spinner.startAnimation(nil)
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        spinner.stopAnimation(nil)
        // Only a load that actually arrived settles the pending reload; one that
        // failed, offline for example, is tried again the next time the panel opens.
        needsReloadForNewSession = false
        focusSearchField()
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: any Error) {
        spinner.stopAnimation(nil)
    }

    func webView(
        _ webView: WKWebView,
        didFailProvisionalNavigation navigation: WKNavigation!,
        withError error: any Error
    ) {
        spinner.stopAnimation(nil)
    }

    /// macOS may end the page's process while the app sits idle, leaving a blank view.
    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        spinner.stopAnimation(nil)
        hasRequestedPage = false
    }
}

extension DictionaryPageController: WKUIDelegate {
    func webView(
        _ webView: WKWebView,
        createWebViewWith configuration: WKWebViewConfiguration,
        for navigationAction: WKNavigationAction,
        windowFeatures: WKWindowFeatures
    ) -> WKWebView? {
        let request = WindowOpenRequest(
            destination: navigationAction.request.url,
            opener: navigationAction.sourceFrame.request.url,
            openedByScript: navigationAction.navigationType == .other
        )
        switch site.outcome(for: request) {
        case .signInWindow:
            // Building the window from the configuration WebKit hands over is what
            // makes it share the dictionary's cookies.
            return presentSignInWindow(configuration: configuration)
        case .defaultBrowser(let url):
            openInBrowser(url)
            return nil
        case .refuse:
            return nil
        }
    }
}

/// The panel's root view. It ends the journey of Return presses nobody wanted.
final class PageContainerView: NSView {
    override func keyDown(with event: NSEvent) {
        // When the page does not handle Return, the web view passes the key up the
        // responder chain, and the window at the end of it would answer with the
        // alert sound.
        let keyCode = Int(event.keyCode)
        if keyCode == kVK_Return || keyCode == kVK_ANSI_KeypadEnter {
            return
        }
        super.keyDown(with: event)
    }
}
