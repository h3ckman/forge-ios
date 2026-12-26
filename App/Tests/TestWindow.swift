// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import Testing
import UIKit
@testable import Forge

/// A view in a window of its own on the app's scene, with what a test types and presses in it.
@MainActor
struct TestWindow {
    private let window: UIWindow

    init(_ view: some View) async throws {
        let scene = try #require(UIApplication.shared.connectedScenes.first as? UIWindowScene)
        window = UIWindow(windowScene: scene)
        window.rootViewController = UIHostingController(rootView: view.environment(\.displayUnits, DisplayUnits(length: .millimeters)).appStores())
        window.makeKeyAndVisible()
        try await Snapshot.frames(20)
    }

    func close() {
        window.rootViewController = nil
        window.isHidden = true
    }

    /// Puts the keyboard away, as Done does.
    func endEditing() { window.endEditing(true) }

    var fields: [UITextField] { Self.fields(in: window) }
    /// The sizes' fields, which take only numbers.
    var sizeFields: [UITextField] { fields.filter { $0.keyboardType == .decimalPad } }

    /// Replaces what's in `field` by typing `text`, which stays in it: no Done, no other field.
    func type(_ text: String, in field: UITextField) async throws {
        #expect(field.becomeFirstResponder())
        try await Snapshot.frames(5)
        field.selectedTextRange = field.textRange(from: field.beginningOfDocument, to: field.endOfDocument)
        field.insertText(text)
        try await Snapshot.frames(5)
    }

    /// The button with this title in the bar of a page on top; `nil` is the X, which has none.
    func barButton(_ title: String?) throws -> UIBarButtonItem {
        var items: [UIBarButtonItem] = []
        for case let stack as UINavigationController in Self.controllers(under: try #require(window.rootViewController)) {
            guard let bar = stack.topViewController?.navigationItem else { continue }
            for group in bar.leadingItemGroups + bar.trailingItemGroups { items += group.barButtonItems }
        }
        return try #require(items.first { $0.title == title }, "in \(items.map { $0.title ?? "-" })")
    }

    /// The buttons of the alert that's up, in order; none without one.
    var alertButtons: [String] {
        guard let root = window.rootViewController else { return [] }
        return Self.controllers(under: root).compactMap { $0 as? UIAlertController }.first?.actions.compactMap(\.title) ?? []
    }

    /// The subtitle of the page on top.
    var subtitle: String? {
        guard let root = window.rootViewController else { return nil }
        let stacks = Self.controllers(under: root).compactMap { $0 as? UINavigationController }
        return stacks.last?.topViewController?.navigationItem.subtitle
    }

    private static func fields(in view: UIView) -> [UITextField] {
        ((view as? UITextField).map { [$0] } ?? []) + view.subviews.flatMap { fields(in: $0) }
    }

    private static func controllers(under controller: UIViewController) -> [UIViewController] {
        [controller] + (controller.children + [controller.presentedViewController].compactMap(\.self)).flatMap { controllers(under: $0) }
    }
}
