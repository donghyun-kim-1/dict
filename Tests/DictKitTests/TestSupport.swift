import AppKit
import WebKit
import XCTest
@testable import DictKit

/// Polls `condition` on the main actor until it holds or `timeout` passes.
@MainActor
func waitUntil(timeout: TimeInterval = 10, _ condition: () -> Bool) async -> Bool {
    let deadline = Date().addingTimeInterval(timeout)
    while !condition() {
        if Date() > deadline { return false }
        try? await Task.sleep(for: .milliseconds(25))
    }
    return true
}

extension DictionarySite {
    /// The Naver configuration pointed at a page that needs no network.
    static func local(html: String) -> DictionarySite {
        var site = DictionarySite.naver
        let encoded = html.addingPercentEncoding(withAllowedCharacters: .alphanumerics) ?? ""
        site.homePage = URL(string: "data:text/html;charset=utf-8," + encoded)!
        return site
    }

    /// A stand-in for the dictionary page: a navigation strip and a search field.
    static let localDictionary = local(html: """
    <html><body><div class="Ngnb">navigation</div><input id="ac_input" value="apple"></body></html>
    """)
}

extension WKWebView {
    /// Evaluates `script`, which must produce a string.
    @MainActor
    func string(_ script: String) async -> String? {
        try? await evaluateJavaScript(script) as? String
    }
}

/// Holds an object without keeping it alive, to observe when it goes away.
@MainActor
final class Weak<Object: AnyObject> {
    private(set) weak var object: Object?

    init(_ object: Object?) {
        self.object = object
    }
}
