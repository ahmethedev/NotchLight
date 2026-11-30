import CoreGraphics
import Darwin

/// Built-in display backlight control through the private DisplayServices
/// framework (the same calls the brightness keys end up in). Every call is
/// optional: if the framework or symbol is missing we just do nothing.
enum DisplayBrightness {
    private typealias GetBrightness = @convention(c) (CGDirectDisplayID, UnsafeMutablePointer<Float>) -> Int32
    private typealias SetBrightness = @convention(c) (CGDirectDisplayID, Float) -> Int32

    nonisolated(unsafe) private static let handle = dlopen(
        "/System/Library/PrivateFrameworks/DisplayServices.framework/DisplayServices", RTLD_LAZY
    )
    private static let getter: GetBrightness? = symbol("DisplayServicesGetBrightness")
    private static let setter: SetBrightness? = symbol("DisplayServicesSetBrightness")

    static func get(_ display: CGDirectDisplayID) -> Float? {
        guard let getter else { return nil }
        var value: Float = 0
        return getter(display, &value) == 0 ? value : nil
    }

    @discardableResult
    static func set(_ display: CGDirectDisplayID, _ value: Float) -> Bool {
        guard let setter else { return false }
        return setter(display, min(max(value, 0), 1)) == 0
    }

    private static func symbol<T>(_ name: String) -> T? {
        guard let handle, let pointer = dlsym(handle, name) else { return nil }
        return unsafeBitCast(pointer, to: T.self)
    }
}
