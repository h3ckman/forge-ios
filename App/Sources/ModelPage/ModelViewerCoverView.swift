// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import ModelViewer
import ModelViewerWGPU
import ProjectFormat
import SwiftUI

/// View in 3D: the model filling a dark full-screen cover to turn and zoom (SWIFTUI-59). Looking
/// never changes anything; Print… leads on to the plate. Presented with `.zoomTransition` from
/// the button that opened it, by the model page and by Library.
struct ModelViewerCoverView: View {
    /// The zoom source of the model page's View in 3D.
    static let zoomID = "model.view-3d"

    private enum Phase {
        case loading
        case loaded(PreviewModel)
        case failed(String)
    }

    let title: String
    /// Reads the model: downloads it, builds it, or reads a Library file.
    let load: @MainActor () async throws -> PreviewModel
    /// Print…, run once the cover has closed; nil leaves it out.
    let print: (() -> Void)?
    @State private var phase = Phase.loading
    @State private var attempt = 0
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            content
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(.background)
                .navigationTitle(title)
                .toolbarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button(role: .close) { dismiss() }
                    }
                    if let print {
                        ToolbarItem(placement: .primaryAction) {
                            Button {
                                dismiss()
                                print()
                            } label: {
                                Label(String(localized: "Print…", table: "Discover", comment: "Model page: puts the model on the plate"),
                                      systemImage: "printer")
                                    .labelStyle(.titleOnly)
                            }
                            .buttonStyle(.glassProminent)
                            .accessibilityIdentifier("model.viewer.print")
                        }
                    }
                }
        }
        .preferredColorScheme(.dark)
        .task(id: attempt) {
            phase = .loading
            do {
                phase = .loaded(try await load())
            } catch {
                phase = .failed(error.localizedDescription)
            }
        }
    }

    @ViewBuilder private var content: some View {
        switch phase {
        case .loading:
            VStack(spacing: Tokens.Spacing.m) {
                ProgressView()
                Text("Getting the model…", tableName: "Discover", comment: "View in 3D: while the model downloads or is read")
                    .foregroundStyle(.secondary)
            }
        case .loaded(let model):
            ModelView(model: model, background: .black)
                .ignoresSafeArea(edges: .bottom)
                .accessibilityIdentifier("model.viewer")
        case .failed(let reason):
            ContentUnavailableView {
                Label(String(localized: "Couldn't Show the Model", table: "Discover", comment: "View in 3D: the model couldn't be read"),
                      systemImage: "exclamationmark.triangle")
            } description: {
                Text(reason)
            } actions: {
                Button(String(localized: "Try Again", table: "Discover", comment: "View in 3D: reads the model again")) { attempt += 1 }
                    .actionButton(.secondary)
            }
        }
    }
}

extension ModelViewerCoverView {
    /// A Library file, read in place (an iCloud-only file downloads first).
    init(file: ProjectFile, projects: ProjectsStore, print: (() -> Void)?) {
        self.init(title: file.url.deletingPathExtension().lastPathComponent,
                  load: { await ModelPageWork.previewModel(try await projects.models(in: file)) },
                  print: print)
    }
}
