// SPDX-License-Identifier: AGPL-3.0-only
import CatalogKit
import ForgeUI
import SwiftUI

/// The page's actions, full width and stacked (UI-24): Print…, the one filled button, then
/// Download, which becomes a quiet In Library once the model is filed; a link-only model has
/// Get on <Site> instead. Words from decision 3: Print… leads to printing, Open is never a label.
struct ModelPageActionsView: View {
    let subject: ModelPageSubject
    let work: ModelPageWork
    /// An Original's sizes can be built.
    let canBuild: Bool
    let print: () -> Void
    let download: () -> Void
    /// Told whether the big Print… is on screen, so the bar shows the compact one once it isn't.
    let printVisible: (Bool) -> Void
    @Environment(\.openURL) private var openURL

    var body: some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.s) {
            if let item = subject.item {
                switch item.access {
                case .download, .build:
                    printButton
                        .disabled(work.isWorking || !canBuild)
                    downloadButton
                        .disabled(work.isWorking || !canBuild)
                    if let added = work.added {
                        Label {
                            Text("In Library, in the project “\(added.name)”.", tableName: "Discover",
                                 comment: "Model page: under the actions once Download has filed the model; the project's name")
                        } icon: {
                            Image(systemName: "folder")
                        }
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    }
                case .link:
                    if let page = item.pageURL {
                        Button {
                            openURL(page)
                        } label: {
                            Label(String(localized: "Get on \(siteName(page))", table: "Discover",
                                         comment: "Model page: opens a paid or link-only model's page at its site; the site's name"),
                                  systemImage: "arrow.up.forward")
                        }
                        .actionButton(.primary, fillsWidth: true)
                        .accessibilityIdentifier("model.get")
                    }
                }
            } else {
                printButton.disabled(work.isWorking)
            }
        }
        .sensoryFeedback(.success, trigger: work.added)
    }

    private var printButton: some View {
        Button(action: print) {
            if case .printing(let file) = work.working, file != nil {
                working
            } else {
                Label(String(localized: "Print…", table: "Discover", comment: "Model page: puts the model on the plate"), systemImage: "printer")
            }
        }
        .actionButton(.primary, fillsWidth: true)
        .onScrollVisibilityChange(threshold: 0.1, printVisible)
        .accessibilityIdentifier("model.print")
    }

    @ViewBuilder private var downloadButton: some View {
        if work.added != nil {
            // In place of Download for as long as the page is open: a state, not a destination
            // (Alex, 2026-12-18), so it doesn't take a tap.
            Button {} label: {
                Label(String(localized: "In Library", table: "Discover", comment: "Model page: Download, once the model is in Library"),
                      systemImage: "checkmark")
            }
            .actionButton(.secondary, fillsWidth: true)
            .allowsHitTesting(false)
            .accessibilityRemoveTraits(.isButton)
            .accessibilityIdentifier("model.in-library")
        } else {
            Button(action: download) {
                if work.working == .downloading {
                    working
                } else {
                    Label(String(localized: "Download", table: "Discover", comment: "Model page: files the model into Library"),
                          systemImage: "arrow.down.circle")
                }
            }
            .actionButton(.secondary, fillsWidth: true)
            .accessibilityIdentifier("model.download")
        }
    }

    private var working: some View {
        HStack(spacing: Tokens.Spacing.s) {
            ProgressView()
            Text("Downloading…", tableName: "Discover", comment: "Model page: Print… or Download while the files download")
        }
    }

    private func siteName(_ page: URL) -> String {
        subject.source?.name ?? page.host(percentEncoded: false) ?? page.absoluteString
    }
}
