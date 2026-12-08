import Combine
import SwiftData
import SwiftUI

@main
struct FiveMinuteExplorerApp: App {
  @StateObject private var startup = ExplorerStartup()

  var body: some Scene {
    WindowGroup {
      Group {
        switch startup.phase {
        case .loading:
          ProgressView("正在打开探索记录")
        case .ready(let session):
          ContentView(store: session.store, savedQuests: session.saved)
            .modelContainer(session.container)
        case .failed:
          ContentUnavailableView {
            Label("暂时无法打开本机记录", systemImage: "externaldrive.badge.exclamationmark")
          } description: {
            Text("请检查设备剩余空间，再试一次。现有记录将保留。")
          } actions: {
            Button("重新打开") { startup.open() }
              .buttonStyle(.borderedProminent)
          }
        }
      }
      .task { if case .loading = startup.phase { startup.open() } }
    }
  }
}

@MainActor
final class ExplorerStartup: ObservableObject {
  struct Session {
    let container: ModelContainer
    let store: ExplorerStore
    let saved: SavedQuestLibrary
  }

  enum Phase {
    case loading, ready(Session), failed
  }

  @Published private(set) var phase: Phase = .loading
  private let makeSession: () throws -> Session

  init(makeSession: (() throws -> Session)? = nil) {
    self.makeSession = makeSession ?? { try ExplorerStartup.liveSession() }
  }

  func open() {
    if case .ready = phase { return }
    do { phase = .ready(try makeSession()) }
    catch { phase = .failed }
  }

  static func liveSession(environment: [String: String] = ProcessInfo.processInfo.environment) throws -> Session {
    let container: ModelContainer
    let defaults: UserDefaults
    let exportRoot: URL
    if let token = environment["FME_UI_TEST_STORE"] {
      // An invalid test setup must never fall through to the user's store.
      #if DEBUG
      guard let uuid = UUID(uuidString: token),
            let isolated = UserDefaults(suiteName: "FME-UI-Tests-" + uuid.uuidString)
      else { throw CocoaError(.fileReadInvalidFileName) }
      defaults = isolated
      exportRoot = FileManager.default.temporaryDirectory
        .appendingPathComponent("FME-UI-Tests", isDirectory: true)
        .appendingPathComponent(uuid.uuidString, isDirectory: true)
      try FileManager.default.createDirectory(at: exportRoot, withIntermediateDirectories: true)
      let config = ModelConfiguration(url: exportRoot.appendingPathComponent("events.store"))
      container = try ModelContainer(for: QuestEventRecord.self, configurations: config)
      #else
      throw CocoaError(.featureUnsupported)
      #endif
    } else {
      // Only construct the session and preference store once the actual history is readable.
      container = try ModelContainer(for: QuestEventRecord.self)
      defaults = .standard
      exportRoot = FileManager.default.temporaryDirectory
    }
    return Session(container: container,
      store: ExplorerStore(modelContext: container.mainContext,
        persistence: SessionPersistence(defaults: defaults), exportDirectory: exportRoot),
      saved: SavedQuestLibrary(defaults: defaults))
  }
}
