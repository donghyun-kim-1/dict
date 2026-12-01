import Foundation

/// A request by the dictionary page to open something in a new window.
public struct WindowOpenRequest: Equatable, Sendable {
    /// Where the new window should go. Missing when the page opens an empty window first.
    public var destination: URL?
    /// The page that asked.
    public var opener: URL?
    /// `true` when page script opened the window, `false` when the user followed a link.
    public var openedByScript: Bool

    public init(destination: URL?, opener: URL?, openedByScript: Bool) {
        self.destination = destination
        self.opener = opener
        self.openedByScript = openedByScript
    }
}

public enum WindowOpenOutcome: Equatable, Sendable {
    /// Show it in a window of our own that shares the dictionary's cookies.
    case signInWindow
    /// Pass it to the user's default browser.
    case defaultBrowser(URL)
    case refuse
}

/// What to do with a navigation inside the sign-in window.
public enum SignInNavigationOutcome: Equatable, Sendable {
    case load
    /// Let macOS open it with the app registered for the scheme.
    case openWithSystem
    case refuse
}

extension DictionarySite {
    public func outcome(for request: WindowOpenRequest) -> WindowOpenOutcome {
        guard let destination = request.destination, !destination.isBlankPage else {
            // Sign-in starts with `window.open()` on an empty window that the page
            // fills in afterwards, so there is no address to judge yet. Trust it only
            // when the dictionary's own script asked.
            let isOurScript = request.openedByScript && isDictionaryPage(request.opener)
            return isOurScript ? .signInWindow : .refuse
        }

        // Checked before the host: a trusted host name must not be able to bring
        // `file:` or an app scheme into a window that holds the session cookies.
        guard let scheme = destination.scheme?.lowercased(), scheme == "https" || scheme == "http" else {
            return .refuse
        }

        // Exact matches only. Accepting every subdomain would let unrelated pages
        // and advertisements into a window with the signed-in session.
        if let host = destination.host?.lowercased(), signInHosts.contains(host) {
            return .signInWindow
        }
        return .defaultBrowser(destination)
    }

    public func signInNavigationOutcome(for url: URL?) -> SignInNavigationOutcome {
        guard let scheme = url?.scheme?.lowercased() else { return .refuse }
        if Self.webSchemes.contains(scheme) { return .load }
        if companionAppSchemes.contains(scheme) { return .openWithSystem }
        return .refuse
    }

    private static let webSchemes: Set<String> = ["https", "http", "about", "data", "blob"]
}

private extension URL {
    var isBlankPage: Bool {
        absoluteString.lowercased() == "about:blank"
    }
}
