import AppKit

extension NSScreen {
    var displayID: CGDirectDisplayID {
        (deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value ?? 0
    }

    var isBuiltIn: Bool { CGDisplayIsBuiltin(displayID) != 0 }

    /// Height of the menu bar (or the notch strip when the menu bar auto-hides).
    var menuBarHeight: CGFloat {
        max(frame.maxY - visibleFrame.maxY, safeAreaInsets.top)
    }

    /// Width of the camera housing, if this screen has one.
    var hardwareNotchWidth: CGFloat? {
        guard safeAreaInsets.top > 0,
              let left = auxiliaryTopLeftArea,
              let right = auxiliaryTopRightArea else { return nil }
        return frame.width - left.width - right.width
    }

    /// The screen the light should go on: the chosen one, otherwise the
    /// built-in display (that's where the camera is), otherwise the main one.
    static func lightTarget(preferredID: CGDirectDisplayID) -> NSScreen? {
        if preferredID != 0, let match = screens.first(where: { $0.displayID == preferredID }) {
            return match
        }
        return screens.first(where: \.isBuiltIn) ?? main ?? screens.first
    }
}
