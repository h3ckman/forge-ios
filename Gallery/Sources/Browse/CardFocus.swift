// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

extension View {
    /// Marks the part of an entry its card's Smart Crop shows: a control inside a whole screen,
    /// say. When the part is bigger than the card's picture, `alignment` picks which side of it
    /// shows (`.bottom` for a tab bar). Unmarked, a card shows the entry itself on an inline
    /// stage, and the top of a stage it fills.
    func cardFocus(_ alignment: Alignment = .center) -> some View {
        modifier(CardFocusMark(alignment: alignment))
    }

    /// Reports the entry's frame on its stage while its picture is drawn.
    func reportsEntryFrame() -> some View {
        modifier(EntryFrameReport())
    }
}

/// Where the entry and its marked part sit in the window its picture is drawn in. The drawn
/// view fills it in through the environment as it's laid out; the renderer reads it to crop.
@MainActor final class PictureFocus {
    /// The entry's frame on its stage, inside the stage's padding.
    var entry: CGRect?
    /// The part the entry marked with `cardFocus`, and which side of it to keep.
    var marked: (frame: CGRect, alignment: Alignment)?
}

extension EnvironmentValues {
    /// Set only in the window a card's picture is drawn in.
    @Entry var pictureFocus: PictureFocus? = nil
}

private struct CardFocusMark: ViewModifier {
    let alignment: Alignment
    @Environment(\.pictureFocus) private var focus

    func body(content: Content) -> some View {
        content.onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { frame in
            focus?.marked = (frame, alignment)
        }
    }
}

private struct EntryFrameReport: ViewModifier {
    @Environment(\.pictureFocus) private var focus

    func body(content: Content) -> some View {
        content.onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { frame in
            focus?.entry = frame
        }
    }
}

/// How a card's picture is cut from the window the entry is drawn in. Every size here is in
/// points; `output` is the card picture's size.
enum PictureFraming: Hashable {
    /// The whole window, at its own size.
    case whole
    /// The whole window, scaled to fit `output`.
    case fit(CGSize)
    /// As much of the window as fills `output`, placed on the entry's focus: its marked part,
    /// the entry itself, or the top of a stage it fills.
    case fill(CGSize)
    /// The entry's focus (`cardFocus`, or the entry itself), filling `output` at up to its
    /// actual size.
    case smartCrop(CGSize)

    /// The size of the picture drawn from a window of `window`'s size.
    func output(for window: CGSize) -> CGSize {
        switch self {
        case .whole: return window
        case .fit(let box):
            let scale = min(box.width / window.width, box.height / window.height)
            return CGSize(width: (window.width * scale).rounded(), height: (window.height * scale).rounded())
        case .fill(let output), .smartCrop(let output): return output
        }
    }

    /// The part of the window the picture shows. `safeTop` is the window's top safe-area inset:
    /// the status bar's room, empty in a picture, which a whole screen's crop starts below.
    @MainActor func region(in window: CGSize, safeTop: CGFloat = 0, focus: PictureFocus) -> CGRect {
        let bounds = CGRect(origin: .zero, size: window)
        switch self {
        case .whole, .fit: return bounds
        case .fill(let output):
            // As wide as the window allows, so nothing is enlarged; only its place follows the focus.
            let (subject, alignment, _) = Self.subject(focus: focus, bounds: bounds, safeTop: safeTop)
            return Self.crop(holding: subject, alignment: alignment, shape: output, least: window.width, in: bounds)
        case .smartCrop(let output):
            let (subject, alignment, margin) = Self.subject(focus: focus, bounds: bounds, safeTop: safeTop)
            let padded = subject.insetBy(dx: -margin, dy: -margin).intersection(bounds)
            // Never narrower than the card's picture, so nothing shows above its actual size.
            return Self.crop(holding: padded, alignment: alignment, shape: output, least: output.width, in: bounds)
        }
    }

    var key: String {
        switch self {
        case .whole: "whole"
        case .fit(let size): "fit-\(Int(size.width))x\(Int(size.height))"
        case .fill(let size): "fill-\(Int(size.width))x\(Int(size.height))"
        case .smartCrop(let size): "crop-\(Int(size.width))x\(Int(size.height))"
        }
    }

    /// What the crop centers on, and the room kept around it: the marked part, else the entry
    /// when it sits on the stage with room around it, else the top of the stage below the status
    /// bar (a form, a list or a whole screen fills it, and its title and first rows say what it
    /// is).
    @MainActor private static func subject(focus: PictureFocus, bounds: CGRect,
                                           safeTop: CGFloat) -> (CGRect, Alignment, margin: CGFloat) {
        if let marked = focus.marked {
            let frame = marked.frame.intersection(bounds)
            if !frame.isNull, !frame.isEmpty { return (frame, marked.alignment, Tokens.Spacing.l) }
        }
        if let entry = focus.entry?.intersection(bounds), !entry.isEmpty,
           entry.width * entry.height < bounds.width * bounds.height * 0.8 {
            return (entry, .center, Tokens.Spacing.l)
        }
        var below = bounds
        below.origin.y += safeTop
        below.size.height -= safeTop
        return (below, .top, 0)
    }

    /// The smallest rectangle of `shape`'s proportions, at least `least` wide, that holds
    /// `subject` (or, when that can't fit `bounds`, the largest that does, placed by
    /// `alignment` within the subject), kept inside `bounds`.
    static func crop(holding subject: CGRect, alignment: Alignment, shape: CGSize, least: CGFloat, in bounds: CGRect) -> CGRect {
        let aspect = shape.width / shape.height
        var width = max(subject.width, subject.height * aspect, least)
        var height = width / aspect
        if width > bounds.width { width = bounds.width; height = width / aspect }
        if height > bounds.height { height = bounds.height; width = height * aspect }

        func place(_ length: CGFloat, from start: CGFloat, to end: CGFloat, leading: Bool, trailing: Bool) -> CGFloat {
            if length < end - start {
                if leading { return start }
                if trailing { return end - length }
            }
            return (start + end) / 2 - length / 2
        }
        var x = place(width, from: subject.minX, to: subject.maxX,
                      leading: alignment.horizontal == .leading, trailing: alignment.horizontal == .trailing)
        var y = place(height, from: subject.minY, to: subject.maxY,
                      leading: alignment.vertical == .top, trailing: alignment.vertical == .bottom)
        x = min(max(x, bounds.minX), bounds.maxX - width)
        y = min(max(y, bounds.minY), bounds.maxY - height)
        return CGRect(x: x, y: y, width: width, height: height)
    }
}
