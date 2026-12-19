// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI
import UIKit

extension Samples {
    /// The flow patterns' sample words: features for What's New and the welcome, onboarding's
    /// goals, and the steps each goal brings. Made up, and ours (rule 54).
    enum Flows {
        struct Feature: Identifiable {
            let id: String
            let title: String
            let detail: String
            let systemImage: String
            let color: Color
        }

        /// What's New in a release.
        static let release: [Feature] = [
            Feature(id: "measure", title: "Measure", detail: "Measure a part with the camera, then model a fit around it.",
                    systemImage: "ruler.fill", color: .orange),
            Feature(id: "filters", title: "Library Filters", detail: "Narrow your models by material, printer and time.",
                    systemImage: "line.3.horizontal.decrease", color: .teal),
            Feature(id: "live", title: "Live Activity", detail: "Follow a print from the Lock Screen and the Dynamic Island.",
                    systemImage: "printer.fill", color: .green),
            Feature(id: "spools", title: "Spools", detail: "Keep track of every spool and the grams left on it.",
                    systemImage: "circle.circle.fill", color: .red),
        ]

        /// What the app is for, at the first launch.
        static let welcome: [Feature] = [
            Feature(id: "print", title: "Print", detail: "Send models to your printer and follow them live.",
                    systemImage: "printer.fill", color: .orange),
            Feature(id: "discover", title: "Discover", detail: "Find models to print, with their licenses kept.",
                    systemImage: "safari.fill", color: .blue),
            Feature(id: "make", title: "Make", detail: "Scan an object, or make a part from a few numbers.",
                    systemImage: "wand.and.stars", color: .purple),
        ]

        /// Onboarding's question: what someone wants to do first (forge D-36).
        static let goals: [Feature] = [
            Feature(id: "print", title: "Print on my printer", detail: "Connect a printer you already have.",
                    systemImage: "printer.fill", color: .orange),
            Feature(id: "discover", title: "Find models", detail: "Browse and save models to print later.",
                    systemImage: "safari.fill", color: .blue),
            Feature(id: "scan", title: "Scan objects", detail: "Turn something on your desk into a model.",
                    systemImage: "camera.viewfinder", color: .pink),
            Feature(id: "make", title: "Make parts", detail: "Brackets, bins and knobs from a few numbers.",
                    systemImage: "wand.and.stars", color: .purple),
        ]

        /// The step each goal adds to onboarding, after the question. On the main actor, where it
        /// reads the device's name.
        @MainActor static let goalSteps: [String: Feature] = [
            "print": Feature(id: "print", title: "Find Your Printer",
                             detail: "Thingforge looks for Moonraker and OctoPrint on this network. You can add it later in Printer.",
                             systemImage: "wifi", color: .orange),
            "discover": Feature(id: "discover", title: "Pick Your Sources",
                                detail: "Choose the catalogs Discover searches. Each model keeps its author and license.",
                                systemImage: "safari.fill", color: .blue),
            "scan": Feature(id: "scan", title: "Camera Access",
                            detail: "Scanning uses the camera. Photos and models stay on this \(UIDevice.current.localizedModel).",
                            systemImage: "camera.fill", color: .pink),
            "make": Feature(id: "make", title: "Your Units",
                            detail: "Generators measure in millimeters or inches, as you like.",
                            systemImage: "ruler.fill", color: .purple),
        ]
    }
}

extension Samples.Flows.Feature {
    /// As a What's New feature, with the sample language, and an Open when given.
    func feature(_ context: EntryContext, open: (() -> Void)? = nil) -> WhatsNewSheet.Feature {
        WhatsNewSheet.Feature(id: id, title: Text(context.text(title)), detail: Text(context.text(detail)),
                              systemImage: systemImage, color: color, open: open)
    }
}
