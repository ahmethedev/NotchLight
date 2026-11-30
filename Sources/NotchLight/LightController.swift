import AppKit
import Carbon.HIToolbox
import Observation

/// Owns the light windows and keeps them in sync with `LightSettings`.
@MainActor
final class LightController {
    static let shared = LightController()

    private let settings = LightSettings.shared
    private let camera = CameraMonitor()
    private var notch: OverlayWindow<LightView>?
    private var ring: OverlayWindow<LightView>?
    /// Darkens everything except the light (the "rest of the screen").
    private var dimmer: OverlayWindow<DimView>?
    private var screenObserver: NSObjectProtocol?
    private var started = false

    /// Backlight level to go back to when the light switches off.
    private var savedBrightness: (display: CGDirectDisplayID, level: Float)?
    private var brightnessRamp: Task<Void, Never>?
    /// True when the camera turned the light on, so the camera may turn it off again.
    private var lightWasAutoEnabled = false
    private var signalSources: [DispatchSourceSignal] = []

    /// Survives a crash, so the next launch can undo a backlight boost.
    private static let pendingRestoreKey = "pendingBrightnessRestore"

    private init() {}

    func start() {
        guard !started else { return }
        started = true

        restoreBrightnessLeftOverFromLastRun()
        installTerminationSignalHandlers()

        camera.onChange = { [weak self] running in self?.cameraStateChanged(running) }

        let modifiers = controlKey | optionKey | cmdKey
        HotKeyCenter.shared.register(keyCode: kVK_ANSI_L, modifiers: modifiers) { [weak self] in
            self?.settings.isOn.toggle()
        }
        HotKeyCenter.shared.register(keyCode: kVK_UpArrow, modifiers: modifiers) { [weak self] in
            self?.nudgeBrightness(by: 0.1)
        }
        HotKeyCenter.shared.register(keyCode: kVK_DownArrow, modifiers: modifiers) { [weak self] in
            self?.nudgeBrightness(by: -0.1)
        }

        screenObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.apply() }
        }

        observeSettings()
        apply()
    }

    /// Called on quit: put the display back the way we found it.
    func shutdown() {
        notch?.hide(animated: false)
        ring?.hide(animated: false)
        dimmer?.hide(animated: false)
        restoreScreenBrightness(animated: false)
    }

    // MARK: - Settings → windows

    private func observeSettings() {
        withObservationTracking {
            settings.touchAll()
        } onChange: { [weak self] in
            Task { @MainActor [weak self] in
                self?.apply()
                self?.observeSettings()
            }
        }
    }

    private func apply() {
        if settings.autoCamera {
            camera.start()
        } else {
            camera.stop()
            lightWasAutoEnabled = false
        }

        guard settings.isOn, let screen = NSScreen.lightTarget(preferredID: settings.screenID) else {
            if !settings.isOn { lightWasAutoEnabled = false }
            notch?.hide()
            ring?.hide()
            dimmer?.hide()
            restoreScreenBrightness(animated: true)
            return
        }

        let color = lightColor(for: screen)
        let hidden = settings.hideFromScreenShare

        if settings.mode.showsNotch {
            let layout = notchLayout(on: screen, color: color)
            showLight(&notch, frame: layout.frame, params: layout.params, hiddenFromCapture: hidden)
        } else {
            notch?.hide()
        }

        if settings.mode.showsRing {
            let layout = ringLayout(on: screen, color: color)
            showLight(&ring, frame: layout.frame, params: layout.params, hiddenFromCapture: hidden)
        } else {
            ring?.hide()
        }

        if settings.boostBacklight {
            boostScreenBrightness(on: screen)
        } else {
            restoreScreenBrightness(animated: true)
        }

        // Only the light should get brighter. If the backlight was raised from
        // level b, scaling everything else by b (in gamma space, like the
        // brightness slider) makes it look as bright as before; restLevel
        // dims it further on top of that.
        let compensation = savedBrightness.map { Double($0.level) } ?? 1
        let dimAmount = 1 - settings.restLevel * compensation
        if dimAmount > 0.01 {
            if dimmer == nil {
                dimmer = OverlayWindow(frame: screen.frame, level: OverlayPanel.dimLevel, content: DimView(frame: .zero))
            }
            dimmer?.content.amount = dimAmount
            dimmer?.show(frame: screen.frame, hiddenFromCapture: hidden)
        } else {
            dimmer?.hide()
        }
    }

    private func showLight(
        _ window: inout OverlayWindow<LightView>?, frame: NSRect, params: LightParams, hiddenFromCapture: Bool
    ) {
        if window == nil {
            guard let view = LightView(params: params) else { return }
            window = OverlayWindow(frame: frame, level: OverlayPanel.lightLevel, content: view)
        }
        window?.content.params = params
        window?.show(frame: frame, hiddenFromCapture: hiddenFromCapture)
    }

    private func notchLayout(on screen: NSScreen, color: SIMD3<Float>) -> (frame: NSRect, params: LightParams) {
        let soft = CGFloat(settings.softness)
        let cover = settings.coverMenuBar
        // By default the light hangs just below the menu bar so menus and
        // status icons near the centre stay visible. When it covers the menu
        // bar it stays wider than the camera housing to wrap around it.
        let top = screen.frame.maxY - (cover ? 0 : screen.menuBarHeight)
        let minWidth = cover ? (screen.hardwareNotchWidth ?? 0) + 40 : 60
        let width = min(max(CGFloat(settings.notchWidth), minWidth), screen.frame.width)
        let height = (cover ? screen.menuBarHeight : 0) + CGFloat(settings.notchHeight)

        let frame = NSRect(
            x: screen.frame.midX - width / 2 - soft,
            y: top - height - soft,
            width: width + soft * 2,
            height: height + soft
        )
        let params = LightParams(
            shape: .notch,
            color: color,
            softness: soft,
            radius: min(28, height * 0.45),
            boxSize: CGSize(width: width, height: height)
        )
        return (frame, params)
    }

    private func ringLayout(on screen: NSScreen, color: SIMD3<Float>) -> (frame: NSRect, params: LightParams) {
        var frame = screen.frame
        if !settings.coverMenuBar {
            frame.size.height -= screen.menuBarHeight
        }
        let thickness = min(CGFloat(settings.ringThickness), min(frame.width, frame.height) / 2)
        let params = LightParams(
            shape: .ring,
            color: color,
            thickness: thickness,
            softness: CGFloat(settings.softness),
            radius: min(40, 12 + thickness * 0.4)
        )
        return (frame, params)
    }

    private func lightColor(for screen: NSScreen) -> SIMD3<Float> {
        let rgb = ColorTemperature.rgb(kelvin: settings.temperature)
        // Square the slider value so it feels even to the eye.
        var gain = settings.brightness * settings.brightness
        if settings.edrBoost {
            // Values above 1.0 light up past SDR white; macOS clips them to
            // whatever headroom the display has right now.
            gain *= min(max(Double(screen.maximumPotentialExtendedDynamicRangeColorComponentValue), 1), 8)
        }
        return SIMD3(
            Float(ColorTemperature.linear(rgb.r) * gain),
            Float(ColorTemperature.linear(rgb.g) * gain),
            Float(ColorTemperature.linear(rgb.b) * gain)
        )
    }

    private func nudgeBrightness(by delta: Double) {
        let range = LightSettings.brightnessRange
        settings.brightness = min(max(settings.brightness + delta, range.lowerBound), range.upperBound)
        if !settings.isOn { settings.isOn = true }
    }

    // MARK: - Camera

    private func cameraStateChanged(_ running: Bool) {
        guard settings.autoCamera else { return }
        if running, !settings.isOn {
            settings.isOn = true
            lightWasAutoEnabled = true
        } else if !running, settings.isOn, lightWasAutoEnabled {
            settings.isOn = false
            lightWasAutoEnabled = false
        }
    }

    // MARK: - Display backlight

    private func boostScreenBrightness(on screen: NSScreen) {
        let display = screen.displayID
        if savedBrightness?.display == display { return }
        restoreScreenBrightness(animated: false)
        guard let current = DisplayBrightness.get(display) else { return }
        savedBrightness = (display, current)
        UserDefaults.standard.set(["display": Int(display), "level": Double(current)], forKey: Self.pendingRestoreKey)
        rampBrightness(display, to: 1)
    }

    private func restoreScreenBrightness(animated: Bool) {
        guard let saved = savedBrightness else { return }
        savedBrightness = nil
        UserDefaults.standard.removeObject(forKey: Self.pendingRestoreKey)
        if animated {
            rampBrightness(saved.display, to: saved.level)
        } else {
            brightnessRamp?.cancel()
            DisplayBrightness.set(saved.display, saved.level)
        }
    }

    private func restoreBrightnessLeftOverFromLastRun() {
        guard let pending = UserDefaults.standard.dictionary(forKey: Self.pendingRestoreKey),
              let display = pending["display"] as? Int,
              let level = pending["level"] as? Double else { return }
        UserDefaults.standard.removeObject(forKey: Self.pendingRestoreKey)
        DisplayBrightness.set(CGDirectDisplayID(clamping: display), Float(level))
    }

    /// `kill`/`pkill` skip `applicationWillTerminate`, so catch them too.
    private func installTerminationSignalHandlers() {
        for sig in [SIGTERM, SIGINT, SIGHUP] {
            signal(sig, SIG_IGN)
            let source = DispatchSource.makeSignalSource(signal: sig, queue: .main)
            source.setEventHandler {
                MainActor.assumeIsolated { LightController.shared.shutdown() }
                exit(0)
            }
            source.resume()
            signalSources.append(source)
        }
    }

    private func rampBrightness(_ display: CGDirectDisplayID, to target: Float) {
        brightnessRamp?.cancel()
        let start = DisplayBrightness.get(display) ?? target
        brightnessRamp = Task { @MainActor in
            let steps = 12
            for step in 1...steps {
                if Task.isCancelled { return }
                DisplayBrightness.set(display, start + (target - start) * Float(step) / Float(steps))
                try? await Task.sleep(for: .milliseconds(20))
            }
        }
    }
}
