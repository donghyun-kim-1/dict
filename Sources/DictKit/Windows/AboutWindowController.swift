import AppKit

/// The "About" window: icon, name, version, a quit button and the copyright line.
@MainActor
final class AboutWindowController: NSObject {
    private let window: NSWindow

    override init() {
        window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 300, height: 260),
            styleMask: [.titled, .closable],
            backing: .buffered,
            defer: false
        )
        super.init()
        window.title = Text.about
        window.isReleasedWhenClosed = false
        window.contentView = makeContentView()
    }

    func present() {
        if !window.isVisible {
            window.center()
        }
        NSApp.activate()
        window.makeKeyAndOrderFront(nil)
    }

    private func makeContentView() -> NSView {
        let icon = NSImageView(image: NSApp.applicationIconImage)
        icon.imageScaling = .scaleProportionallyUpOrDown
        icon.translatesAutoresizingMaskIntoConstraints = false

        let name = NSTextField(labelWithString: Text.appName)
        name.font = .systemFont(ofSize: 22, weight: .semibold)

        let version = NSTextField(labelWithString: Text.version(Self.bundleValue("CFBundleShortVersionString") ?? "–"))
        version.font = .systemFont(ofSize: 12)
        version.textColor = .secondaryLabelColor

        let quit = NSButton(title: Text.quit, target: NSApp, action: #selector(NSApplication.terminate(_:)))
        quit.bezelStyle = .rounded

        let copyright = NSTextField(labelWithString: Self.bundleValue("NSHumanReadableCopyright") ?? "")
        copyright.font = .systemFont(ofSize: 10)
        copyright.textColor = .tertiaryLabelColor

        let stack = NSStackView(views: [icon, name, version, quit, copyright])
        stack.orientation = .vertical
        stack.alignment = .centerX
        stack.spacing = 8
        stack.setCustomSpacing(4, after: name)
        stack.setCustomSpacing(24, after: version)
        stack.setCustomSpacing(24, after: quit)
        stack.edgeInsets = NSEdgeInsets(top: 16, left: 20, bottom: 24, right: 20)
        NSLayoutConstraint.activate([
            icon.widthAnchor.constraint(equalToConstant: 96),
            icon.heightAnchor.constraint(equalToConstant: 96),
            stack.widthAnchor.constraint(equalToConstant: 300),
        ])
        return stack
    }

    private static func bundleValue(_ key: String) -> String? {
        Bundle.main.object(forInfoDictionaryKey: key) as? String
    }
}
