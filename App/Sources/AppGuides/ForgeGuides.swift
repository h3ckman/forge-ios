// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import UniformTypeIdentifiers
import ForgeUI

/// What the app gives guides content (forge D-49, `design/app-guides/README.md`): the app
/// actions and screens it names, and the facts its rules read. Names are listed in forge's
/// guides README so every app implements the same ones.
@MainActor
enum ForgeGuides {
    /// The welcome walkthrough, shown at first launch and from Settings › Help.
    static let welcomeID = "welcome"
    /// Set once the welcome has been closed, however it was closed; the tour's tips wait for it.
    static let welcomeSeen = "welcome.seen"

    enum Action {
        static let useForgeModel = "ai.useForgeModel"
        static let useDeviceModel = "ai.useDeviceModel"
        static let aiOff = "ai.off"
        static let exportOnly = "printer.exportOnly"
        static let useThisDevicesFolder = "projects.useThisDevice"
        /// Settings › Discover › Sources, over the current screen (the sign-in card).
        static let openSources = "discover.openSources"
    }

    /// Sites are offered and none is signed in: the sign-in card may show.
    static let needsSignIn = "discover.needsSignIn"

    enum Screen {
        static let addPrinter = "printer.add"
        static let chooseProjectsFolder = "projects.chooseFolder"
    }

    /// Every action and screen the app knows, for the content check.
    static let actions: Set<String> = [Action.useForgeModel, Action.useDeviceModel, Action.aiOff, Action.exportOnly,
                                       Action.useThisDevicesFolder, Action.openSources, AppGuides.showTipsAction, AppGuides.hideTipsAction]
    static let screens: Set<String> = [Screen.addPrinter, Screen.chooseProjectsFolder]

    /// Connects guides to the app's services.
    static func install(on guides: AppGuides, ai: AIServices, printers: PrinterLibrary = .shared,
                        projects: ProjectsStore = .shared) {
        guides.performAction = { name in
            switch name {
            case Action.useForgeModel:
                // Automatic prefers Forge's model and uses the device's while it downloads (D-51).
                guard ai.forgeModelFits else { return false }
                ai.choice = .automatic
                switch ai.localStore.state {
                case .notDownloaded, .failed: ai.localStore.download()
                default: break
                }
            case Action.useDeviceModel:
                guard ai.onDevice?.isAvailable == true else { return false }
                ai.choice = .appleOnDevice
            case Action.aiOff:
                ai.choice = .off
            case Action.exportOnly:
                printers.select(nil)
            case Action.useThisDevicesFolder:
                await projects.useThisDevice()
            case Action.openSources:
                DiscoverSourcesRequest.shared.open()
            default:
                return false
            }
            return true
        }
        guides.destination = { name, done in
            switch name {
            case Screen.addPrinter:
                AnyView(AddPrinterView(library: printers, showsCancel: false) { done(printers.selected != nil) })
            case Screen.chooseProjectsFolder:
                AnyView(ChooseProjectsFolder(projects: projects, done: done))
            default:
                nil
            }
        }
    }

    /// Facts that mirror the app's settings, so rules and the welcome's choices show the
    /// current state wherever it was changed.
    static func update(_ guides: AppGuides, ai: AIServices?, printers: PrinterLibrary = .shared,
                       projects: ProjectsStore = .shared) {
        let printerConfigured = printers.selected != nil
        guides.set("printer.configured", to: printerConfigured)
        guides.set("setup.printer", to: .string(printerConfigured ? "find" : "exportOnly"))
        guides.set("setup.projects", to: .string(projects.usesChosenFolder ? "folder" : "thisDevice"))
        guides.set("setup.tips", to: .string(guides.showsTips ? "on" : "off"))
        updateSites(guides)
        if let ai {
            let deviceModel = ai.onDevice?.isAvailable == true
            let forgeModel = ai.forgeModelFits
            guides.set("ai.deviceModel.available", to: deviceModel)
            guides.set("ai.forgeModel.offered", to: forgeModel)
            guides.set("ai.forgeModel.downloadSize", to: .string(ai.localStore.state == .ready
                ? String(localized: "Downloaded")
                : ai.localStore.allowsCellular
                    ? String(localized: "One \(ai.forgeModelDownloadSize) download")
                    : String(localized: "One \(ai.forgeModelDownloadSize) download, over Wi-Fi")))
            switch ai.choice {
            case .automatic where forgeModel, .forgeOnDevice: guides.set("setup.ai", to: .string("forgeModel"))
            case .automatic where deviceModel, .appleOnDevice where deviceModel: guides.set("setup.ai", to: .string("device"))
            case .off: guides.set("setup.ai", to: .string("none"))
            default: break
            }
        }
    }
}

extension ForgeGuides {
    /// Mirrors the sites' sign-in state; Search and Discover call it when it changes.
    static func updateSites(_ guides: AppGuides, sites: DiscoverSites = .shared) {
        guides.set(needsSignIn, to: !sites.sites.isEmpty && sites.on.isEmpty)
    }
}

/// The welcome's "Choose a folder" screen: one button that opens the system folder picker.
/// The picker isn't opened on appear: the screen can appear more than once while the
/// walkthrough pushes it, and each appearance would open it again (forge-ios#62).
private struct ChooseProjectsFolder: View {
    let projects: ProjectsStore
    let done: @MainActor (Bool) -> Void
    @State private var choosing = false

    var body: some View {
        ContentUnavailableView {
            Label("Choose a folder", systemImage: "folder.badge.plus")
        } description: {
            Text("Pick the folder where your models and G-code live, for example in iCloud Drive. Thingforge reads it and never moves or changes your files.")
        } actions: {
            Button("Choose Folder…") { choosing = true }.buttonStyle(.borderedProminent)
        }
        .projectsFolderPicker(isPresented: $choosing, store: projects) { done(projects.usesChosenFolder) }
    }
}

extension View {
    /// The first-launch welcome (forge D-49): opens once, until it's been closed. Closing it
    /// any way, "Just start" included, counts.
    func welcomeOnFirstLaunch(_ guides: AppGuides?, enabled: Bool = true) -> some View {
        modifier(WelcomeOnFirstLaunch(guides: guides, enabled: enabled))
    }
}

private struct WelcomeOnFirstLaunch: ViewModifier {
    let guides: AppGuides?
    let enabled: Bool
    @State private var showing = false

    func body(content: Content) -> some View {
        content
            .fullScreenCover(isPresented: $showing, onDismiss: { guides?.set(ForgeGuides.welcomeSeen, to: true) }) {
                if let welcome = guides?.walkthrough(ForgeGuides.welcomeID) {
                    WalkthroughSheet(welcome, detents: [.large])
                }
            }
            .task {
                guard enabled, let guides, guides.walkthrough(ForgeGuides.welcomeID) != nil,
                      guides.fact(ForgeGuides.welcomeSeen) != .bool(true) else { return }
                showing = true
            }
    }
}
