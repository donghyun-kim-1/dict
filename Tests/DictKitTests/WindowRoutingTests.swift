import XCTest
@testable import DictKit

final class WindowRoutingTests: XCTestCase {
    private let site = DictionarySite.naver
    private let dictionaryPage = URL(string: "https://en.dict.naver.com/#/mini/main")

    private func outcome(
        _ destination: String?,
        opener: String? = "https://en.dict.naver.com/#/mini/main",
        byScript: Bool = true
    ) -> WindowOpenOutcome {
        site.outcome(for: WindowOpenRequest(
            destination: destination.flatMap(URL.init(string:)),
            opener: opener.flatMap(URL.init(string:)),
            openedByScript: byScript
        ))
    }

    // MARK: Sign-in pages

    func testSignInHostOpensInOwnWindow() {
        XCTAssertEqual(outcome("https://nid.naver.com/nidlogin.login"), .signInWindow)
        XCTAssertEqual(outcome("https://nid.naver.com/nidlogin.login", byScript: false), .signInWindow)
        XCTAssertEqual(outcome("https://NID.NAVER.COM/nidlogin.login"), .signInWindow)
    }

    func testOnlyTheExactSignInHostIsTrusted() {
        for address in [
            "https://nid.naver.com.evil.example/nidlogin.login",
            "https://fake-nid.naver.com/login",
            "https://accounts.google.com/signin",
            "https://login.example.org/",
        ] {
            let url = URL(string: address)!
            XCTAssertEqual(outcome(address), .defaultBrowser(url), address)
        }
    }

    func testSignInHostWithNonWebSchemeIsRefused() {
        XCTAssertEqual(outcome("file://nid.naver.com/nidlogin.login"), .refuse)
        XCTAssertEqual(outcome("naversearchapp://nid.naver.com/nidlogin.login"), .refuse)
    }

    // MARK: Everything else on the web

    func testOtherPagesGoToTheDefaultBrowser() {
        for address in [
            "https://dict.naver.com/frdict/#/entry/frko/conjugation",
            "https://ad.naver.com/promotion",
            "http://example.com/",
        ] {
            let url = URL(string: address)!
            XCTAssertEqual(outcome(address), .defaultBrowser(url), address)
            XCTAssertEqual(outcome(address, byScript: false), .defaultBrowser(url), address)
        }
    }

    func testNonWebSchemesAreRefused() {
        for address in ["file:///etc/passwd", "javascript:alert(1)", "naversearchapp://search?query=a", "about:srcdoc"] {
            XCTAssertEqual(outcome(address), .refuse, address)
        }
    }

    // MARK: Empty windows

    func testEmptyWindowFromDictionaryScriptStartsSignIn() {
        XCTAssertEqual(outcome(nil), .signInWindow)
        XCTAssertEqual(outcome("about:blank"), .signInWindow)
        XCTAssertEqual(outcome("ABOUT:BLANK"), .signInWindow)
        XCTAssertEqual(outcome("about:blank", opener: "https://dict.naver.com/"), .signInWindow)
        XCTAssertEqual(outcome("about:blank", opener: "https://ko.dict.naver.com/"), .signInWindow)
    }

    func testEmptyWindowFromElsewhereIsRefused() {
        XCTAssertEqual(outcome("about:blank", opener: "https://example.com/"), .refuse)
        XCTAssertEqual(outcome("about:blank", opener: "https://dict.naver.com.example.com/"), .refuse)
        XCTAssertEqual(outcome("about:blank", opener: "https://notdict.naver.com/"), .refuse)
        XCTAssertEqual(outcome("about:blank", opener: nil), .refuse)
    }

    func testEmptyWindowFromALinkIsRefused() {
        XCTAssertEqual(outcome(nil, byScript: false), .refuse)
        XCTAssertEqual(outcome("about:blank", byScript: false), .refuse)
    }

    // MARK: Navigation inside the sign-in window

    func testSignInWindowNavigation() {
        func verdict(_ address: String?) -> SignInNavigationOutcome {
            site.signInNavigationOutcome(for: address.flatMap(URL.init(string:)))
        }
        for address in ["https://nid.naver.com/", "http://example.com/", "about:blank", "data:text/html,x", "blob:https://nid.naver.com/1"] {
            XCTAssertEqual(verdict(address), .load, address)
        }
        XCTAssertEqual(verdict("naversearchapp://login?x=1"), .openWithSystem)
        XCTAssertEqual(verdict("NaverSearchApp://login"), .openWithSystem)
        for address in ["otherapp://x", "file:///etc/passwd", "mailto:a@example.com", nil] {
            XCTAssertEqual(verdict(address), .refuse, address ?? "nil")
        }
    }
}
