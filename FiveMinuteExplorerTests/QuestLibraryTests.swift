import Testing
@testable import FiveMinuteExplorer

struct QuestLibraryTests {
  @Test func librarySearchRespectsVisibilityAndChineseTerms() throws {
    let catalog = try BundledQuestCatalog()
    let index = QuestLibraryIndex(catalog.quests)
    #expect(index.quests.count == 572)
    #expect(index.results(for: "  颜色  原地 ").contains { $0.id == 1 })
    #expect(index.results(for: "水星上跳伞").isEmpty)
    #expect(index.results(for: "   ").isEmpty)
    let hidden = try #require(catalog.quests.first { $0.rank == "Experimental" })
    #expect(!index.results(for: hidden.title).contains { $0.id == hidden.id })
    #expect(index.saved([2, hidden.id, 1, -8]).map(\.id) == [2, 1])
    #expect(index.worlds.flatMap(\.quests).count == index.quests.count)
  }
}
