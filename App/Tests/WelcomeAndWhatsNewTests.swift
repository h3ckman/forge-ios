// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import Testing
@testable import Forge

private func freshDefaults() -> UserDefaults {
    UserDefaults(suiteName: "welcome-tests-\(UUID().uuidString)")!
}

/// What's New shows once after an update, and never on a first install.
@Suite("What's New") struct WhatsNewTests {
    @Test func aFirstInstallShowsNothing() {
        let defaults = freshDefaults()
        #expect(!WhatsNew.isDue(defaults: defaults, version: "1.2", welcomeSeen: false))
        // Closing the welcome records the version, so the next launch shows nothing either.
        WhatsNew.markShown(defaults: defaults, version: "1.2")
        #expect(!WhatsNew.isDue(defaults: defaults, version: "1.2", welcomeSeen: true))
    }

    @Test func anUpdateShowsOnce() {
        let defaults = freshDefaults()
        WhatsNew.markShown(defaults: defaults, version: "1.1")
        #expect(WhatsNew.isDue(defaults: defaults, version: "1.2", welcomeSeen: true))
        WhatsNew.markShown(defaults: defaults, version: "1.2")
        #expect(!WhatsNew.isDue(defaults: defaults, version: "1.2", welcomeSeen: true))
        #expect(defaults.string(forKey: WhatsNew.lastVersionKey) == "1.2")
    }

    /// Someone who closed the welcome before What's New existed sees it once.
    @Test func anEarlierWelcomeCountsAsAnUpdate() {
        let defaults = freshDefaults()
        #expect(WhatsNew.isDue(defaults: defaults, version: "1.2", welcomeSeen: true))
    }

    @Test func noVersionShowsNothing() {
        #expect(!WhatsNew.isDue(defaults: freshDefaults(), version: "", welcomeSeen: true))
    }
}

/// The notification primer shows once, and only while iOS has never asked.
@Suite("Notification primer") struct NotificationPrimerTests {
    @Test func showsOnce() {
        let defaults = freshDefaults()
        #expect(NotificationPrimer.isDue(defaults: defaults, iOSHasAsked: false))
        NotificationPrimer.markShown(defaults: defaults)
        #expect(!NotificationPrimer.isDue(defaults: defaults, iOSHasAsked: false))
    }

    @Test func neverAfterIOSAsked() {
        #expect(!NotificationPrimer.isDue(defaults: freshDefaults(), iOSHasAsked: true))
    }
}

/// The help library lists every page once, in its sections.
@Suite("Help library") struct HelpShelfTests {
    @Test func everyPageOnce() {
        let listed = HelpShelf.sections(HelpPage.all).flatMap { $0.pages.map(\.id) }
        #expect(listed.count == HelpPage.all.count)
        #expect(Set(listed) == Set(HelpPage.all.map(\.id)))
        #expect(HelpShelf.sections(HelpPage.all).first?.shelf == .start)
    }

    @Test func aNewPageGoesUnderMore() {
        let page = HelpPage(topic: HelpTopic(rawValue: "new-topic"), markdown: "# New\nText.")
        let sections = HelpShelf.sections([page])
        #expect(sections.map(\.shelf) == [.more])
    }
}
