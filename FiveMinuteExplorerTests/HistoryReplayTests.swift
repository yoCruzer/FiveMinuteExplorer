import Foundation
import SwiftData
import Testing

@testable import FiveMinuteExplorer

@MainActor
struct HistoryReplayTests {
  @Test func populatedHistoryReplay() async throws {
    let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: root) }
    let config = ModelConfiguration(url: root.appendingPathComponent("events.store"))
    let container = try ModelContainer(for: QuestEventRecord.self, configurations: config)
    let now = Date(timeIntervalSince1970: 2_000_000_000)
    let suite = "Replay-\(UUID())"
    let defaults = try #require(UserDefaults(suiteName: suite))
    defer { defaults.removePersistentDomain(forName: suite) }
    let persistence = SessionPersistence(defaults: defaults)
    persistence.hasSeenIntro = true
    let catalog = try BundledQuestCatalog()
    // Populate an independent on-disk store, then reopen through a fresh context.
    var oldIDs = Set<UUID>()
    let seed = ModelContext(container)
    for i in 0..<6000 {
      let old = now.addingTimeInterval(TimeInterval(i) - 90 * 86400)
      let quest = catalog.quests[i % catalog.quests.count]
      let record = QuestEventRecord(timestamp: old, type: i % 5 == 0 ? .questServed : .appOpened, quest: quest)
      oldIDs.insert(record.id)
      seed.insert(record)
      if i % 500 == 499 { try seed.save() }
    }
    let recent = Array(catalog.quests.prefix(20))
    for (i, quest) in recent.enumerated() {
      seed.insert(QuestEventRecord(timestamp: now.addingTimeInterval(Double(i) - 30), type: .questServed, quest: quest))
    }
    try seed.save()
    let context = ModelContext(container)
    let store = ExplorerStore(modelContext: context, persistence: persistence, clock: { now }, randomSeed: { 9 })
    store.startIfNeeded(now: now)
    let excluded = Set(recent.map(\.id))
    var samples: [Double] = []
    for i in 0..<12 {
      let start = ProcessInfo.processInfo.systemUptime
      store.selectState(i.isMultiple(of: 2) ? .calm : .think)
      samples.append((ProcessInfo.processInfo.systemUptime - start) * 1000)
      let id = try #require(store.currentQuest?.id)
      #expect(!excluded.contains(id))
    }
    // A cancellation must leave neither a shareable incomplete file nor a success event.
    let exporting = Task { await store.exportEvents(now: now, directory: root) }
    for _ in 0..<1000 {
      if store.isExporting { break }
      await Task.yield()
    }
    try #require(store.isExporting)
    #expect(throws: (any Error).self) { try store.eraseLocalHistory() }
    exporting.cancel()
    await exporting.value
    #expect(store.exportURL == nil && !store.isExporting)
    let leftovers = try FileManager.default.contentsOfDirectory(atPath: root.path)
    #expect(!leftovers.contains { $0.hasSuffix(".json") || $0.hasSuffix(".partial") })
    await store.exportEvents(now: now, directory: root)
    let exported = try #require(store.exportURL)
    let decoder = JSONDecoder()
    decoder.dateDecodingStrategy = .iso8601
    let envelope = try decoder.decode(QuestEventExportEnvelope.self, from: Data(contentsOf: exported))
    let allIDs = Set(envelope.events.map(\.id))
    #expect(allIDs.count == envelope.events.count)
    #expect(oldIDs.isSubset(of: allIDs))
    // Start opens a session and serves once, then each change records state and serve.
    #expect(envelope.events.count == 6020 + 3 + 24)
    #expect(!envelope.events.contains { $0.type == "event_log_exported" })
    #expect(zip(envelope.events, envelope.events.dropFirst()).allSatisfy { $0.timestamp <= $1.timestamp })
    samples.sort()
    print("HISTORY_REPLAY rows=6020 changes=12 median_ms=\(samples[6]) max_ms=\(samples[11])")
  }
}
