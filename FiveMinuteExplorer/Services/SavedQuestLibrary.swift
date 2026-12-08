import Combine
import Foundation

/// An ordered personal shelf. Session resets and recommendation changes never alter it.
@MainActor
final class SavedQuestLibrary: ObservableObject {
  @Published private(set) var ids: [Int]
  private let defaults: UserDefaults
  private static let key = "saved-quest-ids-v1"

  init(defaults: UserDefaults = .standard) {
    self.defaults = defaults
    var seen = Set<Int>()
    ids = (defaults.array(forKey: Self.key) as? [Int] ?? [])
      .filter { $0 > 0 && seen.insert($0).inserted }
  }

  func removeAll() {
    defaults.removeObject(forKey: Self.key)
    ids.removeAll()
  }

  func toggle(_ id: Int) {
    guard id > 0 else { return }
    if let index = ids.firstIndex(of: id) {
      ids.remove(at: index)
    } else {
      ids.insert(id, at: 0)
    }
    defaults.set(ids, forKey: Self.key)
  }
}
