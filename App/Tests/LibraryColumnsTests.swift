// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import PrinterKit
import ProjectFormat
import SwiftUI
import Testing
import UIKit
@testable import Forge

/// Library's columns are several lists side by side under one row of chips (h3ckman/forge-ios#412).
@Suite("Library in columns", .serialized) @MainActor
struct LibraryColumnsTests {
    /// Only the first column's scrolling counted, so rows of any other ran sharp behind the title
    /// and the chips.
    @Test("A later column scrolled under the chips is behind their material")
    func aLaterColumnScrolls() async throws {
        var behindTheChips = CGRect.zero
        let image = try await ColumnsPage.render { lists in
            behindTheChips = try await ColumnsPage.scrollUnderTheChips(lists[1])
        }
        let darkest = try image.darkest(in: behindTheChips)
        #expect(darkest > 0.5, "a row's black name shows sharp: \(darkest)")
    }

    /// The title stays where it is when a column is pulled, and the other columns do too.
    @Test("The chips stay in place when a column is pulled")
    func aColumnIsPulled() async throws {
        var chips = CGRect.zero
        let image = try await ColumnsPage.render { lists in
            let list = lists[0], top = list.adjustedContentInset.top
            chips = CGRect(x: 20, y: top - 56, width: 40, height: 48)
            list.contentOffset.y = -top - 100
        }
        let darkest = try image.darkest(in: chips)
        #expect(darkest < 0.5, "the first chip's black name is gone from its place: \(darkest)")
    }
}

private extension UIImage {
    /// The darkest pixel in `rect`, in points: 0 is black, 1 is white.
    func darkest(in rect: CGRect) throws -> Double {
        let area = rect.applying(CGAffineTransform(scaleX: scale, y: scale))
        let part = try #require(cgImage?.cropping(to: area))
        var gray = [UInt8](repeating: 0, count: part.width * part.height)
        try gray.withUnsafeMutableBytes { bytes in
            let context = try #require(CGContext(data: bytes.baseAddress, width: part.width, height: part.height, bitsPerComponent: 8,
                                                 bytesPerRow: part.width, space: CGColorSpaceCreateDeviceGray(),
                                                 bitmapInfo: CGImageAlphaInfo.none.rawValue))
            context.draw(part, in: CGRect(x: 0, y: 0, width: part.width, height: part.height))
        }
        return Double(gray.min() ?? 255) / 255
    }
}

/// Library's root as the tab shows it, with enough projects and files for every column to scroll.
struct ColumnsPage: View {
    @State private var path = NavigationPath()
    @State private var info: Forge.LibraryItem?
    @Namespace private var zoom

    private static let library: ProjectGroup = {
        let root = URL(filePath: "/Prints", directoryHint: .isDirectory)
        let projects = (10..<50).map { number in
            let folder = root.appending(path: "Project \(number)", directoryHint: .isDirectory)
            let files = (10..<50).map { file in
                ProjectFile(url: folder.appending(path: "Part \(file).stl"), kind: .model, folder: "", size: 48_000,
                            modified: Date(timeIntervalSinceReferenceDate: 787_000_000))
            }
            return Project(url: folder, name: "Project \(number)", files: files, isForgeProject: false)
        }
        return ProjectGroup(url: root, name: "Library", groups: [], projects: projects, files: [])
    }()

    var body: some View {
        NavigationStack(path: $path) {
            LibraryBrowserView(library: Self.library, key: "columns-test", title: Text(verbatim: "Library"),
                               keptPlates: KeptPlates.preview(), printers: PrinterLibrary(records: []), path: $path, info: $info, zoom: zoom)
        }
        .environment(\.drawsLibraryThumbnails, false)
    }

    /// The page at iPad size with the second project open, after `step` has moved its columns.
    @MainActor static func render(then step: @escaping @MainActor ([UICollectionView]) async throws -> Void) async throws -> UIImage {
        UserDefaults.standard.set(LibraryLayout.columns.rawValue, forKey: "library.layout")
        defer { UserDefaults.standard.removeObject(forKey: "library.layout") }
        return try await AppSnapshot.render(ColumnsPage().appStores(), in: .expanded, then: { window in
            let first = try #require(lists(in: window).first), second = IndexPath(item: 1, section: 0)
            first.selectItem(at: second, animated: false, scrollPosition: [])
            first.delegate?.collectionView?(first, didSelectItemAt: second)
            try await Snapshot.frames(10)
            let lists = lists(in: window)
            try #require(lists.count == 2)
            try await step(lists)
            try await Snapshot.frames(5)
        })
    }

    /// Scrolls `list` until a row's name is level with the chips, and gives the name's place.
    @MainActor static func scrollUnderTheChips(_ list: UICollectionView) async throws -> CGRect {
        // The title folds first, which moves the chips up.
        list.contentOffset.y = 300
        try await Snapshot.frames(10)
        let row = try #require(list.layoutAttributesForItem(at: IndexPath(item: 5, section: 0))).frame
        let chips = list.adjustedContentInset.top - 34
        list.contentOffset.y = row.minY + 28 - chips
        return CGRect(x: list.convert(CGPoint.zero, to: nil).x + 105, y: chips - 14, width: 90, height: 28)
    }

    /// The lists on screen, left to right.
    @MainActor private static func lists(in view: UIView) -> [UICollectionView] {
        if let list = view as? UICollectionView, list.bounds.height > 300 { return [list] }
        return view.subviews.flatMap(lists(in:)).sorted { $0.convert(CGPoint.zero, to: nil).x < $1.convert(CGPoint.zero, to: nil).x }
    }
}
