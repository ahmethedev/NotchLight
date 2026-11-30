import Foundation
import Observation

enum LightMode: String, CaseIterable, Identifiable {
    case notch
    case ring
    case both

    var id: String { rawValue }

    var title: String {
        switch self {
        case .notch: return "Notch"
        case .ring: return "Edges"
        case .both: return "Both"
        }
    }

    var showsNotch: Bool { self != .ring }
    var showsRing: Bool { self != .notch }
}

@MainActor
@Observable
final class LightSettings {
    static let shared = LightSettings()

    static let brightnessRange: ClosedRange<Double> = 0.05...1
    static let temperatureRange: ClosedRange<Double> = 2700...7500
    static let notchWidthRange: ClosedRange<Double> = 200...1000
    static let notchHeightRange: ClosedRange<Double> = 10...400
    static let ringThicknessRange: ClosedRange<Double> = 6...400
    static let softnessRange: ClosedRange<Double> = 0...160
    static let restLevelRange: ClosedRange<Double> = 0.05...1

    private enum Default {
        static let mode = LightMode.notch
        static let brightness = 1.0
        static let temperature = 5000.0
        static let notchWidth = 460.0
        static let notchHeight = 110.0
        static let ringThickness = 70.0
        static let softness = 50.0
        static let edrBoost = true
        static let boostBacklight = true
        static let restLevel = 1.0
        static let autoCamera = false
        static let hideFromScreenShare = true
        static let coverMenuBar = false
    }

    private enum Key: String {
        case mode, brightness, temperature, notchWidth, notchHeight, ringThickness, softness
        case edrBoost, boostBacklight, restLevel, autoCamera, hideFromScreenShare, coverMenuBar, screenID
    }

    /// Not persisted on purpose: the light always starts switched off.
    var isOn = false

    var mode: LightMode { didSet { store(mode.rawValue, .mode) } }
    /// Perceptual light level, 0.05...1.
    var brightness: Double { didSet { store(brightness, .brightness) } }
    /// Colour temperature in Kelvin.
    var temperature: Double { didSet { store(temperature, .temperature) } }
    /// Width of the lit area around the notch, in points.
    var notchWidth: Double { didSet { store(notchWidth, .notchWidth) } }
    /// How far the notch light reaches down (below the menu bar unless it
    /// covers it), in points.
    var notchHeight: Double { didSet { store(notchHeight, .notchHeight) } }
    /// Solid band width of the screen-edge light, in points.
    var ringThickness: Double { didSet { store(ringThickness, .ringThickness) } }
    /// Length of the soft fade at the inner edge of the light, in points.
    var softness: Double { didSet { store(softness, .softness) } }
    /// Push the light past SDR white on displays with EDR headroom (XDR etc.).
    var edrBoost: Bool { didSet { store(edrBoost, .edrBoost) } }
    /// Raise the backlight to 100% for the light, and dim everything else so
    /// the rest of the screen still looks as bright as it did before.
    var boostBacklight: Bool { didSet { store(boostBacklight, .boostBacklight) } }
    /// How bright everything except the light looks, relative to before the
    /// light came on (1 = unchanged). Lower means less light spill.
    var restLevel: Double { didSet { store(restLevel, .restLevel) } }
    /// Turn the light on/off automatically when any camera starts/stops.
    var autoCamera: Bool { didSet { store(autoCamera, .autoCamera) } }
    var hideFromScreenShare: Bool { didSet { store(hideFromScreenShare, .hideFromScreenShare) } }
    /// Let the light run over the menu bar too (hides menus/icons behind it).
    var coverMenuBar: Bool { didSet { store(coverMenuBar, .coverMenuBar) } }
    /// 0 = automatic (the built-in display, where the camera is).
    var screenID: UInt32 { didSet { store(Int(screenID), .screenID) } }

    private init() {
        mode = LightMode(rawValue: UserDefaults.standard.string(forKey: Key.mode.rawValue) ?? "") ?? Default.mode
        brightness = Self.read(.brightness, Default.brightness)
        temperature = Self.read(.temperature, Default.temperature)
        notchWidth = Self.read(.notchWidth, Default.notchWidth)
        notchHeight = Self.read(.notchHeight, Default.notchHeight)
        ringThickness = Self.read(.ringThickness, Default.ringThickness)
        softness = Self.read(.softness, Default.softness)
        edrBoost = Self.read(.edrBoost, Default.edrBoost)
        boostBacklight = Self.read(.boostBacklight, Default.boostBacklight)
        restLevel = Self.read(.restLevel, Default.restLevel)
        autoCamera = Self.read(.autoCamera, Default.autoCamera)
        hideFromScreenShare = Self.read(.hideFromScreenShare, Default.hideFromScreenShare)
        coverMenuBar = Self.read(.coverMenuBar, Default.coverMenuBar)
        screenID = UInt32(clamping: Self.read(.screenID, 0))
    }

    func resetToDefaults() {
        mode = Default.mode
        brightness = Default.brightness
        temperature = Default.temperature
        notchWidth = Default.notchWidth
        notchHeight = Default.notchHeight
        ringThickness = Default.ringThickness
        softness = Default.softness
        edrBoost = Default.edrBoost
        boostBacklight = Default.boostBacklight
        restLevel = Default.restLevel
        hideFromScreenShare = Default.hideFromScreenShare
        coverMenuBar = Default.coverMenuBar
    }

    /// Reads every property so `withObservationTracking` registers all of them.
    func touchAll() {
        _ = (isOn, mode, brightness, temperature, notchWidth, notchHeight, ringThickness, softness)
        _ = (edrBoost, boostBacklight, restLevel, autoCamera, hideFromScreenShare, coverMenuBar, screenID)
    }

    private static func read<T>(_ key: Key, _ fallback: T) -> T {
        UserDefaults.standard.object(forKey: key.rawValue) as? T ?? fallback
    }

    private func store(_ value: Any, _ key: Key) {
        UserDefaults.standard.set(value, forKey: key.rawValue)
    }
}
