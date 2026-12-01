import AppKit

/// Builds the app's menus.
///
/// The app shows no menu bar of its own, but AppKit still resolves keyboard
/// shortcuts through the main menu. Without one, ⌘C, ⌘V, ⌘A and ⌘W would do
/// nothing in the dictionary and in the app's windows.
@MainActor
enum MainMenu {
    /// The entries shared by the main menu and the menu bar icon's menu. They
    /// carry no keyboard shortcuts.
    static func appItems(target: AnyObject, about: Selector, preferences: Selector) -> [NSMenuItem] {
        let aboutItem = NSMenuItem(title: Text.about, action: about, keyEquivalent: "")
        aboutItem.target = target

        let preferencesItem = NSMenuItem(title: Text.preferences + "...", action: preferences, keyEquivalent: "")
        preferencesItem.target = target

        let quitItem = NSMenuItem(title: Text.quit, action: #selector(NSApplication.terminate(_:)), keyEquivalent: "")
        quitItem.target = NSApp

        return [aboutItem, preferencesItem, .separator(), quitItem]
    }

    static func make(target: AnyObject, about: Selector, preferences: Selector) -> NSMenu {
        let main = NSMenu()

        let appMenu = NSMenu()
        appItems(target: target, about: about, preferences: preferences).forEach(appMenu.addItem)
        main.addItem(submenuItem(appMenu))

        // No target: these travel the responder chain to whatever has focus.
        let editMenu = NSMenu(title: "Edit")
        editMenu.addItem(withTitle: "Undo", action: Selector(("undo:")), keyEquivalent: "z")
        let redo = editMenu.addItem(withTitle: "Redo", action: Selector(("redo:")), keyEquivalent: "z")
        redo.keyEquivalentModifierMask = [.command, .shift]
        editMenu.addItem(.separator())
        editMenu.addItem(withTitle: "Cut", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        editMenu.addItem(withTitle: "Copy", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        editMenu.addItem(withTitle: "Paste", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        editMenu.addItem(withTitle: "Select All", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        main.addItem(submenuItem(editMenu))

        let windowMenu = NSMenu(title: "Window")
        windowMenu.addItem(withTitle: "Close", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")
        main.addItem(submenuItem(windowMenu))

        return main
    }

    private static func submenuItem(_ submenu: NSMenu) -> NSMenuItem {
        let item = NSMenuItem()
        item.submenu = submenu
        return item
    }
}
