import AppKit
import WebKit

/// A separate window for the website's sign-in form, opened when the dictionary
/// page asks for one.
@MainActor
final class SignInWindowController: NSObject {
    let webView: WKWebView
    /// Called once, when the window has closed for whatever reason.
    var onClose: (() -> Void)?

    private let window: NSWindow
    private let site: DictionarySite
    private let openWithSystem: (URL) -> Void
    private var hasReportedClose = false

    init(
        configuration: WKWebViewConfiguration,
        title: String,
        site: DictionarySite,
        openWithSystem: @escaping (URL) -> Void = { NSWorkspace.shared.open($0) }
    ) {
        self.site = site
        self.openWithSystem = openWithSystem

        let frame = NSRect(x: 0, y: 0, width: 480, height: 640)
        webView = WKWebView(frame: frame, configuration: configuration)
        window = EscapeClosesWindow(
            contentRect: frame,
            styleMask: [.titled, .closable, .resizable],
            backing: .buffered,
            defer: false
        )
        super.init()

        webView.navigationDelegate = self
        webView.uiDelegate = self

        window.title = title
        window.contentView = webView
        // This object owns the window; AppKit must not release it a second time.
        window.isReleasedWhenClosed = false
        window.delegate = self
    }

    func present() {
        window.center()
        NSApp.activate()
        window.makeKeyAndOrderFront(nil)
    }

    func dismiss() {
        window.close()
    }
}

extension SignInWindowController: NSWindowDelegate {
    func windowWillClose(_ notification: Notification) {
        guard !hasReportedClose else { return }
        hasReportedClose = true
        webView.navigationDelegate = nil
        webView.uiDelegate = nil
        onClose?()
    }
}

extension SignInWindowController: WKUIDelegate {
    /// The page closed itself with `window.close()`, which is how sign-in ends.
    func webViewDidClose(_ webView: WKWebView) {
        dismiss()
    }

    /// Follow-up windows ("forgot your password?") replace the form instead of
    /// piling up more windows.
    func webView(
        _ webView: WKWebView,
        createWebViewWith configuration: WKWebViewConfiguration,
        for navigationAction: WKNavigationAction,
        windowFeatures: WKWindowFeatures
    ) -> WKWebView? {
        if navigationAction.targetFrame == nil {
            webView.load(navigationAction.request)
        }
        return nil
    }
}

extension SignInWindowController: WKNavigationDelegate {
    func webView(
        _ webView: WKWebView,
        decidePolicyFor navigationAction: WKNavigationAction
    ) async -> WKNavigationActionPolicy {
        let url = navigationAction.request.url
        switch site.signInNavigationOutcome(for: url) {
        case .load:
            return .allow
        case .openWithSystem:
            // "Sign in with the app" leaves for a native app, which WebKit cannot show.
            if let url {
                openWithSystem(url)
            }
            return .cancel
        case .refuse:
            return .cancel
        }
    }
}

/// An ordinary window ignores Escape; a sign-in sheet-like window should not.
private final class EscapeClosesWindow: NSWindow {
    override func cancelOperation(_ sender: Any?) {
        performClose(sender)
    }
}
