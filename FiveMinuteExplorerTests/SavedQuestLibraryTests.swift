import Foundation
import Testing
@testable import FiveMinuteExplorer

@MainActor
struct SavedQuestLibraryTests {
  @Test func shelfRestoresOrderAndRemovalAcrossLaunches() throws {
    let suite = "test-bookmarks-\(UUID().uuidString)"
    let defaults = try #require(UserDefaults(suiteName: suite))
    defer { defaults.removePersistentDomain(forName: suite) }
    let shelf = SavedQuestLibrary(defaults: defaults)
    shelf.toggle(27)
    shelf.toggle(9)
    let restored = SavedQuestLibrary(defaults: defaults)
    #expect(restored.ids == [9, 27])
    restored.toggle(27)
    #expect(SavedQuestLibrary(defaults: defaults).ids == [9])
    restored.toggle(27)
    #expect(SavedQuestLibrary(defaults: defaults).ids == [27, 9])
    restored.removeAll()
    #expect(restored.ids.isEmpty)
    #expect(SavedQuestLibrary(defaults: defaults).ids.isEmpty)
  }
}
