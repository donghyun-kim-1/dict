import Foundation

/// Everything the app needs to know about the dictionary website it shows.
public struct DictionarySite: Sendable {
    /// The page loaded into the panel.
    public var homePage: URL
    /// Pages on this host, or any subdomain of it, count as the dictionary itself.
    public var contentHost: String
    /// Hosts whose pages are sign-in forms and may share the dictionary's cookies.
    public var signInHosts: Set<String>
    /// URL schemes of native apps the sign-in page may hand off to.
    public var companionAppSchemes: Set<String>
    /// JavaScript that puts the cursor in the page's search field.
    public var searchFieldFocusScript: String
    /// CSS applied on top of the page's own styles.
    public var styleOverrides: String

    public init(
        homePage: URL,
        contentHost: String,
        signInHosts: Set<String>,
        companionAppSchemes: Set<String>,
        searchFieldFocusScript: String,
        styleOverrides: String
    ) {
        self.homePage = homePage
        self.contentHost = contentHost
        self.signInHosts = signInHosts
        self.companionAppSchemes = companionAppSchemes
        self.searchFieldFocusScript = searchFieldFocusScript
        self.styleOverrides = styleOverrides
    }

    /// The compact layout of the Naver English dictionary.
    public static let naver = DictionarySite(
        homePage: URL(string: "https://en.dict.naver.com/#/mini/main")!,
        contentHost: "dict.naver.com",
        signInHosts: ["nid.naver.com"],
        companionAppSchemes: ["naversearchapp"],
        searchFieldFocusScript: """
        (() => {
            const field = document.querySelector('#ac_input');
            if (!field) { return; }
            field.focus();
            field.select();
        })();
        """,
        // The site-wide navigation strip only takes room away from the dictionary.
        styleOverrides: ".Ngnb { display: none !important; }"
    )

    func isDictionaryPage(_ url: URL?) -> Bool {
        guard let host = url?.host?.lowercased() else { return false }
        return host == contentHost || host.hasSuffix("." + contentHost)
    }
}
