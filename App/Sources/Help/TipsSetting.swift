// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import TipKit

/// Settings › Help › Show tips and Reset tips. TipKit decides when each tip shows, from the
/// rules beside it; every tip's rules also read `showsTips`, so turning it off hides them all.
/// The switch itself is kept in UserDefaults, so resetting tips never turns them back on.
enum TipsSetting {
    static let key = "forge.showsTips"

    @Parameter(.transient) static var showsTips: Bool = true

    static var isOn: Bool {
        get { UserDefaults.standard.object(forKey: key) as? Bool ?? true }
        set {
            UserDefaults.standard.set(newValue, forKey: key)
            showsTips = newValue
        }
    }

    /// Sets TipKit up once, at launch: tips are stored on the device and shown as soon as
    /// their rules hold; each tip's own options limit how often.
    @MainActor static func configure() {
        guard !configured else { return }
        configured = true
        try? Tips.configure([.displayFrequency(.immediate), .datastoreLocation(.applicationDefault)])
        showsTips = isOn
    }
    @MainActor private static var configured = false

    /// The tour, one tip at a time: Discover's, then the Printer tab's once Discover's has
    /// closed. The rebuilt screens show these tips from the group.
    @MainActor static let tour = TipGroup(.ordered) {
        TourStartTip()
        TourPrinterTip()
    }

    /// Every tip the app shows, for Reset tips.
    static var all: [any Tip] {
        [TourStartTip(), DiscoverSignInTip(), TourPrinterTip(), PrinterHealthTip(), PartGoalTip(), ScanGoalTip(),
         WorkspaceGesturesTip(), FirstSliceTip()]
    }

    /// Shows every tip again, from the start, as their rules allow.
    static func resetAll() async {
        for tip in all { await tip.resetEligibility() }
    }
}
