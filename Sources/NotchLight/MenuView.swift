import ServiceManagement
import SwiftUI

struct MenuView: View {
    @Bindable var settings: LightSettings
    @State private var launchAtLogin = SMAppService.mainApp.status == .enabled
    @State private var showShapeSettings = false

    private var targetScreen: NSScreen? { NSScreen.lightTarget(preferredID: settings.screenID) }

    private var edrHeadroom: CGFloat {
        targetScreen?.maximumPotentialExtendedDynamicRangeColorComponentValue ?? 1
    }

    private var edrAvailable: Bool { edrHeadroom > 1.01 }

    private var edrDetail: String {
        guard edrAvailable else { return "Not supported on this display" }
        let headroom = Double(edrHeadroom).formatted(.number.precision(.fractionLength(0...1)))
        return "macOS can make the light up to \(headroom)× brighter than the rest"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            header

            Picker("Mode", selection: $settings.mode) {
                ForEach(LightMode.allCases) { mode in
                    Text(mode.title).tag(mode)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()

            VStack(spacing: 12) {
                SliderRow(
                    icon: "sun.max.fill", title: "Brightness",
                    value: $settings.brightness, range: LightSettings.brightnessRange,
                    valueText: "\(Int((settings.brightness * 100).rounded()))%"
                )
                temperatureRow
            }

            Divider()

            VStack(alignment: .leading, spacing: 10) {
                SectionTitle("Brighten only the light")
                OptionToggle(
                    "Boost light",
                    detail: "Backlight goes to full; everything else is dimmed back to how it looked before",
                    isOn: $settings.boostBacklight
                )
                SliderRow(
                    icon: "moon.fill", title: "Rest of screen",
                    value: $settings.restLevel, range: LightSettings.restLevelRange,
                    valueText: "\(Int((settings.restLevel * 100).rounded()))%"
                )
                Text("100% ≈ as before the light came on. Lower it to spill less light around you.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                OptionToggle("Extra brightness (EDR)", detail: edrDetail, isOn: $settings.edrBoost)
                    .disabled(!edrAvailable)
            }

            Divider()

            DisclosureGroup(isExpanded: $showShapeSettings) {
                VStack(spacing: 12) {
                    if settings.mode.showsNotch {
                        SliderRow(
                            icon: "arrow.left.and.right", title: "Notch width",
                            value: $settings.notchWidth, range: LightSettings.notchWidthRange,
                            valueText: "\(Int(settings.notchWidth)) pt"
                        )
                        SliderRow(
                            icon: "arrow.down.to.line", title: "Notch height",
                            value: $settings.notchHeight, range: LightSettings.notchHeightRange,
                            valueText: "\(Int(settings.notchHeight)) pt"
                        )
                    }
                    if settings.mode.showsRing {
                        SliderRow(
                            icon: "square.dashed", title: "Edge thickness",
                            value: $settings.ringThickness, range: LightSettings.ringThicknessRange,
                            valueText: "\(Int(settings.ringThickness)) pt"
                        )
                    }
                    SliderRow(
                        icon: "circle.dotted", title: "Softness",
                        value: $settings.softness, range: LightSettings.softnessRange,
                        valueText: "\(Int(settings.softness)) pt"
                    )
                }
                .padding(.top, 8)
            } label: {
                SectionTitle("Size & shape")
                    .contentShape(Rectangle())
                    .onTapGesture { withAnimation { showShapeSettings.toggle() } }
            }

            Divider()

            VStack(alignment: .leading, spacing: 9) {
                OptionToggle(
                    "Turn on with camera",
                    detail: "Lights up when any app starts the camera, off when it stops",
                    isOn: $settings.autoCamera
                )
                OptionToggle("Hide from screen sharing", isOn: $settings.hideFromScreenShare)
                OptionToggle(
                    "Cover the menu bar",
                    detail: "A bit more light, but menu bar icons end up behind it",
                    isOn: $settings.coverMenuBar
                )
                OptionToggle("Launch at login", isOn: launchAtLoginBinding)
            }

            if NSScreen.screens.count > 1 {
                Picker("Display", selection: $settings.screenID) {
                    Text("Automatic (camera display)").tag(CGDirectDisplayID(0))
                    ForEach(NSScreen.screens, id: \.displayID) { screen in
                        Text(screen.localizedName).tag(screen.displayID)
                    }
                }
                .font(.callout)
            }

            Divider()
            footer
        }
        .padding(16)
        .frame(width: 320)
        .background(PopoverLevelRaiser())
    }

    // MARK: - Sections

    private var header: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text("NotchLight").font(.headline)
                Text(settings.isOn ? "Light on" : "Light off")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Button {
                settings.isOn.toggle()
            } label: {
                Image(systemName: "power")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(settings.isOn ? Color.black.opacity(0.7) : Color.secondary)
                    .frame(width: 44, height: 44)
                    .background(Circle().fill(settings.isOn ? swatch(settings.temperature) : Color.primary.opacity(0.08)))
                    .shadow(color: settings.isOn ? swatch(settings.temperature).opacity(0.9) : .clear, radius: 10)
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .help("Toggle light  (⌃⌥⌘L)")
        }
    }

    private var temperatureRow: some View {
        VStack(alignment: .leading, spacing: 5) {
            SliderRow(
                icon: "thermometer.medium", title: "Color temperature",
                value: $settings.temperature, range: LightSettings.temperatureRange,
                step: 100, valueText: "\(Int(settings.temperature)) K"
            )
            Capsule()
                .fill(LinearGradient(
                    colors: stride(from: 2700.0, through: 7500.0, by: 600.0).map(swatch),
                    startPoint: .leading, endPoint: .trailing
                ))
                .frame(height: 4)
                .padding(.horizontal, 2)
            HStack {
                Text("Warm")
                Spacer()
                Text("Daylight")
            }
            .font(.caption2)
            .foregroundStyle(.secondary)
        }
    }

    private var footer: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 2) {
                Text("⌃⌥⌘L  toggle light")
                Text("⌃⌥⌘↑↓  brightness")
            }
            .font(.caption)
            .foregroundStyle(.secondary)
            Spacer()
            Button("Reset") { settings.resetToDefaults() }
            Button("Quit") { NSApp.terminate(nil) }
        }
        .controlSize(.small)
    }

    private var launchAtLoginBinding: Binding<Bool> {
        Binding(
            get: { launchAtLogin },
            set: { enabled in
                do {
                    if enabled {
                        try SMAppService.mainApp.register()
                    } else {
                        try SMAppService.mainApp.unregister()
                    }
                } catch {
                    NSLog("NotchLight: launch at login change failed: \(error)")
                }
                launchAtLogin = SMAppService.mainApp.status == .enabled
            }
        )
    }

    private func swatch(_ kelvin: Double) -> Color {
        let c = ColorTemperature.rgb(kelvin: kelvin)
        return Color(red: c.r, green: c.g, blue: c.b)
    }
}

// MARK: - Rows

private struct SliderRow: View {
    let icon: String
    let title: String
    @Binding var value: Double
    let range: ClosedRange<Double>
    var step: Double? = nil
    let valueText: String

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack {
                Label(title, systemImage: icon)
                Spacer()
                Text(valueText)
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
            }
            .font(.callout)

            if let step {
                Slider(value: $value, in: range, step: step)
            } else {
                Slider(value: $value, in: range)
            }
        }
        .controlSize(.small)
    }
}

private struct SectionTitle: View {
    let text: String
    init(_ text: String) { self.text = text }

    var body: some View {
        Text(text)
            .font(.caption.weight(.semibold))
            .foregroundStyle(.secondary)
            .textCase(.uppercase)
    }
}

private struct OptionToggle: View {
    let title: String
    let detail: String?
    @Binding var isOn: Bool

    init(_ title: String, detail: String? = nil, isOn: Binding<Bool>) {
        self.title = title
        self.detail = detail
        self._isOn = isOn
    }

    var body: some View {
        HStack(alignment: .center, spacing: 8) {
            VStack(alignment: .leading, spacing: 1) {
                Text(title).font(.callout)
                if let detail {
                    Text(detail)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 8)
            Toggle(title, isOn: $isOn)
                .labelsHidden()
                .toggleStyle(.switch)
                .controlSize(.mini)
        }
    }
}

/// Lifts the menu bar popover above the light windows so it is never covered.
private struct PopoverLevelRaiser: NSViewRepresentable {
    func makeNSView(context: Context) -> RaiserView { RaiserView() }
    func updateNSView(_ view: RaiserView, context: Context) { view.raise() }

    final class RaiserView: NSView {
        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            raise()
        }

        func raise() {
            window?.level = OverlayPanel.popoverLevel
        }
    }
}
