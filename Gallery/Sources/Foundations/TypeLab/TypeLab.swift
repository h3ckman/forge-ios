// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI
import UIKit

/// Foundations › Type's lab: type overrides, for all text or one role, that apply live to
/// every entry, page and scene when they're on. The overrides are ForgeUI's `TextOverride`,
/// the same values a complexion will carry, so what's tried here is what ships.
@Observable @MainActor final class TypeLab {
    /// What the lab's controls change: all text, or one role's.
    enum Scope: Hashable, Sendable {
        case all
        case role(TextRole)
    }

    /// Whether the overrides reach the whole Gallery, not just the lab's preview.
    var isApplied = false
    var scope: Scope = .all
    var all = TextOverride()
    var roles: [TextRole: TextOverride] = [:]

    /// The override the controls edit, for the current scope.
    var current: TextOverride {
        get { override(for: scope) }
        set {
            switch scope {
            case .all: all = newValue
            case .role(let role): roles[role] = newValue.isEmpty ? nil : newValue
            }
        }
    }

    func override(for scope: Scope) -> TextOverride {
        switch scope {
        case .all: all
        case .role(let role): roles[role] ?? TextOverride()
        }
    }

    /// Whether the lab changes nothing anywhere.
    var isEmpty: Bool { all.isEmpty && roles.values.allSatisfy(\.isEmpty) }

    /// How many values the lab sets, across every scope.
    var count: Int { all.count + roles.values.map(\.count).reduce(0, +) }

    func reset(_ scope: Scope) {
        switch scope {
        case .all: all = TextOverride()
        case .role(let role): roles[role] = nil
        }
    }

    func resetAll() {
        all = TextOverride()
        roles = [:]
    }

    /// Changes whenever what the lab applies to the Gallery changes, for caches of drawn views
    /// (whole-screen pictures) to key on.
    var signature: String {
        guard isApplied, !isEmpty else { return "type-as-designed" }
        let roles = TextRole.allCases.compactMap { role in self.roles[role].map { "\(role.rawValue)=\($0)" } }
        return (["all=\(all)"] + roles).joined(separator: "|")
    }

    /// Font families the lab offers beyond the system's own designs: Apple's, installed with
    /// iOS, read from the system so a missing one never shows. Nothing is bundled.
    static let families: [String] = {
        let installed = Set(UIFont.familyNames)
        return ["Avenir Next", "Helvetica Neue", "Georgia", "Palatino", "Baskerville", "Didot", "Futura", "Gill Sans",
                "Optima", "American Typewriter", "Menlo", "Courier New"].filter(installed.contains)
    }()

    /// A text style's size at the default text size, read from the system rather than copied.
    static func pointSize(_ style: UIFont.TextStyle) -> Double {
        UIFont.preferredFont(forTextStyle: style, compatibleWith: UITraitCollection(preferredContentSizeCategory: .large)).pointSize
    }
}

extension View {
    /// Applies the Type lab's overrides, when they're on. Its structure doesn't change when
    /// they turn on or off, so nothing under it loses its state.
    func typeLab(_ lab: TypeLab) -> some View {
        modifier(TypeLabModifier(lab: lab))
    }

    /// Keeps this view's text as designed under the Type lab's overrides, so the lab's own
    /// controls stay usable whatever is being tried.
    func typeAsDesigned() -> some View {
        modifier(AsDesigned())
    }
}

extension EnvironmentValues {
    /// The text size before the Type lab's limits, for the views that keep their type as designed.
    @Entry var typeSizeOutsideLab: DynamicTypeSize? = nil
}

private struct TypeLabModifier: ViewModifier {
    let lab: TypeLab
    @Environment(\.dynamicTypeSize) private var typeSize
    /// The complexion's overrides, set above by the theme; the lab's go on top of them.
    @Environment(\.textOverrides) private var complexion

    func body(content: Content) -> some View {
        content
            .textOverrides(lab.isApplied ? complexion.merging(lab.roles) { $0.merging($1) } : complexion,
                           all: lab.isApplied ? lab.all : TextOverride())
            .environment(\.typeSizeOutsideLab, typeSize)
    }
}

/// Puts back what an override for all text sets through the environment: SwiftUI's own
/// starting values, and the text size from outside the lab.
private struct AsDesigned: ViewModifier {
    @Environment(\.typeSizeOutsideLab) private var typeSize

    func body(content: Content) -> some View {
        let typeSize = typeSize
        content
            .textOverrides([:])
            .font(nil)
            .lineSpacing(0)
            .textCase(nil)
            .lineLimit(nil)
            .truncationMode(.tail)
            .multilineTextAlignment(.leading)
            .minimumScaleFactor(1)
            .transformEnvironment(\.dynamicTypeSize) { if let typeSize { $0 = typeSize } }
    }
}
