// SPDX-License-Identifier: AGPL-3.0-only
import AppIntents
import CoreSpotlight
import Foundation
import Observation
import PrinterKit
import ProjectFormat

/// Reads Library's projects for the intents and keeps Spotlight's copy of the printers and
/// projects current. Reads only (D-12). Nothing from demo mode reaches Spotlight: while it's on,
/// Library shows only the samples, so Spotlight holds the person's own printers and no projects,
/// and the simulated printer is never indexed.
@MainActor
enum ProjectIndex {
    /// What Spotlight should hold after an update.
    struct Contents {
        /// Printers to index.
        var printers: [PrinterRecord]
        /// Projects to index.
        var projects: [Project]
        /// Every project entity comes out first: demo mode hides the person's folders.
        var removesProjects: Bool
        /// Printer entities to take out, by record id.
        var removedPrinters: [UUID]
    }

    /// The app's one store, so Spotlight and Library share a single read of the folders.
    static func projects(store: ProjectsStore = .shared) async -> [Project] {
        if case .loading = store.state { await store.refresh() }
        guard case .loaded(let root) = store.state else { return [] }
        return root.projects + root.groups.flatMap(\.allProjects)
    }

    /// What Spotlight holds for `printers` and `projects`, with demo mode on or off.
    static func contents(demo: Bool, printers: [PrinterRecord], projects: [Project]) -> Contents {
        let own = printers.filter { $0.id != DemoMode.printerID }
        return demo
            ? Contents(printers: own, projects: [], removesProjects: true, removedPrinters: [DemoMode.printerID])
            : Contents(printers: own, projects: projects, removesProjects: false, removedPrinters: [])
    }

    /// Hands the printers and projects to Spotlight. Called when they may have changed, and at
    /// launch, where it also starts following demo mode.
    static func updateSpotlight(projects: [Project]? = nil, demo: DemoMode = .shared, library: PrinterLibrary = .shared,
                                store: ProjectsStore = .shared) {
        follow(demo, library: library, store: store)
        let printers = library.records
        let isDemo = demo.isOn
        Task {
            let projects: [Project] = if isDemo { [] } else if let projects { projects } else { await Self.projects(store: store) }
            await apply(contents(demo: isDemo, printers: printers, projects: projects), store: store)
        }
    }

    private static func apply(_ contents: Contents, store: ProjectsStore) async {
        if contents.removesProjects { try? await CSSearchableIndex.default().deleteAppEntities(ofType: ProjectEntity.self) }
        if !contents.removedPrinters.isEmpty {
            try? await CSSearchableIndex.default().deleteAppEntities(identifiedBy: contents.removedPrinters, ofType: PrinterEntity.self)
        }
        try? await CSSearchableIndex.default().indexAppEntities(contents.printers.map(PrinterEntity.init))
        guard !contents.projects.isEmpty else { return }
        let entities = await ProjectThumbnails.entities(for: contents.projects, store: store)
        try? await CSSearchableIndex.default().indexAppEntities(entities)
    }

    private static var isFollowingDemo = false

    /// Updates Spotlight each time demo mode turns on or off, for as long as the app runs.
    private static func follow(_ demo: DemoMode, library: PrinterLibrary, store: ProjectsStore) {
        guard !isFollowingDemo else { return }
        isFollowingDemo = true
        observe(demo, library: library, store: store)
    }

    private static func observe(_ demo: DemoMode, library: PrinterLibrary, store: ProjectsStore) {
        withObservationTracking { _ = demo.isOn } onChange: {
            // Called before the change lands: the update runs once `DemoMode.apply()` has swapped
            // Library's folders, and joins the read it started.
            Task { @MainActor in
                await Task.yield()
                if !demo.isOn { await store.refresh() }
                updateSpotlight(demo: demo, library: library, store: store)
                observe(demo, library: library, store: store)
            }
        }
    }
}
