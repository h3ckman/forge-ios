// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

/// Browse's grid in the width it has: how many cards a row holds, how wide they are, and how
/// far it zooms. The window's width and text size decide, never the device (forge D-25): a row
/// holds the cards per row the View menu asks for, or fewer when they'd be narrower than a card
/// can be at the text size.
struct BrowseGrid: Equatable {
    /// Cards per row in a compact-width window, and in a regular-width one.
    static let compactRange = 1...3
    static let regularRange = 2...8
    /// The shape of every card's picture: the inline stage's, 4:3.
    static let pictureShape = CGSize(width: 390, height: 292)
    /// A list row's picture.
    static let rowPicture = CGSize(width: 88, height: 66)

    /// The width the cards share, inside the grid's margins.
    let width: CGFloat
    let isRegular: Bool
    let columns: Int
    /// The most cards a row can hold at this width and text size.
    let fits: Int

    init(width: CGFloat, isRegular: Bool, asked: Int, leastCardWidth: CGFloat) {
        self.width = width
        self.isRegular = isRegular
        fits = max(1, Int((width + Self.spacing) / (leastCardWidth + Self.spacing)))
        columns = max(1, min(asked, fits))
    }

    static func clamp(_ value: Int, to range: ClosedRange<Int>) -> Int {
        min(max(value, range.lowerBound), range.upperBound)
    }

    var range: ClosedRange<Int> { isRegular ? Self.regularRange : Self.compactRange }
    /// Between cards, at every width.
    static let spacing = Tokens.Spacing.m
    var spacing: CGFloat { Self.spacing }

    var cardWidth: CGFloat { max(0, (width - spacing * CGFloat(columns - 1)) / CGFloat(columns)) }

    /// A card's picture in points: the card's width, inside its padding unless the picture runs
    /// edge to edge, rounded to 10 so a picture drawn for one width serves the widths near it.
    func pictureSize(edgeToEdge: Bool) -> CGSize {
        let width = max(60, ((cardWidth - (edgeToEdge ? 0 : Tokens.Spacing.s * 2)) / 10).rounded() * 10)
        return CGSize(width: width, height: (width * Self.pictureShape.height / Self.pictureShape.width).rounded())
    }

    var gridItems: [GridItem] {
        Array(repeating: GridItem(.flexible(), spacing: spacing, alignment: .top), count: columns)
    }

    /// Zooming in shows fewer, bigger cards; zooming out more, smaller ones.
    var canZoomIn: Bool { columns > range.lowerBound }
    var canZoomOut: Bool { columns < min(range.upperBound, fits) }
    var zoomedIn: Int { max(range.lowerBound, columns - 1) }
    var zoomedOut: Int { min(range.upperBound, fits, columns + 1) }

    /// How many cards a group's section shows on Browse: whole rows, three in a compact window
    /// and two in a regular one. See All shows the rest.
    var sectionLength: Int { columns * (isRegular ? 2 : 3) }
}

extension EnvironmentValues {
    /// Browse's grid, set by `browseGrid(margin:)` once the page's width is known.
    @Entry var browseGrid: BrowseGrid? = nil
}

extension GalleryLibrary {
    /// Sets the cards per row for the window `grid` describes.
    func setColumns(_ columns: Int, for grid: BrowseGrid) {
        if grid.isRegular {
            regularColumns = BrowseGrid.clamp(columns, to: BrowseGrid.regularRange)
        } else {
            compactColumns = BrowseGrid.clamp(columns, to: BrowseGrid.compactRange)
        }
    }
}

extension View {
    /// Measures the page and sets `\.browseGrid` for everything inside it, and lets a pinch zoom
    /// the grid, as in Photos. `margin` is the grid's inset from each side.
    func browseGrid(margin: CGFloat = Tokens.Spacing.l) -> some View {
        modifier(MeasuresBrowseGrid(margin: margin))
    }
}

private struct MeasuresBrowseGrid: ViewModifier {
    let margin: CGFloat
    @Environment(GalleryLibrary.self) private var library
    @Environment(\.horizontalSizeClass) private var sizeClass
    /// The narrowest a card gets; it grows with the text, so big text means fewer columns.
    @ScaledMetric(relativeTo: .body) private var leastCardWidth: CGFloat = 110
    @State private var width: CGFloat = 0

    func body(content: Content) -> some View {
        let grid = grid
        content
            .environment(\.browseGrid, grid)
            // Inside the safe area: in landscape the notch's room holds no cards.
            .onGeometryChange(for: CGFloat.self) {
                $0.size.width - $0.safeAreaInsets.leading - $0.safeAreaInsets.trailing
            } action: { width = $0 }
            .simultaneousGesture(MagnifyGesture().onEnded { value in
                guard let grid, library.arrangement == .grid else { return }
                if value.magnification > 1.2, grid.canZoomIn {
                    library.setColumns(grid.zoomedIn, for: grid)
                } else if value.magnification < 0.83, grid.canZoomOut {
                    library.setColumns(grid.zoomedOut, for: grid)
                }
            })
    }

    private var grid: BrowseGrid? {
        guard width > margin * 2 else { return nil }
        let isRegular = sizeClass == .regular
        return BrowseGrid(width: width - margin * 2, isRegular: isRegular,
                          asked: isRegular ? library.regularColumns : library.compactColumns,
                          leastCardWidth: leastCardWidth)
    }
}

extension CardEdge {
    var systemImage: String {
        switch self {
        case .none: "rectangle.dashed"
        case .border: "rectangle"
        case .shadow: "shadow"
        case .borderAndShadow: "square.on.square"
        }
    }
}

extension GalleryLibrary.Background {
    /// A card's or list row's color on this page.
    var surface: Color {
        self == .plain ? Backdrop.plainSurface : Backdrop.groupedSurface
    }
}

extension View {
    /// Browse's and See All's page, as the View menu's Appearance says: its background, and its
    /// cards' edge and color.
    func browsePage() -> some View {
        modifier(BrowsePage())
    }
}

private struct BrowsePage: ViewModifier {
    @Environment(GalleryLibrary.self) private var library

    func body(content: Content) -> some View {
        content
            .background {
                // Not `.background`, which resolves to the `backgroundStyle` set below.
                switch library.background {
                case .plain:
                    Color(uiColor: .systemBackground).ignoresSafeArea()
                case .grouped:
                    Backdrop.groupedBackground.ignoresSafeArea()
                case .tinted:
                    ZStack {
                        Backdrop.groupedBackground
                        // The app's tint, fading out by a third of the way down.
                        Rectangle().fill(.tint).opacity(0.18)
                            .mask(alignment: .center) {
                                LinearGradient(colors: [.black, .clear], startPoint: .top,
                                               endPoint: UnitPoint(x: 0.5, y: 0.35))
                            }
                    }
                    .ignoresSafeArea()
                }
            }
            .cardEdge(library.cardEdge)
            .backgroundStyle(library.background.surface)
    }
}
