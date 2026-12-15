// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import QuickLook
import SwiftUI
import UIKit

extension MediaAndCaptureEntries {
    static let quickLook = GalleryEntry(
        id: "native.quick-look", name: "Quick Look preview",
        summary: "iOS's own full-screen preview of a file: photos, PDFs, models.",
        group: .mediaAndCapture, layer: .native,
        variants: [Variant("photo", "A photo"), Variant("pdf", "A PDF"), Variant("several", "Page through several")],
        states: [.full, .loading, .error, .empty],
        controls: [.textLength],
        rules: [1, 22, 38, 43],
        builtFrom: [".quickLookPreview(_:)", ".quickLookPreview(_:in:)", "ImageRenderer.render(rasterizationScale:renderer:)",
                    "CGContext(_:mediaBox:_:)", "URL.temporaryDirectory", "List"],
        usedIn: ["Project files", "Print history", "Discover downloads"],
        whenToUse: "Looking at a file Thingforge doesn't edit: a photo of a print, a datasheet PDF, a print summary, a USDZ from a scan. Quick Look gives zoom, Markup, Share and paging for free. Hand it a file URL; for a list, hand it the list so the person can swipe between them.",
        whenNotToUse: "Models on the plate or G-code (our own viewers do more), or anything that isn't a file yet: write it to the temporary folder first. Not for a picture that's part of a page: show that inline.",
        motion: "The preview rises full screen from the bottom and swipes between files sideways; it slides away on Done or a swipe down. With Reduce Motion it fades.",
        snippet: """
        @State private var previewed: URL?

        List(files, id: \\.self) { file in
            Button(file.lastPathComponent) { previewed = file }
        }
        .quickLookPreview($previewed, in: files)
        """,
        stage: .screen, backdrop: .plain
    ) { context in
        QuickLookStage(context: context)
    }
}

/// One file the entry writes for Quick Look, with how the list shows it.
private struct QuickLookFile: Identifiable, Hashable {
    let url: URL
    let title: String
    let detail: String
    let systemImage: String
    var id: URL { url }
}

/// Writes the entry's sample files to the temporary folder: two photos rendered from the
/// Gallery's backdrops, and a one-page PDF print summary drawn by SwiftUI into a PDF context.
@MainActor
private enum QuickLookSamples {
    static func files(for context: EntryContext) -> [QuickLookFile] {
        let folder = URL.temporaryDirectory.appending(path: "gallery-quick-look", directoryHint: .isDirectory)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        var files: [QuickLookFile] = []
        if let photo = writePhoto(.photo, to: folder.appending(path: "benchy-on-the-plate.png")) {
            files.append(QuickLookFile(url: photo, title: context.text("Benchy on the plate"), detail: context.text("Photo · PNG"),
                                       systemImage: "photo"))
        }
        if let summary = writeSummary(to: folder.appending(path: "print-summary.pdf"), context: context) {
            files.append(QuickLookFile(url: summary, title: context.text("Print summary"), detail: context.text("1 page · PDF"),
                                       systemImage: "doc.richtext"))
        }
        if let night = writePhoto(.darkPhoto, to: folder.appending(path: "timelapse-last-frame.png")) {
            files.append(QuickLookFile(url: night, title: context.text("Timelapse, last frame"), detail: context.text("Photo · PNG"),
                                       systemImage: "photo"))
        }
        return files
    }

    private static func writePhoto(_ kind: BackdropKind, to url: URL) -> URL? {
        if FileManager.default.fileExists(atPath: url.path(percentEncoded: false)) { return url }
        guard let data = GlassSamplePhoto.image(kind)?.pngData() else { return nil }
        return (try? data.write(to: url, options: .atomic)) == nil ? nil : url
    }

    /// Renders `PrintSummaryPage` at A4's size in points into a one-page PDF.
    private static func writeSummary(to url: URL, context: EntryContext) -> URL? {
        let renderer = ImageRenderer(content: PrintSummaryPage(context: context)
            .frame(width: 595, height: 842)
            .environment(\.colorScheme, .light))
        var written = false
        renderer.render(rasterizationScale: 1) { size, draw in
            var box = CGRect(origin: .zero, size: size)
            guard let pdf = CGContext(url as CFURL, mediaBox: &box, nil) else { return }
            pdf.beginPDFPage(nil)
            draw(pdf)
            pdf.endPDFPage()
            pdf.closePDF()
            written = true
        }
        return written ? url : nil
    }
}

/// The print summary drawn into the PDF: what was printed, on what, with what, and how it went.
private struct PrintSummaryPage: View {
    let context: EntryContext
    private var model: Samples.Model { Samples.models[0] }
    private var printer: Samples.Printer { Samples.printers[0] }
    private var filament: Samples.Filament { Samples.filaments[0] }

    var body: some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.xl) {
            HStack(alignment: .firstTextBaseline) {
                Text(context.text("Print summary")).font(.largeTitle.bold())
                Spacer()
                Text(verbatim: "2026-12-13").font(.headline).foregroundStyle(.secondary)
            }
            if let photo = GlassSamplePhoto.image(.photo) {
                Image(uiImage: photo)
                    .resizable()
                    .scaledToFill()
                    .frame(height: 260)
                    .clipShape(.rect(cornerRadius: Tokens.Radius.l))
            }
            VStack(alignment: .leading, spacing: Tokens.Spacing.s) {
                row(context.text("Model"), context.text("\(model.name) · \(model.license)"))
                row(context.text("Printer"), context.text("\(printer.name) · \(printer.connector)"))
                row(context.text("Filament"), context.text("\(filament.name) \(filament.material) · \(model.grams) g"))
                row(context.text("Layer height"), "0.20 mm")
                row(context.text("Time"), Duration.seconds(model.minutes * 60).formatted(.units(allowed: [.hours, .minutes], width: .abbreviated)))
                row(context.text("Result"), context.text("Finished"))
            }
            Text(context.text("Printed from Thingforge. The slice record keeps the engine version and profiles, so this print can be repeated.",
                              long: "Printed from Thingforge. The slice record keeps the engine version and every profile used, so this exact print can be repeated later on any printer of the same kind."))
                .font(.body)
                .foregroundStyle(.secondary)
            Spacer()
            Text(verbatim: "thingforge · \(model.id).3mf").font(.caption).foregroundStyle(.tertiary)
        }
        .padding(Tokens.Spacing.xxxl)
        .background(.white)
    }

    private func row(_ label: String, _ value: String) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text(label).font(.headline).frame(width: 150, alignment: .leading)
            Text(value).font(.body)
            Spacer()
        }
        .padding(.vertical, Tokens.Spacing.xs)
        .overlay(alignment: .bottom) { Divider() }
    }
}

private struct QuickLookStage: View {
    let context: EntryContext
    @Environment(\.presentsOnAppear) private var presentsOnAppear
    @State private var files: [QuickLookFile] = []
    @State private var previewed: URL?
    @State private var attempts = 0

    /// The files this variant shows: one photo, the PDF, or all three to page through.
    private var shown: [QuickLookFile] {
        switch context.variant {
        case "pdf": files.filter { $0.url.pathExtension == "pdf" }
        case "several": files
        default: Array(files.prefix(1))
        }
    }

    var body: some View {
        NavigationStack {
            content
                .navigationTitle(Text(context.text("Benchy", long: "Benchy, the classic test boat")))
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button(context.text("Preview"), systemImage: "eye") { previewed = shown.first?.url }
                            .disabled(context.state != .full || shown.isEmpty)
                            .accessibilityIdentifier(context.id("preview"))
                    }
                }
        }
        .modifier(QuickLookPresenter(previewed: $previewed, urls: shown.map(\.url), several: context.variant == "several"))
        .onAppear {
            files = QuickLookSamples.files(for: context)
            if presentsOnAppear, context.state == .full { previewed = shown.first?.url }
        }
    }

    @ViewBuilder private var content: some View {
        switch context.state {
        case .empty:
            ContentUnavailableView {
                Label(context.text("No files yet"), systemImage: "doc.on.doc")
            } description: {
                Text(context.text("Photos, PDFs and print summaries you add to this project show here.",
                                  long: "Photos, PDFs, datasheets and print summaries you add to this project show here, ready to preview."))
            } actions: {
                Button(context.text("Add Files"), systemImage: "plus") {}
                    .buttonStyle(.bordered)
                    .accessibilityIdentifier(context.id("add"))
            }
        case .error:
            ContentUnavailableView {
                Label(context.text("Couldn't open the file"), systemImage: "exclamationmark.triangle")
            } description: {
                Text(context.text("print-summary.pdf is still downloading from iCloud, or was moved.",
                                  long: "print-summary.pdf is still downloading from iCloud Drive, or was moved or renamed in Files."))
            } actions: {
                Button(context.text("Retry"), systemImage: "arrow.clockwise") { attempts += 1 }
                    .buttonStyle(.bordered)
                    .accessibilityIdentifier(context.id("retry"))
            }
        default:
            List {
                Section {
                    ForEach(context.state == .loading ? placeholders : shown) { file in
                        Button { previewed = file.url } label: { row(file) }
                            .disabled(context.state == .loading)
                            .accessibilityIdentifier(context.id("file-\(file.url.deletingPathExtension().lastPathComponent)"))
                    }
                } header: {
                    Text(context.text("Files"))
                } footer: {
                    Text(context.text("Tap a file to preview it. Swipe between them in the preview.",
                                      long: "Tap a file to preview it full screen, with zoom and Markup. Swipe sideways to page between them."))
                }
            }
            .redacted(reason: context.state == .loading ? .placeholder : [])
        }
    }

    private var placeholders: [QuickLookFile] {
        (0..<3).map { index in
            QuickLookFile(url: URL.temporaryDirectory.appending(path: "placeholder-\(index)"), title: "Benchy on the plate",
                          detail: "Photo · PNG", systemImage: "photo")
        }
    }

    private func row(_ file: QuickLookFile) -> some View {
        HStack(spacing: Tokens.Spacing.m) {
            thumbnail(file)
            VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                Text(file.title).font(.body).foregroundStyle(.primary)
                Text(file.detail).font(.subheadline).foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
            Image(systemName: "eye").foregroundStyle(.tertiary).accessibilityHidden(true)
        }
        .contentShape(.rect)
    }

    @ViewBuilder private func thumbnail(_ file: QuickLookFile) -> some View {
        let photo = file.url.pathExtension == "png" ? UIImage(contentsOfFile: file.url.path(percentEncoded: false)) : nil
        Group {
            if let photo {
                Image(uiImage: photo).resizable().scaledToFill()
            } else {
                Image(systemName: file.systemImage)
                    .font(.title3)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(.quaternary)
            }
        }
        .frame(width: Tokens.Size.thumbnail, height: Tokens.Size.thumbnail)
        .clipShape(.rect(cornerRadius: Tokens.Radius.s))
        .accessibilityHidden(true)
    }
}

/// `.quickLookPreview(_:)` for one file, `.quickLookPreview(_:in:)` to page through several.
private struct QuickLookPresenter: ViewModifier {
    @Binding var previewed: URL?
    let urls: [URL]
    let several: Bool

    func body(content: Content) -> some View {
        if several {
            content.quickLookPreview($previewed, in: urls)
        } else {
            content.quickLookPreview($previewed)
        }
    }
}
