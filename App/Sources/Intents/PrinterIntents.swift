// SPDX-License-Identifier: AGPL-3.0-only
import AppIntents
import ForgeUI
import Foundation
import PrinterKit
import SwiftUI
import UniformTypeIdentifiers

// Forge's intents (forge D-51: how Siri, Shortcuts and a person's own assistant drive Forge).
// None starts a print or moves the printer on its own (D-17): reading needs nothing, Pause and
// Resume ask first, and Slice a File opens Forge where the person carries on.
// With the overhaul switch on (`OverhaulSwitch.rebuilt`), the printer intents also show the kit's
// snippet cards; with it off, their snippet is `EmptyView`, the API's default for none.

struct PrintTimeLeftIntent: AppIntent {
    static let title: LocalizedStringResource = "Time Left on Print"
    static let description = IntentDescription("Says how long the current print has left and when it should be done.")

    @Parameter(title: "Printer", description: "The selected printer if left empty.")
    var printer: PrinterEntity?

    static var parameterSummary: some ParameterSummary { Summary("Time left on \(\.$printer)") }

    @MainActor
    func perform() async throws -> some IntentResult & ReturnsValue<String> & ProvidesDialog & ShowsSnippetView {
        let (answer, snippet) = try await PrinterAccess.with(printer?.id) { store in
            (PrinterAnswers.timeLeft(store.snapshot, printer: store.printerName), PrinterSnippets.status(of: store))
        }
        guard let snippet else { return .result(value: answer, dialog: "\(answer)", view: EmptyView()) }
        return .result(value: answer, dialog: "\(answer)", view: snippet)
    }
}

struct PrinterStatusIntent: AppIntent {
    static let title: LocalizedStringResource = "Printer Status"
    static let description = IntentDescription("Says what the printer is doing: its state, the print's progress and temperatures.")

    @Parameter(title: "Printer", description: "The selected printer if left empty.")
    var printer: PrinterEntity?

    static var parameterSummary: some ParameterSummary { Summary("Status of \(\.$printer)") }

    @MainActor
    func perform() async throws -> some IntentResult & ReturnsValue<String> & ProvidesDialog & ShowsSnippetView {
        let (answer, snippet) = try await PrinterAccess.with(printer?.id) { store in
            (PrinterAnswers.status(store.snapshot, printer: store.printerName, exportOnly: store.isExportOnly),
             store.isExportOnly ? nil : PrinterSnippets.status(of: store))
        }
        guard let snippet else { return .result(value: answer, dialog: "\(answer)", view: EmptyView()) }
        return .result(value: answer, dialog: "\(answer)", view: snippet)
    }
}

/// What Pause and Resume share: a printer that can control jobs, in the right state, and a
/// confirmation before anything is sent.
enum JobIntentCheck {
    enum Action { case pause, resume }

    /// Why the action can't run now.
    enum Reason: Equatable { case cannotControl, alreadyPaused, alreadyPrinting, nothingPrinting }

    /// Why the action can't run now, in words; nil when it can.
    static func blocker(_ action: Action, snapshot: PrinterSnapshot, canControl: Bool, printer: String) -> String? {
        reason(action, snapshot: snapshot, canControl: canControl).map { words($0, printer: printer) }
    }

    static func reason(_ action: Action, snapshot: PrinterSnapshot, canControl: Bool) -> Reason? {
        guard canControl else { return .cannotControl }
        switch (action, snapshot.job?.state) {
        case (.pause, .printing), (.resume, .paused): return nil
        case (.pause, .paused): return .alreadyPaused
        case (.resume, .printing): return .alreadyPrinting
        default: return .nothingPrinting
        }
    }

    static func words(_ reason: Reason, printer: String) -> String {
        switch reason {
        case .cannotControl: String(localized: "Thingforge can't pause or resume prints on \(printer).")
        case .alreadyPaused: String(localized: "\(printer) is already paused.")
        case .alreadyPrinting: String(localized: "\(printer) is already printing.")
        case .nothingPrinting: String(localized: "\(printer) isn't printing anything.")
        }
    }
}

struct PausePrintIntent: AppIntent {
    static let title: LocalizedStringResource = "Pause Print"
    static let description = IntentDescription("Pauses the current print, after you confirm. The printer parks the head and waits for you to resume.")

    @Parameter(title: "Printer", description: "The selected printer if left empty.")
    var printer: PrinterEntity?

    static var parameterSummary: some ParameterSummary { Summary("Pause the print on \(\.$printer)") }

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog & ShowsSnippetView {
        let (done, snippet) = try await PrinterAccess.with(printer?.id) { store -> (String, PrinterSnippetView?) in
            let name = store.printerName
            if let reason = JobIntentCheck.reason(.pause, snapshot: store.snapshot, canControl: store.can(.jobControlling)) {
                // With the switch on, the print's state is an answer with its card; off, an error as before.
                guard PrinterSnippets.isOn else { throw PrinterAccessError.cannot(JobIntentCheck.words(reason, printer: name)) }
                return (JobIntentCheck.words(reason, printer: name), PrinterSnippets.blocked(reason))
            }
            let file = store.snapshot.job?.file.map(PrinterAnswers.display) ?? String(localized: "the print")
            let actionName = ConfirmationActionName.custom(acceptLabel: "Pause", acceptAlternatives: [], denyLabel: "Keep Printing",
                                                           denyAlternatives: [])
            let dialog: IntentDialog = "Pause \(file) on \(name) at \(PrinterAnswers.percent(store.progress))?"
            if PrinterSnippets.isOn {
                let card = PrinterSnippets.confirmation(.pause, store: store)
                try await requestConfirmation(actionName: actionName, dialog: dialog) { @Sendable in card }
            } else {
                try await requestConfirmation(actionName: actionName, dialog: dialog)
            }
            await store.pause()
            if let error = store.lastError { throw PrinterAccessError.cannot(error) }
            return (String(localized: "Paused \(file) on \(name)."), nil)
        }
        guard let snippet else { return .result(dialog: "\(done)", view: EmptyView()) }
        return .result(dialog: "\(done)", view: snippet)
    }
}

struct ResumePrintIntent: AppIntent {
    static let title: LocalizedStringResource = "Resume Print"
    static let description = IntentDescription("Resumes a paused print, after you confirm. The printer moves again, so check it's clear first.")

    @Parameter(title: "Printer", description: "The selected printer if left empty.")
    var printer: PrinterEntity?

    static var parameterSummary: some ParameterSummary { Summary("Resume the print on \(\.$printer)") }

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog & ShowsSnippetView {
        let (done, snippet) = try await PrinterAccess.with(printer?.id) { store -> (String, PrinterSnippetView?) in
            let name = store.printerName
            if let reason = JobIntentCheck.reason(.resume, snapshot: store.snapshot, canControl: store.can(.jobControlling)) {
                guard PrinterSnippets.isOn else { throw PrinterAccessError.cannot(JobIntentCheck.words(reason, printer: name)) }
                return (JobIntentCheck.words(reason, printer: name), PrinterSnippets.blocked(reason))
            }
            let file = store.snapshot.job?.file.map(PrinterAnswers.display) ?? String(localized: "the print")
            // Resuming moves the printer: ask, every time (D-17).
            let actionName = ConfirmationActionName.custom(acceptLabel: "Resume", acceptAlternatives: [], denyLabel: "Stay Paused",
                                                           denyAlternatives: [])
            let dialog: IntentDialog = "Resume \(file) on \(name)? The printer will move again."
            if PrinterSnippets.isOn {
                let card = PrinterSnippets.confirmation(.resume, store: store)
                try await requestConfirmation(actionName: actionName, dialog: dialog) { @Sendable in card }
            } else {
                try await requestConfirmation(actionName: actionName, dialog: dialog)
            }
            await store.resume()
            if let error = store.lastError { throw PrinterAccessError.cannot(error) }
            return (String(localized: "Resumed \(file) on \(name)."), nil)
        }
        guard let snippet else { return .result(dialog: "\(done)", view: EmptyView()) }
        return .result(dialog: "\(done)", view: snippet)
    }
}

/// Opens a model in a new Workspace, ready to slice. Slicing and printing stay in the app,
/// with the person.
struct SliceFileIntent: AppIntent {
    static let title: LocalizedStringResource = "Slice a File"
    static let description = IntentDescription("Opens a model on Thingforge's plate, ready to slice.")
    static let supportedModes: IntentModes = .foreground

    @Parameter(title: "Model", supportedContentTypes: SliceFileIntent.modelTypes)
    var file: IntentFile

    static var parameterSummary: some ParameterSummary { Summary("Slice \(\.$file)") }

    static var modelTypes: [UTType] {
        [UTType(filenameExtension: "stl"), UTType(filenameExtension: "3mf"), UTType(filenameExtension: "obj"), UTType(filenameExtension: "usdz")]
            .compactMap(\.self)
    }

    @MainActor
    func perform() async throws -> some IntentResult {
        let url = try Self.copyIn(data: file.data, filename: file.filename)
        AppRouter.shared.slice(url)
        return .result()
    }

    /// The file's bytes in the app's own temporary folder: the system's copy may go away
    /// once the intent returns.
    static func copyIn(data: Data, filename: String) throws -> URL {
        let folder = URL.temporaryDirectory.appending(path: "Intents", directoryHint: .isDirectory).appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let name = (filename as NSString).lastPathComponent
        let url = folder.appending(path: name.isEmpty ? "model.stl" : name)
        try data.write(to: url)
        return url
    }
}

struct OpenPrinterIntent: OpenIntent {
    static let title: LocalizedStringResource = "Open Printer"
    static let description = IntentDescription("Shows a printer in Thingforge's Printer tab.")

    @Parameter(title: "Printer") var target: PrinterEntity

    @MainActor
    func perform() async throws -> some IntentResult {
        AppRouter.shared.showPrinter(target.id)
        return .result()
    }
}

struct OpenProjectIntent: OpenIntent {
    static let title: LocalizedStringResource = "Open Project"
    static let description = IntentDescription("Shows a project in Thingforge's Library.")

    @Parameter(title: "Project") var target: ProjectEntity

    @MainActor
    func perform() async throws -> some IntentResult {
        try ProjectRoute.to(target.url, rebuilt: OverhaulSwitch.rebuilt.isOn, projects: .shared)
            .open(name: target.name, router: .shared, library: .shared, projects: .shared)
        return .result()
    }
}

struct ForgeShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: PrintTimeLeftIntent(), phrases: [
            "How long is left on my print in \(.applicationName)",
            "How long is left on my \(.applicationName) print",
            "When will my print be done in \(.applicationName)",
        ], shortTitle: "Time Left", systemImageName: "clock")
        AppShortcut(intent: PrinterStatusIntent(), phrases: [
            "What's my printer doing in \(.applicationName)",
            "\(.applicationName) printer status",
            "Check my printer in \(.applicationName)",
        ], shortTitle: "Printer Status", systemImageName: "printer")
        AppShortcut(intent: PausePrintIntent(), phrases: [
            "Pause my print in \(.applicationName)",
            "Pause my \(.applicationName) print",
        ], shortTitle: "Pause Print", systemImageName: "pause.circle")
        AppShortcut(intent: ResumePrintIntent(), phrases: [
            "Resume my print in \(.applicationName)",
            "Resume my \(.applicationName) print",
        ], shortTitle: "Resume Print", systemImageName: "play.circle")
        AppShortcut(intent: SliceFileIntent(), phrases: [
            "Slice a file in \(.applicationName)",
            "Slice a model with \(.applicationName)",
        ], shortTitle: "Slice a File", systemImageName: "square.stack.3d.up")
        AppShortcut(intent: OpenCameraIntent(), phrases: [
            "Open the camera in \(.applicationName)",
            "Measure a part with \(.applicationName)",
        ], shortTitle: "Open the Camera", systemImageName: "camera.viewfinder")
    }
}
