// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import ProjectStore
import SwiftUI

/// The share sheet's page: what came in, and which project it goes to. A task sheet (UI-16):
/// the X leading, the title centered, the check trailing; solid content, with the glass left to
/// the bars (UI-33). Its words are in the Share table (`Share.xcstrings`).
struct ShareView: View {
    @Bindable var model: ShareModel

    var body: some View {
        NavigationStack {
            Group {
                switch model.phase {
                case .collecting:
                    ProgressView {
                        Text("Getting the files…", tableName: "Share", comment: "Share sheet: copying or downloading what was shared")
                    }
                case .failed(let message):
                    ContentUnavailableView {
                        Label {
                            Text("Can't open this in Thingforge", tableName: "Share", comment: "Share sheet: what was shared can't be saved")
                        } icon: {
                            Image(systemName: "exclamationmark.triangle")
                        }
                    } description: {
                        Text(message)
                    }
                case .saved:
                    ContentUnavailableView {
                        Label {
                            Text("Added to Thingforge", tableName: "Share", comment: "Share sheet: saved to the inbox")
                        } icon: {
                            Image(systemName: "checkmark.circle")
                        }
                    } description: {
                        Text("It goes into \(destinationName) the next time you open Thingforge.", tableName: "Share",
                             comment: "Share sheet: saved; the project's name")
                    } actions: {
                        Button(action: model.done) {
                            Text("Done", tableName: "Share", comment: "Share sheet: closes it after saving")
                        }
                        .actionButton(.primary)
                    }
                case .ready, .saving:
                    form
                }
            }
            .navigationTitle(Text("Save to Thingforge", tableName: "Share", comment: "Share sheet: its title"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    if model.phase != .saved { Button(role: .close, action: model.cancel) }
                }
                ToolbarItem(placement: .confirmationAction) {
                    if model.phase == .ready || model.phase == .saving {
                        Button(role: .confirm, action: model.save) {
                            Text("Add", tableName: "Share", comment: "Share sheet: saves to the chosen project")
                        }
                        .disabled(!model.canSave)
                    }
                }
            }
        }
        .tint(Tokens.Color.accent)
        .environment(\.tintColor, Color(Tokens.Color.accent))
        .environment(\.accentFillColor, Color(Tokens.Color.accentFill))
    }

    private var destinationName: String {
        switch model.destination {
        case .newProject: model.projectName
        case .existing(let choice): choice.name
        }
    }

    private var form: some View {
        Form {
            if !model.files.isEmpty {
                Section {
                    ForEach(model.files, id: \.name) { file in
                        Label(file.name, systemImage: "cube")
                    }
                } header: {
                    Text("Files", tableName: "Share", comment: "Share sheet: the files shared")
                }
            } else if let page = model.pageURL {
                Section {
                    Label(page.host() ?? page.absoluteString, systemImage: "link")
                } header: {
                    Text("Link", tableName: "Share", comment: "Share sheet: the page shared")
                } footer: {
                    Text("Thingforge saves the link with a new project. Download the model's files on the page and share them to Thingforge to add them.",
                         tableName: "Share", comment: "Share sheet: a page was shared, not files")
                }
            }
            Section {
                Picker(String(localized: "Project", table: "Share", comment: "Share sheet: which project it goes to"),
                       selection: $model.destination) {
                    Text("New project", tableName: "Share", comment: "Share sheet: a new project for what was shared")
                        .tag(ShareModel.Destination.newProject)
                    ForEach(model.choices) { choice in
                        Text(choice.name).tag(ShareModel.Destination.existing(choice))
                    }
                }
                if model.destination == .newProject {
                    TextField(String(localized: "Project name", table: "Share", comment: "Share sheet: the new project's name"),
                              text: $model.projectName)
                }
            } header: {
                Text("Add to", tableName: "Share", comment: "Share sheet: where it goes")
            }
            Section {
            } footer: {
                Text("Thingforge copies the files; the originals stay where they are.", tableName: "Share",
                     comment: "Share sheet: nothing is moved")
            }
        }
    }
}

#if DEBUG
#Preview("Files") {
    ShareView(model: ShareModel(previewPhase: .ready, files: [.init(name: "Rail Hook.stl"), .init(name: "Rail Hook.3mf")],
                                projectName: "Rail Hook", choices: [ProjectChoice(name: "Desk Organizer", relativePath: "Desk Organizer")]))
}

#Preview("Link") {
    ShareView(model: ShareModel(previewPhase: .ready, pageURL: URL(string: "https://www.printables.com/model/1"), projectName: "Rail Hook"))
}

#Preview("Saved") {
    ShareView(model: ShareModel(previewPhase: .saved, files: [.init(name: "Rail Hook.stl")], projectName: "Rail Hook"))
}

#Preview("Failed") {
    ShareView(model: ShareModel(previewPhase: .failed("Thingforge takes STL, 3MF, OBJ, G-code and USDZ files, and links to them.")))
}

#Preview("Collecting, accessibility size") {
    ShareView(model: ShareModel(previewPhase: .collecting))
        .environment(\.dynamicTypeSize, .accessibility3)
}
#endif
