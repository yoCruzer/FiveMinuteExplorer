import Foundation

/// Built once when the catalog opens. Search and every shelf share the same eligibility rules.
struct QuestLibraryIndex {
  struct Shelf: Identifiable {
    let title: String
    let source: String
    let detail: String
    let symbol: String
    let quests: [QuestDefinition]
    var id: String { source + ":" + detail }
  }

  let quests: [QuestDefinition]
  let states: [Shelf]
  let worlds: [Shelf]
  let contexts: [Shelf]
  private let lookup: [Int: QuestDefinition]
  private let searchEntries: [String]

  init(_ catalog: [QuestDefinition]) {
    let ordered = QuestMatchingPolicy.libraryQuests(catalog)
    quests = ordered
    lookup = Dictionary(uniqueKeysWithValues: ordered.map { ($0.id, $0) })
    let stateEntries = ExplorerState.allCases.map { state in
      Shelf(title: state.title, source: "explore_state", detail: state.sourceDetail,
            symbol: Self.stateSymbol(state), quests: ordered.filter { QuestMatchingPolicy.stateFit($0, state: state) >= 0.75 })
    }
    states = (stateEntries + [
      Shelf(title: "有点怪", source: "explore_state", detail: "weird", symbol: "sparkles",
            quests: ordered.filter { $0.moods.contains("Weird") }),
      Shelf(title: "想创造 / 拍照", source: "explore_state", detail: "create", symbol: "camera",
            quests: ordered.filter { $0.world == "Imagine & Create" })
    ]).filter { !$0.quests.isEmpty }
    worlds = WorldPresentation.ordered.map { world in
      Shelf(title: WorldPresentation.title(for: world), source: "explore_world", detail: world,
            symbol: "circle.grid.2x2", quests: ordered.filter { $0.world == world })
    }.filter { !$0.quests.isEmpty }
    contexts = ContextProfile.allCases.map { profile in
      Shelf(title: profile.title, source: "explore_context", detail: profile.rawValue,
            symbol: "mappin", quests: ordered.filter(profile.matches))
    }.filter { !$0.quests.isEmpty }
    searchEntries = ordered.map { quest in
      let contexts = ContextProfile.allCases.filter { $0.matches(quest) }.map(\.title)
      let states = ExplorerState.allCases.filter { QuestMatchingPolicy.stateFit(quest, state: $0) >= 0.75 }.map(\.title)
      return ([quest.title, quest.text, WorldPresentation.title(for: quest.world),
               quest.localizedMovement] + contexts + states).joined(separator: " ")
    }
  }

  func saved(_ ids: [Int]) -> [QuestDefinition] { ids.compactMap { lookup[$0] } }

  func results(for query: String) -> [QuestDefinition] {
    let words = query.split(whereSeparator: \.isWhitespace).map(String.init)
    guard !words.isEmpty else { return [] }
    return quests.indices.compactMap { i in
      words.allSatisfy { searchEntries[i].localizedCaseInsensitiveContains($0) } ? quests[i] : nil
    }
  }

  private static func stateSymbol(_ state: ExplorerState) -> String {
    switch state {
    case .easy: "leaf"
    case .calm: "water.waves"
    case .think: "lightbulb"
    case .move: "figure.walk"
    case .listen: "waveform"
    case .doNothing: "pause.circle"
    }
  }
}
