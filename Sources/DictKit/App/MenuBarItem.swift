import AppKit

/// How a click on the menu bar icon should be understood.
enum ClickKind: Equatable {
    case primary
    case secondary

    /// Right clicks and Control-clicks are secondary, as everywhere else on macOS.
    init(eventType: NSEvent.EventType?, modifierFlags: NSEvent.ModifierFlags) {
        switch eventType {
        case .rightMouseDown, .rightMouseUp:
            self = .secondary
        case .leftMouseDown, .leftMouseUp:
            self = modifierFlags.contains(.control) ? .secondary : .primary
        default:
            self = .primary
        }
    }
}

/// The icon in the menu bar. A primary click is reported to the owner; a
/// secondary click shows the menu.
@MainActor
final class MenuBarItem: NSObject {
    var onPrimaryClick: (() -> Void)?
    /// Called just before the menu appears.
    var onMenuWillOpen: (() -> Void)?

    let menu: NSMenu
    private let statusItem: NSStatusItem

    init(image: NSImage?, accessibilityLabel: String, menu: NSMenu) {
        self.menu = menu
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        super.init()

        guard let button = statusItem.button else { return }
        button.image = image
        button.setAccessibilityLabel(accessibilityLabel)
        button.target = self
        button.action = #selector(handleClick)
        // Stays highlighted for as long as `isHighlighted` says, not just during the click.
        button.setButtonType(.pushOnPushOff)
        // Right clicks are only reported when asked for.
        button.sendAction(on: [.leftMouseUp, .rightMouseUp])
    }

    /// The view the panel hangs from.
    var anchor: NSView? {
        statusItem.button
    }

    var isHighlighted: Bool {
        get { statusItem.button?.state == .on }
        set { statusItem.button?.state = newValue ? .on : .off }
    }

    @objc private func handleClick() {
        let event = NSApp.currentEvent
        let kind = ClickKind(eventType: event?.type, modifierFlags: event?.modifierFlags ?? [])
        switch kind {
        case .primary:
            onPrimaryClick?()
        case .secondary:
            showMenu()
        }
    }

    private func showMenu() {
        onMenuWillOpen?()
        // A status item that owns a menu shows it for every click and no longer sends
        // its action, so the menu is attached just for this one. `performClick`
        // returns when the menu has closed.
        statusItem.menu = menu
        statusItem.button?.performClick(nil)
        statusItem.menu = nil
        isHighlighted = false
    }
}
