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

    var fields: [UITextField] { Self.views(in: window).compactMap { $0 as? UITextField } }
    /// The sizes' fields on screen, from the top; they take only numbers.
    var sizeFields: [UITextField] {
        func top(_ field: UITextField) -> CGFloat { field.convert(field.bounds, to: window).minY }
        return fields.filter { $0.keyboardType == .decimalPad && window.bounds.contains(CGPoint(x: 0, y: top($0))) }.sorted { top($0) < top($1) }
    }

    /// Replaces what's in `field` by typing `text`, which stays in it: no Done, no other field.
    func type(_ text: String, in field: UITextField) async throws {
        #expect(field.becomeFirstResponder())
        try await Snapshot.frames(5)
        field.selectedTextRange = field.textRange(from: field.beginningOfDocument, to: field.endOfDocument)
        field.insertText(text)
        try await Snapshot.frames(5)
    }

    /// Scrolls the page's list to `offset` points from its top, at most to its end.
    func scroll(to offset: CGFloat) async throws {
        let list = try #require(Self.views(in: window).compactMap { $0 as? UICollectionView }.last)
        let end = max(0, list.contentSize.height + list.adjustedContentInset.bottom - list.bounds.height)
        list.setContentOffset(CGPoint(x: 0, y: min(offset, end) - list.adjustedContentInset.top), animated: false)
        try await Snapshot.frames(10)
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

    private static func views(in view: UIView) -> [UIView] { [view] + view.subviews.flatMap { views(in: $0) } }

    private static func controllers(under controller: UIViewController) -> [UIViewController] {
        [controller] + (controller.children + [controller.presentedViewController].compactMap(\.self)).flatMap { controllers(under: $0) }
    }
}
