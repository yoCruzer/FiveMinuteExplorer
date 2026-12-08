import Foundation
import SwiftData
import Testing

@testable import FiveMinuteExplorer

@MainActor
struct ExplorerStartupTests {
  @Test func transientOpenFailureCanRetryWithoutCreatingAnotherReadySession() throws {
    let id = UUID().uuidString
    let isolated = ["FME_UI_TEST_STORE": id]
    var attempts = 0
    let startup = ExplorerStartup {
      attempts += 1
      if attempts == 1 { throw CocoaError(.fileReadNoPermission) }
      return try ExplorerStartup.liveSession(environment: isolated)
    }
    startup.open()
    guard case .failed = startup.phase else { Issue.record("Expected retry screen"); return }
    startup.open()
    guard case let .ready(session) = startup.phase else { Issue.record("Retry failed"); return }
    #expect(!session.store.hasSeenIntro && session.store.recentEvents.isEmpty)
    session.store.completeIntro()
    let quest = try #require(session.store.currentQuest)
    session.store.recordTaste(more: true)
    session.saved.toggle(quest.id)
    startup.open()
    #expect(attempts == 2)
    let reopened = try ExplorerStartup.liveSession(environment: isolated)
    #expect(reopened.store.hasSeenIntro && reopened.store.currentQuest == quest && reopened.store.currentTaste == true)
    #expect(reopened.saved.ids == [quest.id] && !reopened.store.recentEvents.isEmpty)
    let other = try ExplorerStartup.liveSession(environment: ["FME_UI_TEST_STORE": UUID().uuidString])
    #expect(!other.store.hasSeenIntro && other.saved.ids.isEmpty && other.store.recentEvents.isEmpty)
    other.store.completeIntro()
    try other.store.eraseLocalHistory()
    other.saved.removeAll()
    let untouched = try ExplorerStartup.liveSession(environment: isolated)
    #expect(untouched.saved.ids == [quest.id] && untouched.store.currentTaste == true)
    #expect(untouched.store.recentEvents.contains { $0.type == QuestEventType.moreLikeThis.rawValue })
    #expect(throws: (any Error).self) {
      _ = try ExplorerStartup.liveSession(environment: ["FME_UI_TEST_STORE": "invalid"])
    }
  }
}
