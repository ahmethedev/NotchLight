import AppKit

/// Borderless, click-through panel that floats above everything, including
/// the menu bar and full-screen meeting apps.
final class OverlayPanel: NSPanel {
    /// Darkens the rest of the screen; sits just under the light.
    static let dimLevel = NSWindow.Level(rawValue: NSWindow.Level.screenSaver.rawValue - 1)
    static let lightLevel = NSWindow.Level.screenSaver
    /// The menu bar popover is raised above the light so it stays usable.
    static let popoverLevel = NSWindow.Level(rawValue: NSWindow.Level.screenSaver.rawValue + 1)

    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }

    /// Must be created at its real size: a panel created with a zero-sized
    /// content rect never gets EDR headroom from the window server.
    static func make(frame: NSRect, level: NSWindow.Level) -> OverlayPanel {
        let panel = OverlayPanel(
            contentRect: frame,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.ignoresMouseEvents = true
        panel.level = level
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        panel.isReleasedWhenClosed = false
        panel.hidesOnDeactivate = false
        panel.animationBehavior = .none
        panel.alphaValue = 0
        return panel
    }
}

/// One overlay surface (a light, or the dimmer) with fade in/out.
@MainActor
final class OverlayWindow<Content: NSView> {
    let content: Content
    private let panel: OverlayPanel
    private(set) var isShown = false

    init(frame: NSRect, level: NSWindow.Level, content: Content) {
        self.content = content
        self.panel = OverlayPanel.make(frame: frame, level: level)
        panel.contentView = content
    }

    func show(frame: NSRect, hiddenFromCapture: Bool) {
        if panel.frame != frame {
            panel.setFrame(frame, display: false)
            content.needsDisplay = true
        }
        panel.sharingType = hiddenFromCapture ? .none : .readOnly

        guard !isShown else { return }
        isShown = true
        if !panel.isVisible { panel.alphaValue = 0 }
        content.needsDisplay = true
        panel.orderFrontRegardless()
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.25
            self.panel.animator().alphaValue = 1
        }
    }

    func hide(animated: Bool = true) {
        guard isShown else { return }
        isShown = false
        guard animated else {
            panel.orderOut(nil)
            return
        }
        NSAnimationContext.runAnimationGroup({ context in
            context.duration = 0.25
            self.panel.animator().alphaValue = 0
        }, completionHandler: { [weak self] in
            MainActor.assumeIsolated {
                guard let self, !self.isShown else { return }
                self.panel.orderOut(nil)
            }
        })
    }
}

/// Plain black layer whose opacity sets how much the rest of the screen dims.
final class DimView: NSView {
    var amount: CGFloat = 0 {
        didSet { layer?.backgroundColor = NSColor.black.withAlphaComponent(amount).cgColor }
    }

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        layer?.backgroundColor = NSColor.clear.cgColor
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }
}
