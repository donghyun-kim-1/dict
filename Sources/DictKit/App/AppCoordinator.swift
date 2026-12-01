import AppKit

/// Creates the app's parts and connects them to each other.
@MainActor
public final class AppCoordinator: NSObject, NSApplicationDelegate {
    private let site: DictionarySite

    private var menuBarItem: MenuBarItem?
    private var panel: DictionaryPanel?
    private var settingsWindow: SettingsWindowController?
    private var aboutWindow: AboutWindowController?

    public init(site: DictionarySite = .naver) {
        self.site = site
    }

    public func applicationDidFinishLaunching(_ notification: Notification) {
        // Lives in the menu bar only: no Dock icon, no menu bar of its own.
        NSApp.setActivationPolicy(.accessory)
        NSApp.mainMenu = MainMenu.make(
            target: self,
            about: #selector(showAbout),
            preferences: #selector(showPreferences)
        )

        let panel = DictionaryPanel(page: DictionaryPageController(site: site))
        let menuBarItem = MenuBarItem(
            image: Self.menuBarImage(),
            accessibilityLabel: Text.appName,
            menu: makeIconMenu()
        )
        self.panel = panel
        self.menuBarItem = menuBarItem

        menuBarItem.onPrimaryClick = { [weak self] in
            self?.togglePanel()
        }
        menuBarItem.onMenuWillOpen = { [weak panel] in
            panel?.close()
        }
        panel.onVisibilityChange = { [weak menuBarItem] isOpen in
            menuBarItem?.isHighlighted = isOpen
        }
    }

    public func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }

    // MARK: Panel

    private func togglePanel() {
        guard let panel, let menuBarItem, let anchor = menuBarItem.anchor else { return }
        panel.toggle(anchoredTo: anchor, clickTime: NSApp.currentEvent?.timestamp)
        // The button flips its own state on every click; put it back in step.
        menuBarItem.isHighlighted = panel.isOpen
    }

    // MARK: Menu

    private func makeIconMenu() -> NSMenu {
        let menu = NSMenu()
        MainMenu.appItems(
            target: self,
            about: #selector(showAbout),
            preferences: #selector(showPreferences)
        ).forEach(menu.addItem)
        return menu
    }

    private static func menuBarImage() -> NSImage? {
        let image = NSImage(systemSymbolName: "character.book.closed", accessibilityDescription: Text.appName)
            ?? NSImage(systemSymbolName: "book", accessibilityDescription: Text.appName)
        image?.isTemplate = true
        return image
    }

    @objc private func showAbout() {
        panel?.close()
        let window = aboutWindow ?? AboutWindowController()
        aboutWindow = window
        window.present()
    }

    @objc private func showPreferences() {
        panel?.close()
        let window = settingsWindow ?? SettingsWindowController()
        settingsWindow = window
        window.present()
    }
}
