// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

/// Sample rows for the list, collection and status entries: the shared models repeated to any
/// length the Items control asks for, so 50 and 500 rows stay realistic.
struct ListSampleItem: Identifiable, Hashable, Sendable {
    let id: Int
    let model: Samples.Model

    /// The model's name in the sample language, numbered after the first round of samples.
    func name(_ context: EntryContext) -> String {
        let round = id / Samples.models.count
        let base = context.text(model.name, long: "\(model.name) from \(model.author)")
        return round == 0 ? base : "\(base) \(round + 1)"
    }

    /// Material, weight and time, as a row's second line.
    func detail(_ context: EntryContext) -> String {
        "\(context.text(model.material)) · \(model.grams) g · \(ListSamples.duration(model.minutes))"
    }
}

enum ListSamples {
    static func items(_ count: Int) -> [ListSampleItem] {
        (0..<max(0, count)).map { ListSampleItem(id: $0, model: Samples.models[$0 % Samples.models.count]) }
    }

    static func duration(_ minutes: Int) -> String {
        Duration.seconds(minutes * 60).formatted(.units(allowed: [.hours, .minutes], width: .abbreviated))
    }

    static func celsius(_ value: Int) -> String {
        Measurement(value: Double(value), unit: UnitTemperature.celsius)
            .formatted(.measurement(width: .abbreviated, usage: .asProvided, numberFormatStyle: .number.precision(.fractionLength(0))))
    }

    /// A printer's state in words, so it never rests on colour alone (rule 42).
    static func state(_ printer: Samples.Printer, _ context: EntryContext) -> String {
        switch printer.state {
        case .idle: context.text("Idle")
        case .heating: context.text("Heating")
        case .printing: "\(context.text("Printing")) \(printer.progress.formatted(.percent.precision(.fractionLength(0))))"
        case .paused: context.text("Paused")
        case .done: context.text("Done")
        case .error: context.text("Error")
        case .offline: context.text("Offline")
        }
    }

    /// A projects folder, as a tree for outline lists.
    static let folders: [ListFolder] = [
        ListFolder(name: "Calibration", systemImage: "folder", children: [
            ListFolder(name: "Benchy", systemImage: "cube", children: nil),
            ListFolder(name: "Temperature tower", systemImage: "cube", children: nil),
            ListFolder(name: "Calibration cube", systemImage: "cube", children: nil),
        ]),
        ListFolder(name: "Workshop", systemImage: "folder", children: [
            ListFolder(name: "Storage", systemImage: "folder", children: [
                ListFolder(name: "Gridfinity bin", systemImage: "cube", children: nil),
                ListFolder(name: "Wall hook", systemImage: "cube", children: nil),
            ]),
            ListFolder(name: "Planetary gear", systemImage: "cube", children: nil),
        ]),
        ListFolder(name: "Desk", systemImage: "folder", children: [
            ListFolder(name: "Cable clip", systemImage: "cube", children: nil),
            ListFolder(name: "Spiral vase", systemImage: "cube", children: nil),
        ]),
        ListFolder(name: "tower.gcode", systemImage: "doc.text", children: nil),
    ]
}

struct ListFolder: Identifiable, Hashable, Sendable {
    var id: String { name }
    let name: String
    let systemImage: String
    let children: [ListFolder]?
}

extension EntryContext {
    /// How many rows a list entry shows: none when it's empty or failed, the Items count otherwise.
    func listsRowCount(_ count: Int) -> Int {
        switch state {
        case .empty, .error: 0
        default: count
        }
    }
}

/// A model as a list row: its tile, name and a second line.
struct ListsModelRow: View {
    let item: ListSampleItem
    let context: EntryContext
    var showsTile = true

    var body: some View {
        Label {
            VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                Text(item.name(context))
                Text(item.detail(context)).font(.subheadline).foregroundStyle(.secondary)
            }
        } icon: {
            if showsTile {
                IconTile(systemImage: item.model.systemImage, color: item.model.color, size: .small)
            } else {
                Image(systemName: item.model.systemImage)
            }
        }
        .accessibilityIdentifier(context.id("row.\(item.id)"))
    }
}

/// A model's page, where a row's › leads.
struct ListsModelDetail: View {
    let item: ListSampleItem
    let context: EntryContext

    var body: some View {
        List {
            Section {
                LabeledContent(context.text("Material"), value: context.text(item.model.material))
                LabeledContent(context.text("Filament"), value: "\(item.model.grams) g")
                LabeledContent(context.text("Print time"), value: ListSamples.duration(item.model.minutes))
            }
            Section {
                LabeledContent(context.text("Author"), value: context.text(item.model.author))
                LabeledContent(context.text("License"), value: item.model.license)
            }
        }
        .navigationTitle(item.name(context))
        .navigationBarTitleDisplayMode(.inline)
    }
}

extension View {
    /// Rule 22 for a list or collection: placeholders while loading, and an empty state or an
    /// error with Retry in place of the rows.
    func listsContentState(_ context: EntryContext, isEmpty: Bool, empty: ListsEmpty = .models) -> some View {
        modifier(ListsContentState(context: context, isEmpty: isEmpty, empty: empty))
    }
}

/// What an empty list says, and the one action that fills it.
struct ListsEmpty: Sendable {
    let title: String
    let systemImage: String
    let description: String
    let action: String

    static let models = ListsEmpty(title: "No models yet", systemImage: "cube",
                                   description: "Models you import or capture appear here.", action: "Import a Model")
    static let queue = ListsEmpty(title: "Nothing queued", systemImage: "tray",
                                  description: "Prints you send to this printer wait here.", action: "Add a Print")
    static let temperatures = ListsEmpty(title: "No temperatures yet", systemImage: "thermometer.medium",
                                         description: "Temperatures appear once the printer reports them.", action: "Connect")
}

private struct ListsContentState: ViewModifier {
    let context: EntryContext
    let isEmpty: Bool
    let empty: ListsEmpty
    @State private var retrying = false

    func body(content: Content) -> some View {
        content
            .redacted(reason: context.state == .loading ? .placeholder : [])
            .allowsHitTesting(context.state != .loading)
            .overlay { overlay }
            .task(id: retrying) {
                guard retrying else { return }
                try? await Task.sleep(for: .seconds(1.2))
                retrying = false
            }
    }

    @ViewBuilder private var overlay: some View {
        if context.state == .error {
            if retrying {
                ProgressView()
                    .accessibilityIdentifier(context.id("retrying"))
            } else {
                ContentUnavailableView {
                    Label(context.text("Couldn't load"), systemImage: "exclamationmark.triangle")
                } description: {
                    Text(context.text("The projects folder didn't answer.",
                                      long: "The projects folder in iCloud Drive didn't answer in time."))
                } actions: {
                    Button(context.text("Retry")) { retrying = true }
                        .buttonStyle(.bordered)
                        .accessibilityIdentifier(context.id("retry"))
                }
            }
        } else if context.state != .loading, isEmpty {
            ContentUnavailableView {
                Label(context.text(empty.title), systemImage: empty.systemImage)
            } description: {
                Text(context.text(empty.description))
            } actions: {
                Button(context.text(empty.action)) {}
                    .buttonStyle(.bordered)
                    .accessibilityIdentifier(context.id("empty-action"))
            }
        }
    }
}
