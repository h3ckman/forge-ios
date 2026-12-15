// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

/// The switches in Tune, the sheet the bar opens (its name is `EnvironmentSheet.title`). Everything applies live, to every page, entry and sheet:
/// SwiftUI's environment for the views, and the window scene's traits for what UIKit draws
/// (bars, presentations), so the whole app follows. Each switch remembers its value; Reset to
/// Device puts everything back.
@Observable @MainActor final class GallerySettings {
    enum Appearance: String, CaseIterable, Identifiable {
        case light, dark, device
        var id: String { rawValue }
        var name: LocalizedStringResource {
            switch self {
            case .light: "Light"
            case .dark: "Dark"
            case .device: "Device"
            }
        }
        var colorScheme: ColorScheme? {
            switch self {
            case .light: .light
            case .dark: .dark
            case .device: nil
            }
        }
    }

    enum Theme: String, CaseIterable, Identifiable {
        case system, thingforge
        var id: String { rawValue }
        var name: LocalizedStringResource { self == .system ? "System" : "Thingforge" }
        /// ForgeUI's theme of this kind.
        var kind: ForgeTheme.Kind { self == .system ? .system : .thingforge }
    }

    enum Contrast: String, CaseIterable, Identifiable {
        case device, standard, increased
        var id: String { rawValue }
        var name: LocalizedStringResource {
            switch self {
            case .device: "Device"
            case .standard: "Standard"
            case .increased: "Increased"
            }
        }
    }

    enum Direction: String, CaseIterable, Identifiable {
        case device, leftToRight, rightToLeft
        var id: String { rawValue }
        var name: LocalizedStringResource {
            switch self {
            case .device: "Device"
            case .leftToRight: "Left to right"
            case .rightToLeft: "Right to left"
            }
        }
    }

    /// How wide the stage is on iPad, to test an entry's narrower layouts in a big window.
    enum StageWidth: String, CaseIterable, Identifiable {
        case full, compact, regular
        var id: String { rawValue }
        var name: LocalizedStringResource {
            switch self {
            case .full: "Full"
            case .compact: "Compact"
            case .regular: "Regular"
            }
        }
        /// The stage's width: under the medium breakpoint for Compact, at the expanded one for
        /// Regular (Thingforge's layout tokens, forge D-25).
        var width: CGFloat? {
            switch self {
            case .full: nil
            case .compact: WorkspaceLayout.mediumMinWidth * 2 / 3
            case .regular: WorkspaceLayout.expandedMinWidth
            }
        }
    }

    var appearance: Appearance { didSet { save() } }
    var theme: Theme { didSet { save() } }
    /// The complexion candidate; its colors apply in the Thingforge theme, its type and density in both.
    var complexion: Complexion { didSet { save() } }
    /// nil follows the device.
    var textSize: DynamicTypeSize? { didSet { save() } }
    var contrast: Contrast { didSet { save() } }
    var direction: Direction { didSet { save() } }
    var language: SampleLanguage { didSet { save() } }
    var stageWidth: StageWidth { didSet { save() } }
    /// Our own animations' speed: 1 as designed, from Slow (0.2) to twice; native motion follows
    /// the device.
    var motionSpeed: Double { didSet { save() } }
    /// Play our animations' Reduce Motion versions. The device's Reduce Motion always wins too.
    var motionReduced: Bool { didSet { save() } }
    var lengthUnit: LengthUnit { didSet { save() } }
    var temperatureUnit: TemperatureUnit { didSet { save() } }
    /// Number, date and time formats, apart from the sample language.
    var region: SampleRegion { didSet { save() } }
    var sampleDensity: SampleDensity { didSet { save() } }
    /// Entries show their offline state, and the sample printers are unreachable.
    var offline: Bool { didSet { save() } }
    /// A color vision deficiency simulated over the whole window.
    var colorVision: ColorVision { didSet { save() } }

    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        let read = { (key: String) in defaults.string(forKey: "environment.\(key)") ?? "" }
        appearance = Appearance(rawValue: read("appearance")) ?? .device
        theme = Theme(rawValue: read("theme")) ?? .thingforge
        complexion = Complexion.named(read("complexion")) ?? .standard
        textSize = DynamicTypeSize.allCases.first { "\($0)" == read("textSize") }
        contrast = Contrast(rawValue: read("contrast")) ?? .device
        direction = Direction(rawValue: read("direction")) ?? .device
        language = SampleLanguage(rawValue: read("language")) ?? .english
        stageWidth = StageWidth(rawValue: read("stageWidth")) ?? .full
        motionSpeed = Double(read("motionSpeed")) ?? 1
        motionReduced = read("motionReduced") == "true"
        lengthUnit = LengthUnit(rawValue: read("lengthUnit")) ?? .millimeters
        temperatureUnit = TemperatureUnit(rawValue: read("temperatureUnit")) ?? .celsius
        region = SampleRegion(rawValue: read("region")) ?? .device
        sampleDensity = SampleDensity(rawValue: read("sampleDensity")) ?? .typical
        offline = read("offline") == "true"
        colorVision = ColorVision(rawValue: read("colorVision")) ?? .none
    }

    /// Everything as the device has it.
    var isDevice: Bool {
        appearance == .device && theme == .thingforge && complexion == .standard && textSize == nil && contrast == .device && direction == .device
            && language == .english && stageWidth == .full && motionSpeed == 1 && !motionReduced
            && lengthUnit == .millimeters && temperatureUnit == .celsius && region == .device && sampleDensity == .typical
            && !offline && colorVision == .none
    }

    func resetToDevice() {
        appearance = .device
        theme = .thingforge
        complexion = .standard
        textSize = nil
        contrast = .device
        direction = .device
        language = .english
        stageWidth = .full
        motionSpeed = 1
        motionReduced = false
        lengthUnit = .millimeters
        temperatureUnit = .celsius
        region = .device
        sampleDensity = .typical
        offline = false
        colorVision = .none
    }

    /// The theme and complexion everything is drawn in.
    var forgeTheme: ForgeTheme { .of(theme.kind, complexion) }

    /// The tint the theme sets: nil (iOS's own) for System, the complexion's otherwise.
    var tint: Color? { forgeTheme.accent }

    /// The sample data's conditions, for `\.sampleConditions` and `EntryContext`.
    var sampleConditions: SampleConditions {
        SampleConditions(density: sampleDensity, length: lengthUnit, temperature: temperatureUnit, region: region.locale,
                         offline: offline)
    }

    /// The layout direction the switches ask for, or nil to follow the device. Arabic sample
    /// text reads right to left on its own.
    var layoutDirection: LayoutDirection? {
        switch direction {
        case .device: language.isRightToLeft ? .rightToLeft : nil
        case .leftToRight: .leftToRight
        case .rightToLeft: .rightToLeft
        }
    }

    /// The Tune bar's summary, such as "Dark · Thingforge · AX2".
    var summary: String {
        var parts: [String] = []
        parts.append(String(localized: appearance.name))
        parts.append(String(localized: theme.name))
        parts.append(String(localized: complexion.name))
        if let textSize { parts.append(textSize.shortName) }
        if contrast == .increased { parts.append(String(localized: "Contrast")) }
        if layoutDirection == .rightToLeft { parts.append(String(localized: "RTL")) }
        if language != .english { parts.append(String(localized: language.shortName)) }
        if motionSpeed != 1 || motionReduced {
            parts.append(String(localized: MotionPolicy(speed: motionSpeed, reduced: motionReduced).name))
        }
        if stageWidth != .full { parts.append(String(localized: stageWidth.name)) }
        if lengthUnit != .millimeters { parts.append(String(localized: lengthUnit.name)) }
        if temperatureUnit != .celsius { parts.append(String(localized: temperatureUnit.name)) }
        if region != .device { parts.append(region.shortName) }
        if sampleDensity != .typical { parts.append(String(localized: sampleDensity.name)) }
        if offline { parts.append(String(localized: "Offline")) }
        if colorVision != .none { parts.append(String(localized: colorVision.name)) }
        return parts.joined(separator: " · ")
    }

    private func save() {
        let values: [String: String] = [
            "appearance": appearance.rawValue, "theme": theme.rawValue, "complexion": complexion.id, "textSize": textSize.map { "\($0)" } ?? "",
            "contrast": contrast.rawValue, "direction": direction.rawValue, "language": language.rawValue,
            "stageWidth": stageWidth.rawValue, "motionSpeed": String(motionSpeed), "motionReduced": String(motionReduced),
            "lengthUnit": lengthUnit.rawValue, "temperatureUnit": temperatureUnit.rawValue, "region": region.rawValue,
            "sampleDensity": sampleDensity.rawValue, "offline": String(offline), "colorVision": colorVision.rawValue,
        ]
        for (key, value) in values { defaults.set(value, forKey: "environment.\(key)") }
    }
}

extension MotionPolicy {
    /// "Reduced", "Slow", "Normal", or the speed: "0.5×".
    var name: LocalizedStringResource {
        if reduced { return "Reduced" }
        if speed == 0 { return "Instant" }
        if speed == 1 { return "Normal" }
        if speed == MotionPolicy.slowSpeed { return "Slow" }
        return "\(speed.formatted(.number.precision(.fractionLength(0...2))))×"
    }
}

extension DynamicTypeSize {
    /// Short names for the Tune bar and the text size slider.
    var shortName: String {
        switch self {
        case .xSmall: "XS"
        case .small: "S"
        case .medium: "M"
        case .large: "L"
        case .xLarge: "XL"
        case .xxLarge: "XXL"
        case .xxxLarge: "XXXL"
        case .accessibility1: "AX1"
        case .accessibility2: "AX2"
        case .accessibility3: "AX3"
        case .accessibility4: "AX4"
        case .accessibility5: "AX5"
        @unknown default: "?"
        }
    }

    var name: LocalizedStringResource {
        switch self {
        case .xSmall: "Extra Small"
        case .small: "Small"
        case .medium: "Medium"
        case .large: "Large (default)"
        case .xLarge: "Extra Large"
        case .xxLarge: "Extra Extra Large"
        case .xxxLarge: "Extra Extra Extra Large"
        case .accessibility1: "Accessibility 1"
        case .accessibility2: "Accessibility 2"
        case .accessibility3: "Accessibility 3"
        case .accessibility4: "Accessibility 4"
        case .accessibility5: "Accessibility 5"
        @unknown default: "Unknown"
        }
    }
}

extension EnvironmentValues {
    /// The window's horizontal size class, passed into sheets: inside a form sheet on iPad the
    /// size class reads compact, but switches like stage Width depend on the window.
    @Entry var windowSizeClass: UserInterfaceSizeClass? = nil
    /// The sample language Tune picked; entries read it through `EntryContext`.
    @Entry var sampleLanguage: SampleLanguage = .english
    /// The stage width Tune picked.
    @Entry var stageWidth: GallerySettings.StageWidth = .full
}
