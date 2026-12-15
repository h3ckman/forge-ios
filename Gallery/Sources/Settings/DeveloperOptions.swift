// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI
import UIKit

/// Settings › Developer's switches that aren't part of the environment: overlays, and registry
/// ids on cards. They stay for the session.
@Observable @MainActor final class DeveloperOptions {
    var showsLayoutBounds = false
    var showsSmallTapTargets = false
    var showsSafeAreas = false
    var showsRegistryIDs = false

    var showsOverlays: Bool { showsLayoutBounds || showsSmallTapTargets || showsSafeAreas }
}

extension View {
    /// Draws the developer overlays Settings › Developer turns on, over the whole window.
    func developerOverlays() -> some View { modifier(DeveloperOverlays()) }
}

/// Keeps a window above the app's, sheets and alerts included, that draws the overlays and
/// takes no touches. It's there only while an overlay is on.
private struct DeveloperOverlays: ViewModifier {
    @Environment(DeveloperOptions.self) private var options: DeveloperOptions?
    @State private var controller = OverlayController()

    func body(content: Content) -> some View {
        content
            .background { WindowReader { controller.scene = $0 }.allowsHitTesting(false) }
            .onChange(of: options?.showsOverlays ?? false, initial: true) { controller.update(options) }
            .onChange(of: options?.showsLayoutBounds) { controller.update(options) }
            .onChange(of: options?.showsSmallTapTargets) { controller.update(options) }
            .onChange(of: options?.showsSafeAreas) { controller.update(options) }
    }
}

/// Reports the window scene the view lands in, so the overlay joins the right window on iPad.
private struct WindowReader: UIViewRepresentable {
    let found: (UIWindowScene?) -> Void

    func makeUIView(context: Context) -> ReaderView {
        let view = ReaderView()
        view.found = found
        view.isUserInteractionEnabled = false
        return view
    }

    func updateUIView(_ view: ReaderView, context: Context) { view.found = found }

    final class ReaderView: UIView {
        var found: ((UIWindowScene?) -> Void)?
        override func didMoveToWindow() {
            super.didMoveToWindow()
            found?(window?.windowScene)
        }
    }
}

/// What the overlay draws, read from the app's windows twice a second.
@Observable @MainActor private final class OverlayModel {
    struct Element: Identifiable {
        let id: Int
        let frame: CGRect
        let isSmallTarget: Bool
    }

    var showsBounds = false
    var showsTargets = false
    var showsSafeAreas = false
    var elements: [Element] = []
    var safeArea = UIEdgeInsets.zero
}

@MainActor private final class OverlayController {
    weak var scene: UIWindowScene? {
        didSet { if scene !== oldValue { tearDown(); update(lastOptions) } }
    }
    private let model = OverlayModel()
    private var window: UIWindow?
    private var refresh: Task<Void, Never>?
    private weak var lastOptions: DeveloperOptions?

    func update(_ options: DeveloperOptions?) {
        lastOptions = options
        model.showsBounds = options?.showsLayoutBounds ?? false
        model.showsTargets = options?.showsSmallTapTargets ?? false
        model.showsSafeAreas = options?.showsSafeAreas ?? false
        guard options?.showsOverlays == true, let scene else { return tearDown() }
        if window == nil { install(in: scene) }
        read()
    }

    private func install(in scene: UIWindowScene) {
        let window = UIWindow(windowScene: scene)
        window.windowLevel = .alert + 1
        window.isUserInteractionEnabled = false
        window.backgroundColor = .clear
        let host = UIHostingController(rootView: OverlayCanvas(model: model))
        host.view.backgroundColor = .clear
        host.view.isUserInteractionEnabled = false
        window.rootViewController = host
        window.isHidden = false
        self.window = window
        refresh = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(500))
                self?.read()
            }
        }
    }

    private func tearDown() {
        refresh?.cancel()
        refresh = nil
        window?.isHidden = true
        window?.rootViewController = nil
        window = nil
        model.elements = []
    }

    /// Walks the app's visible windows' accessibility elements and converts their screen
    /// frames into the overlay window's space.
    private func read() {
        guard let window, let scene = window.windowScene else { return }
        let appWindows = scene.windows.filter { $0 !== window && !$0.isHidden && $0.windowLevel >= .normal }
        let main = appWindows.first(where: \.isKeyWindow) ?? appWindows.first
        model.safeArea = main?.safeAreaInsets ?? .zero
        guard model.showsBounds || model.showsTargets else {
            model.elements = []
            return
        }
        var walker = AccessibilityWalker(target: window)
        for appWindow in appWindows { walker.visit(appWindow, depth: 0) }
        model.elements = walker.elements
    }
}

/// Collects the accessibility elements under an object with UIKit's public container API.
@MainActor private struct AccessibilityWalker {
    let target: UIWindow
    var elements: [OverlayModel.Element] = []
    private static let limit = 3000
    private static let targetTraits: UIAccessibilityTraits = [.button, .link, .adjustable]

    private let screen: (any UICoordinateSpace)?

    init(target: UIWindow) {
        self.target = target
        screen = target.windowScene?.screen.coordinateSpace
    }

    mutating func visit(_ object: NSObject, depth: Int) {
        guard depth < 60, elements.count < Self.limit else { return }
        if let view = object as? UIView, view.isHidden || view.alpha < 0.01 { return }
        if object.isAccessibilityElement {
            let frame = screen.map { target.convert(object.accessibilityFrame, from: $0) } ?? object.accessibilityFrame
            if frame.width > 0, frame.height > 0, frame.intersects(target.bounds) {
                let small = !object.accessibilityTraits.isDisjoint(with: Self.targetTraits)
                    && (frame.width < Tokens.Size.hitTarget || frame.height < Tokens.Size.hitTarget)
                elements.append(.init(id: elements.count, frame: frame, isSmallTarget: small))
            }
            return
        }
        if let children = object.accessibilityElements as? [NSObject], !children.isEmpty {
            for child in children { visit(child, depth: depth + 1) }
            return
        }
        let count = object.accessibilityElementCount()
        if count > 0, count != NSNotFound {
            for index in 0..<count {
                if let child = object.accessibilityElement(at: index) as? NSObject { visit(child, depth: depth + 1) }
            }
            return
        }
        if let view = object as? UIView {
            for subview in view.subviews { visit(subview, depth: depth + 1) }
        }
    }
}

/// The overlays themselves: tinted safe-area bands, outlines for every element, and red fills
/// with their size for tap targets under 44 points.
private struct OverlayCanvas: View {
    let model: OverlayModel

    var body: some View {
        let elements = model.elements
        GeometryReader { proxy in
            ZStack(alignment: .topLeading) {
                if model.showsSafeAreas { SafeAreaBands(insets: model.safeArea, size: proxy.size) }
                if model.showsBounds {
                    Canvas { context, _ in
                        for element in elements {
                            context.stroke(Path(element.frame.insetBy(dx: 0.25, dy: 0.25)), with: .color(.blue.opacity(0.7)), lineWidth: 0.5)
                        }
                    }
                }
                if model.showsTargets {
                    ForEach(elements.filter(\.isSmallTarget)) { element in
                        Rectangle()
                            .fill(.red.opacity(0.3))
                            .overlay { Rectangle().strokeBorder(.red, lineWidth: 1) }
                            .overlay(alignment: .topLeading) {
                                Text(verbatim: "\(Int(element.frame.width.rounded()))×\(Int(element.frame.height.rounded()))")
                                    .font(.system(size: 9, weight: .semibold).monospacedDigit())
                                    .foregroundStyle(.white)
                                    .padding(.horizontal, 2)
                                    .background(.red)
                                    .fixedSize()
                            }
                            .frame(width: element.frame.width, height: element.frame.height)
                            .offset(x: element.frame.minX, y: element.frame.minY)
                    }
                }
            }
            .frame(width: proxy.size.width, height: proxy.size.height, alignment: .topLeading)
        }
        .ignoresSafeArea()
        .environment(\.layoutDirection, .leftToRight)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

private struct SafeAreaBands: View {
    let insets: UIEdgeInsets
    let size: CGSize

    var body: some View {
        let tint = Color.green.opacity(0.25)
        ZStack(alignment: .topLeading) {
            tint.frame(width: size.width, height: insets.top)
            tint.frame(width: size.width, height: insets.bottom).offset(y: size.height - insets.bottom)
            tint.frame(width: insets.left, height: size.height)
            tint.frame(width: insets.right, height: size.height).offset(x: size.width - insets.right)
        }
        .frame(width: size.width, height: size.height, alignment: .topLeading)
    }
}
