// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI

/// A small mark on a card: what kind of thing it is, its status, or a check.
public struct CardMark: Identifiable, Sendable {
    public enum Tone: Sendable { case neutral, accent, positive, caution }

    public let id: String
    public let title: Text
    public let systemImage: String
    public let tone: Tone

    public init(id: String, title: Text, systemImage: String, tone: Tone = .neutral) {
        self.id = id
        self.title = title
        self.systemImage = systemImage
        self.tone = tone
    }
}

/// A row of card marks: symbol and short word, colored by tone and never by color alone
/// (`docs/ui-rules.md` rule 42).
public struct CardMarks: View {
    private let marks: [CardMark]
    public init(_ marks: [CardMark]) { self.marks = marks }

    public var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: Tokens.Spacing.xs) { ForEach(marks) { mark($0, showsTitle: true) } }
            HStack(spacing: Tokens.Spacing.xs) { ForEach(marks) { mark($0, showsTitle: false) } }
        }
    }

    private func mark(_ mark: CardMark, showsTitle: Bool) -> some View {
        Label { mark.title } icon: { Image(systemName: mark.systemImage) }
            .labelStyle(.capsule(fill(mark.tone), size: .mini, tint: mark.tone == .neutral ? AnyShapeStyle(.secondary) : nil,
                                 showsTitle: showsTitle))
    }

    private func fill(_ tone: CardMark.Tone) -> CapsuleLabelStyle.Fill {
        switch tone {
        case .neutral: .quiet
        case .accent: .accent
        case .positive: .tinted(Color(Tokens.Color.Status.success))
        case .caution: .tinted(Color(Tokens.Color.Status.warning))
        }
    }
}

/// A card with a live preview of something, its name, one line, and its marks. The preview
/// is drawn at `canvas` size and scaled down to the card, so it's the real view, not a
/// picture, and doesn't take touches. Without a preview it's a text card. The card itself is
/// solid (rule 33). In a grid it takes its row's height, with its marks at the bottom, so the
/// cards in a row are the same size. With `edgeToEdge` the preview runs to the card's top and
/// sides, clipped by its corners, as artwork does on App Store cards; otherwise it sits inset,
/// with corners concentric to the card's.
public struct PreviewCard<Preview: View>: View {
    private let title: Text
    private let summary: Text
    private let marks: [CardMark]
    private let canvas: CGSize
    private let edgeToEdge: Bool
    private let preview: Preview?

    public init(title: Text, summary: Text, marks: [CardMark] = [], canvas: CGSize = CGSize(width: 360, height: 270),
                edgeToEdge: Bool = false, @ViewBuilder preview: () -> Preview) {
        self.title = title
        self.summary = summary
        self.marks = marks
        self.canvas = canvas
        self.edgeToEdge = edgeToEdge
        self.preview = preview()
    }

    public var body: some View {
        let bleeds = edgeToEdge && preview != nil
        VStack(alignment: .leading, spacing: Tokens.Spacing.s) {
            if let preview {
                ScaledPreview(canvas: canvas) { preview }
                    .clipShape(bleeds ? AnyShape(.rect) : AnyShape(ConcentricRectangle()))
                    .fixedSize(horizontal: false, vertical: true)
            }
            VStack(alignment: .leading, spacing: Tokens.Spacing.s) {
                VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                    title.textRole(.header).font(.headline).lineLimit(2)
                    summary.textRole(.body).font(.subheadline).foregroundStyle(.secondary).lineLimit(2, reservesSpace: true)
                }
                .fixedSize(horizontal: false, vertical: true)
                // The picture and text keep their full height; the marks take a taller row's room.
                if !marks.isEmpty { CardMarks(marks).frame(maxHeight: .infinity, alignment: .bottom) }
            }
            .padding(.horizontal, bleeds ? Tokens.Spacing.s : 0)
        }
        .frame(maxHeight: .infinity, alignment: .top)
        .padding(bleeds ? EdgeInsets(top: 0, leading: 0, bottom: Tokens.Spacing.s, trailing: 0)
                        : EdgeInsets(top: Tokens.Spacing.s, leading: Tokens.Spacing.s, bottom: Tokens.Spacing.s,
                                     trailing: Tokens.Spacing.s))
        .background(Backdrop.groupedSurface, in: .rect(cornerRadius: Tokens.Radius.xl))
        .clipShape(.rect(cornerRadius: Tokens.Radius.xl))
        .containerShape(.rect(cornerRadius: Tokens.Radius.xl))
        .contentShape(.rect(cornerRadius: Tokens.Radius.xl))
        .accessibilityElement(children: .combine)
    }
}

public extension PreviewCard where Preview == EmptyView {
    /// A text card: name, one line and marks, without a preview.
    init(title: Text, summary: Text, marks: [CardMark] = []) {
        self.title = title
        self.summary = summary
        self.marks = marks
        canvas = .zero
        edgeToEdge = false
        preview = nil
    }
}

/// A view drawn at a fixed size and scaled to fit the width it's given, keeping its proportions.
public struct ScaledPreview<Content: View>: View {
    private let canvas: CGSize
    private let content: Content

    public init(canvas: CGSize, @ViewBuilder content: () -> Content) {
        self.canvas = canvas
        self.content = content()
    }

    public var body: some View {
        Color.clear
            .aspectRatio(canvas.width / canvas.height, contentMode: .fit)
            .overlay(alignment: .topLeading) {
                GeometryReader { proxy in
                    content
                        .frame(width: canvas.width, height: canvas.height)
                        .scaleEffect(proxy.size.width / canvas.width, anchor: .topLeading)
                }
            }
            .clipped()
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

#Preview("Preview cards") {
    ScrollView {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 160))], spacing: Tokens.Spacing.l) {
            ForEach(BackdropKind.allCases) { kind in
                PreviewCard(title: Text(verbatim: "Toggle"), summary: Text(verbatim: "Turns one setting on or off."),
                            marks: [CardMark(id: "native", title: Text(verbatim: "Native"), systemImage: "apple.logo"),
                                    CardMark(id: "settled", title: Text(verbatim: "Settled"), systemImage: "checkmark.seal", tone: .positive)]) {
                    ZStack {
                        Backdrop(kind)
                        Toggle(isOn: .constant(true)) { Text(verbatim: "Wi-Fi") }.padding(40)
                    }
                }
            }
        }
        .padding()
    }
    .background(Backdrop.groupedBackground)
}
