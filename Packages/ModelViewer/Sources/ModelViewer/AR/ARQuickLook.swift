// SPDX-License-Identifier: AGPL-3.0-only
#if os(iOS)
import QuickLook
import SwiftUI
import UIKit

extension View {
    /// Shows `file`, a USDZ from `ARModelFile`, in AR Quick Look while it's set, and clears it
    /// when the person closes Quick Look. Scaling is off in AR, so the model stays life size;
    /// Quick Look opens in its Object view and the AR tab puts the model in the room.
    public func arQuickLook(_ file: Binding<URL?>) -> some View {
        background {
            ARQuickLookPresenter(file: file)
                .frame(width: 0, height: 0)
                .accessibilityHidden(true)
        }
    }
}

/// Presents `QLPreviewController` from the window's top view controller rather than through a
/// SwiftUI cover, so Quick Look owns its whole lifetime: its AR session stops when it closes.
private struct ARQuickLookPresenter: UIViewControllerRepresentable {
    @Binding var file: URL?

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIViewController(context: Context) -> UIViewController { UIViewController() }

    func updateUIViewController(_ host: UIViewController, context: Context) {
        let coordinator = context.coordinator
        coordinator.onDismiss = { file = nil }
        if let file, coordinator.item?.previewItemURL != file {
            coordinator.present(file, from: host)
        } else if file == nil {
            coordinator.close()
        }
    }

    @MainActor final class Coordinator: NSObject, QLPreviewControllerDataSource, QLPreviewControllerDelegate {
        var onDismiss: () -> Void = {}
        private(set) var item: ARQuickLookPreviewItem?
        private weak var shown: QLPreviewController?

        func present(_ file: URL, from host: UIViewController) {
            let item = ARQuickLookPreviewItem(fileAt: file)
            item.allowsContentScaling = false
            self.item = item
            // After SwiftUI's update pass, from whatever is on top (a sheet, the inspector).
            Task { @MainActor [weak host] in
                guard var top = host?.view.window?.rootViewController else { return self.finish() }
                while let next = top.presentedViewController, !next.isBeingDismissed { top = next }
                let controller = QLPreviewController()
                controller.dataSource = self
                controller.delegate = self
                controller.modalPresentationStyle = .fullScreen
                self.shown = controller
                top.present(controller, animated: true)
            }
        }

        func close() {
            item = nil
            shown?.dismiss(animated: true)
            shown = nil
        }

        private func finish() {
            item = nil
            shown = nil
            onDismiss()
        }

        func numberOfPreviewItems(in controller: QLPreviewController) -> Int { item == nil ? 0 : 1 }

        func previewController(_ controller: QLPreviewController, previewItemAt index: Int) -> any QLPreviewItem {
            item ?? ARQuickLookPreviewItem(fileAt: URL(filePath: "/dev/null"))
        }

        nonisolated func previewControllerDidDismiss(_ controller: QLPreviewController) {
            MainActor.assumeIsolated { finish() }
        }
    }
}
#endif
