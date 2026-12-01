import AppKit
import Carbon.HIToolbox

/// The popover that drops down from the menu bar icon.
@MainActor
final class DictionaryPanel: NSObject {
    static let contentSize = NSSize(width: 420, height: 580)

    /// Called after the panel opens (`true`) or closes (`false`).
    var onVisibilityChange: ((Bool) -> Void)?

    private let popover = NSPopover()
    private let page: DictionaryPageController
    private var outsideClickMonitor: Any?
    private var escapeKeyMonitor: Any?
    private var isClosingOnRequest = false
    /// When a click outside the panel last dismissed it, on the event clock.
    private var lastOutsideDismissal: TimeInterval?

    init(page: DictionaryPageController) {
        self.page = page
        super.init()
        popover.contentViewController = page
        popover.contentSize = Self.contentSize
        popover.behavior = .transient
        popover.delegate = self
    }

    var isOpen: Bool {
        popover.isShown
    }

    /// Opens the panel if it is closed and closes it if it is open.
    ///
    /// - Parameter clickTime: The timestamp of the menu bar click that caused the
    ///   toggle, if there was one.
    func toggle(anchoredTo anchor: NSView, clickTime: TimeInterval? = nil) {
        if isOpen {
            close()
            return
        }
        // Pressing the icon while the panel is open first dismisses the panel as an
        // outside click, then arrives here when the button is released. Without
        // this check that one click would close the panel and open it again.
        if let clickTime, let lastOutsideDismissal, clickTime - lastOutsideDismissal < 0.5 {
            return
        }
        open(anchoredTo: anchor)
    }

    func close() {
        guard isOpen else { return }
        isClosingOnRequest = true
        popover.close()
    }

    private func open(anchoredTo anchor: NSView) {
        popover.show(relativeTo: anchor.bounds, of: anchor, preferredEdge: .minY)
        guard popover.isShown else { return }
        startWatchingEvents()
        page.panelDidAppear()
        onVisibilityChange?(true)
    }

    // MARK: Events while open

    /// The monitors exist only while the panel is open: a global monitor wakes the
    /// app for every click anywhere on the system.
    private func startWatchingEvents() {
        stopWatchingEvents()

        // Mouse-down only. The mouse-up of the click that opened the panel is
        // delivered here too and must not dismiss it again.
        outsideClickMonitor = NSEvent.addGlobalMonitorForEvents(
            matching: [.leftMouseDown, .rightMouseDown]
        ) { [weak self] event in
            guard let self, self.isOpen else { return }
            self.lastOutsideDismissal = event.timestamp
            self.close()
        }

        // The page would otherwise get Escape first and might keep it.
        escapeKeyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self, self.isOpen,
                  event.window === self.page.view.window,
                  Int(event.keyCode) == kVK_Escape
            else { return event }
            self.close()
            return nil
        }
    }

    private func stopWatchingEvents() {
        for monitor in [outsideClickMonitor, escapeKeyMonitor] {
            if let monitor {
                NSEvent.removeMonitor(monitor)
            }
        }
        outsideClickMonitor = nil
        escapeKeyMonitor = nil
    }
}

extension DictionaryPanel: NSPopoverDelegate {
    /// Runs for every way the panel can close, including the ones AppKit decides
    /// on its own, such as another window of the app taking focus.
    func popoverDidClose(_ notification: Notification) {
        if !isClosingOnRequest {
            lastOutsideDismissal = ProcessInfo.processInfo.systemUptime
        }
        isClosingOnRequest = false
        stopWatchingEvents()
        page.panelDidDisappear()
        onVisibilityChange?(false)
    }
}
