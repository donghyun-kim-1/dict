import AppKit
import ServiceManagement

/// The preferences window: launch at login.
@MainActor
final class SettingsWindowController: NSObject {
    private let window: NSWindow
    private let loginSwitch = NSSwitch()
    private let approvalButton = NSButton()

    override init() {
        window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 400, height: 100),
            styleMask: [.titled, .closable],
            backing: .buffered,
            defer: false
        )
        super.init()

        window.title = Text.preferences
        window.isReleasedWhenClosed = false
        window.contentView = makeContentView()
        refreshLoginItemState()
    }

    func present() {
        refreshLoginItemState()
        if !window.isVisible {
            window.center()
        }
        NSApp.activate()
        window.makeKeyAndOrderFront(nil)
    }

    // MARK: Layout

    private func makeContentView() -> NSView {
        loginSwitch.target = self
        loginSwitch.action = #selector(loginSwitchChanged)

        approvalButton.image = NSImage(
            systemSymbolName: "exclamationmark.triangle.fill",
            accessibilityDescription: Text.loginItemNeedsApproval
        )
        approvalButton.contentTintColor = .systemYellow
        approvalButton.isBordered = false
        approvalButton.toolTip = Text.loginItemNeedsApproval
        approvalButton.target = self
        approvalButton.action = #selector(openLoginItemsSettings)

        let loginControls = NSStackView(views: [loginSwitch, approvalButton])
        loginControls.orientation = .horizontal
        loginControls.spacing = 8

        let grid = NSGridView(views: [
            [NSTextField(labelWithString: Text.launchAtLogin), loginControls],
        ])
        grid.column(at: 0).xPlacement = .trailing
        grid.column(at: 1).xPlacement = .leading
        grid.rowAlignment = .none
        for index in 0..<grid.numberOfRows {
            grid.row(at: index).yPlacement = .center
            grid.row(at: index).height = 28
        }
        grid.columnSpacing = 16
        grid.rowSpacing = 12
        grid.translatesAutoresizingMaskIntoConstraints = false

        // A rounded backdrop groups the rows like a System Settings section.
        let section = NSBox()
        section.boxType = .custom
        section.titlePosition = .noTitle
        section.cornerRadius = 8
        section.borderColor = .separatorColor
        section.borderWidth = 1
        section.fillColor = NSColor.labelColor.withAlphaComponent(0.04)
        section.contentViewMargins = .zero
        section.translatesAutoresizingMaskIntoConstraints = false
        section.addSubview(grid)

        let content = NSView()
        content.addSubview(section)
        NSLayoutConstraint.activate([
            grid.topAnchor.constraint(equalTo: section.topAnchor, constant: 14),
            grid.bottomAnchor.constraint(equalTo: section.bottomAnchor, constant: -14),
            grid.centerXAnchor.constraint(equalTo: section.centerXAnchor),
            grid.leadingAnchor.constraint(greaterThanOrEqualTo: section.leadingAnchor, constant: 16),

            section.topAnchor.constraint(equalTo: content.topAnchor, constant: 20),
            section.bottomAnchor.constraint(equalTo: content.bottomAnchor, constant: -20),
            section.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: 20),
            section.trailingAnchor.constraint(equalTo: content.trailingAnchor, constant: -20),
            content.widthAnchor.constraint(equalToConstant: 400),
        ])
        return content
    }

    // MARK: Launch at login

    private func refreshLoginItemState() {
        let status = SMAppService.mainApp.status
        loginSwitch.state = status == .enabled ? .on : .off
        approvalButton.isHidden = status != .requiresApproval
    }

    @objc private func loginSwitchChanged() {
        do {
            if loginSwitch.state == .on {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
        } catch {
            NSAlert(error: error).beginSheetModal(for: window)
        }
        // Show what the system actually did, which after a failure is the old state.
        refreshLoginItemState()
    }

    @objc private func openLoginItemsSettings() {
        SMAppService.openSystemSettingsLoginItems()
    }
}
