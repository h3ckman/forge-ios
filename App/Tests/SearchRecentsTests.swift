// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import Testing
@testable import Forge

/// The searches kept on this device: newest first, at most twenty, the latest three shown, no
/// duplicates, and Clear.
@Suite("Search's recent searches")
struct SearchRecentsTests {
    @Test func newestFirst() {
        var recents = SearchRecents()
        recents.add("hook")
        recents.add("cube")
        #expect(recents.all == ["cube", "hook"])
    }

    @Test func keepsAtMostTwentyAndShowsThree() {
        var recents = SearchRecents()
        for index in 1...25 { recents.add("query \(index)") }
        #expect(recents.all.count == SearchRecents.limit)
        #expect(recents.all.first == "query 25")
        #expect(recents.all.last == "query 6")
        #expect(recents.latest == ["query 25", "query 24", "query 23"])
        #expect(recents.hasMore)
    }

    @Test func noDuplicatesTheLatestWins() {
        var recents = SearchRecents(["hook", "cube"])
        recents.add("  Hook ")
        recents.add("Crème")
        recents.add("creme")
        #expect(recents.all == ["creme", "Hook", "cube"])
    }

    @Test func blankQueriesArentKept() {
        var recents = SearchRecents()
        recents.add("   ")
        #expect(recents.isEmpty)
    }

    @Test func clearAndRemove() {
        var recents = SearchRecents(["a", "b", "c", "d"])
        recents.remove("B")
        #expect(recents.all == ["a", "c", "d"])
        #expect(!recents.hasMore)
        recents.clear()
        #expect(recents.isEmpty)
    }

    @Test func storedAsText() {
        let recents = SearchRecents(["cube", "hook"])
        #expect(SearchRecents(rawValue: recents.rawValue) == recents)
        #expect(SearchRecents(rawValue: "not json") == nil)
    }
}
