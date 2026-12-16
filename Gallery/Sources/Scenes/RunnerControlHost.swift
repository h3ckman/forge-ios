// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import UIKit

/// The corner container over a running scene: `RunnerControl` in a hosting controller of its
/// own, whose view takes touches only inside the control's circle. UIKit asks it before the
/// scene, so the scene's bars and search never take the circle's touches, while everywhere else
/// touches fall through to the scene. It's a child of the scene's cover, so the scene's own
/// sheets, covers and alerts present above it. Its SwiftUI environment is apart from the
/// scene's, so the Gallery's switches are applied to it again.
struct RunnerControlHost: UIViewControllerRepresentable {
    let name: LocalizedStringResource
    let settings: GallerySettings
    let tuneIsOpen: Bool
    let close: () -> Void
    let tune: () -> Void

    func makeUIViewController(context: Context) -> Controller {
        Controller(rootView: control(in: nil))
    }

    func updateUIViewController(_ controller: Controller, context: Context) {
        controller.host.rootView = control(in: controller)
    }

    private func control(in controller: Controller?) -> AnyView {
        AnyView(
            RunnerControl(name: name, close: close, tune: tune, tuneDiffers: !settings.isDevice, tuneIsOpen: tuneIsOpen,
                          placed: { [weak controller] in controller?.circle = $0 })
                .environment(settings)
                .galleryEnvironment(settings)
        )
    }

    final class Controller: UIViewController {
        let host: UIHostingController<AnyView>
        /// The circle's frame in this view, where touches stop.
        var circle: CGRect {
            get { (view as? CircleView)?.circle ?? .zero }
            set { (view as? CircleView)?.circle = newValue }
        }

        init(rootView: AnyView) {
            host = UIHostingController(rootView: rootView)
            super.init(nibName: nil, bundle: nil)
        }

        @available(*, unavailable)
        required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

        override func loadView() {
            view = CircleView()
        }

        override func viewDidLoad() {
            super.viewDidLoad()
            host.view.backgroundColor = .clear
            addChild(host)
            host.view.frame = view.bounds
            host.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
            view.addSubview(host.view)
            host.didMove(toParent: self)
        }
    }

    /// Takes touches only inside the control's circle; everywhere else they reach the scene.
    final class CircleView: UIView {
        var circle: CGRect = .zero

        override func point(inside point: CGPoint, with event: UIEvent?) -> Bool {
            circle.contains(point)
        }
    }
}
