import Foundation

enum ColorTemperature {
    /// Approximate gamma-encoded sRGB colour (0...1) of a black body at `kelvin`
    /// (Tanner Helland's fit, good enough for 1000–40000 K).
    static func rgb(kelvin: Double) -> (r: Double, g: Double, b: Double) {
        let t = kelvin / 100
        let r: Double = t <= 66 ? 255 : 329.698727446 * pow(t - 60, -0.1332047592)
        let g: Double = t <= 66
            ? 99.4708025861 * log(t) - 161.1195681661
            : 288.1221695283 * pow(t - 60, -0.0755148492)
        let b: Double = t >= 66 ? 255 : (t <= 19 ? 0 : 138.5177312231 * log(t - 10) - 305.0447927307)

        func normalized(_ v: Double) -> Double { min(max(v, 0), 255) / 255 }
        return (normalized(r), normalized(g), normalized(b))
    }

    /// sRGB transfer function → linear light.
    static func linear(_ c: Double) -> Double {
        c <= 0.04045 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4)
    }
}
