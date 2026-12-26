// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import PrinterKit
import ProjectFormat
import SwiftUI
import Testing
import UIKit
@testable import Forge

/// Rows and lists keep their columns whatever their words are (h3ckman/forge-ios#412).
@Suite("Form rows and help lists keep their columns", .serialized) @MainActor
struct TypingRowLayoutTests {
    /// A long name used to push the number under it, where it looked indented.
    @Test("A size's number sits beside its name, however long the name is")
    func numbersShareAColumn() async throws {
        let session = CaptureSession(tier: .onDevice)
        for label in ["Reach", "How far the hook sticks out from the wall"] {
            session.add(DimensionReading(valueMM: 45, source: .aiInferred, aiProvider: "Apple on device"), label: label)
        }
        let fields = try await inWindow(SizesHost(session: session)) { window in
            Self.views(UITextField.self, in: window).map { $0.convert($0.bounds, to: window) }.sorted { $0.minY < $1.minY }
        }
        try #require(fields.count == 2)
        #expect(abs(fields[0].maxX - fields[1].maxX) <= 1, "short name's field \(fields[0]), long name's \(fields[1])")
    }

    @Test("A help list's text starts at one line, whatever its number")
    func markersAreOneWidth() {
        let widths = ["•", "1.", "4.", "10."].map { marker in
            UIHostingController(rootView: HelpListMarkerView(marker: marker))
                .sizeThatFits(in: CGSize(width: 300, height: 300)).width
        }
        #expect(Set(widths).count == 1, "\(widths)")
    }

    /// Once the printer answered, a large blank space opened under Test Connection.
    @Test("Test Connection stays one row once the printer answers")
    func reachedStaysOneRow() async throws {
        var heights: [CGFloat] = []
        for test in [PrinterConnectionTest.untested, .reached(PrinterIdentity(connector: .moonraker, printerModel: "Ender-3 Pro"))] {
            heights.append(try await inWindow(ConnectionHost(test: test)) { window in
                Self.views(UICollectionViewCell.self, in: window).map(\.bounds.height).max() ?? 0
            })
        }
        #expect(heights[0] > 0)
        #expect(heights[0] == heights[1], "\(heights)")
    }

    private func inWindow<Result>(_ view: some View, read: (UIWindow) -> Result) async throws -> Result {
        let scene = try #require(UIApplication.shared.connectedScenes.first as? UIWindowScene)
        let window = UIWindow(windowScene: scene)
        window.rootViewController = UIHostingController(rootView: view)
        window.isHidden = false
        defer { window.isHidden = true }
        try await Snapshot.frames(5)
        return read(window)
    }

    private static func views<Found: UIView>(_ kind: Found.Type, in view: UIView) -> [Found] {
        ((view as? Found).map { [$0] } ?? []) + view.subviews.flatMap { views(kind, in: $0) }
    }
}

private struct SizesHost: View {
    let session: CaptureSession
    @FocusState private var focus: TypingField?

    var body: some View {
        Form {
            ForEach(session.record.dimensions) { DimensionEntryRowView(session: session, row: .dimension($0), focus: $focus) }
        }
    }
}

private struct ConnectionHost: View {
    let test: PrinterConnectionTest
    @State private var draft = PrinterDraft()

    var body: some View {
        Form { PrinterTestSectionView(draft: $draft, id: UUID(), test: test) }
    }
}
