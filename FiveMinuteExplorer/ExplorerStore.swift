import Combine
import Foundation
import SwiftData

@MainActor
final class ExplorerStore: ObservableObject {
  @Published private(set) var quests: [QuestDefinition] = []
  @Published private(set) var currentQuest: QuestDefinition?
  @Published private(set) var catalogVersion = "—"
  @Published private(set) var catalogError: String?
  @Published private(set) var selectedState: ExplorerState?
  @Published private(set) var activeContexts: [String] = ["Anywhere"]
  @Published private(set) var contextProfile: ContextProfile?
  @Published private(set) var recommendationUnavailable = false
  @Published private(set) var recentEvents: [QuestEventRecord] = []
  @Published private(set) var lastRecommendationSource = "—"
  @Published private(set) var lastRecommendationScore = "—"
  @Published private(set) var diagnostics: [String] = []
  @Published var hasSeenIntro: Bool
  @Published var isExplorePresented = false
  @Published var isLabPresented = false
  @Published var isSkipHelpPresented = false
  @Published var isFeedbackPresented = false
  @Published private(set) var isExporting = false
  @Published private(set) var exportURL: URL?
  @Published private(set) var exportError: String?

  @Published private var tastesBySeed: [Int: Bool] = [:]

  var reflectionQuest: QuestDefinition? {
    snapshot.pendingReflection.flatMap { catalog?.quest(id: $0.seedID) }
  }

  var currentTaste: Bool? {
    currentQuest.flatMap { tastesBySeed[$0.id] }
  }

  private let modelContext: ModelContext
  private let exportDirectory: URL
  private let persistence: SessionPersistence
  private var catalog: BundledQuestCatalog?
  private var recommendationEngine: RecommendationEngineV1?
  private var recommendationConfiguration: RecommendationConfiguration?
  private var snapshot: QuestSessionSnapshot
  private var pendingSkipQuest: QuestDefinition?
  private var started = false
  private var openExploreAfterSkipDismissal = false
  private let clock: () -> Date
  private let randomSeed: () -> UInt64

  var surface: AppSurface {
    if !hasSeenIntro { return .intro }
    if isFeedbackPresented { return .feedback }
    if isSkipHelpPresented { return .skipHelp }
    if isLabPresented { return .lab }
    if isExplorePresented { return .explore }
    return .home
  }

  init(
    modelContext: ModelContext,
    persistence providedPersistence: SessionPersistence? = nil,
    exportDirectory: URL = FileManager.default.temporaryDirectory,
    clock: @escaping () -> Date = Date.init,
    randomSeed: @escaping () -> UInt64 = { UInt64.random(in: UInt64.min...UInt64.max) }
  ) {
    self.exportDirectory = exportDirectory
    self.clock = clock
    self.randomSeed = randomSeed
    self.modelContext = modelContext
    let persistence = providedPersistence ?? SessionPersistence()
    self.persistence = persistence
    hasSeenIntro = persistence.hasSeenIntro
    snapshot = persistence.load() ?? QuestSessionSnapshot()

    do {
      let catalog = try BundledQuestCatalog()
      let configuration = try RecommendationConfiguration.bundled()
      self.catalog = catalog
      recommendationConfiguration = configuration
      recommendationEngine = RecommendationEngineV1(configuration: configuration)
      quests = catalog.quests
      catalogVersion = catalog.catalogVersion
      currentQuest = snapshot.activeQuestID.flatMap(catalog.quest(id:))
      selectedState = snapshot.selectedState
      activeContexts = snapshot.activeContexts
      contextProfile = snapshot.contextProfile
    } catch {
      catalogError = error.localizedDescription
      diagnostics.append("目录载入失败：\(error.localizedDescription)")
    }

    if let saved = persistence.tastes {
      tastesBySeed = saved
    } else {
      // Older builds recorded these choices but did not use them in recommendations.
      let more = QuestEventType.moreLikeThis.rawValue
      let less = QuestEventType.lessLikeThis.rawValue
      do {
        let records = try modelContext.fetch(FetchDescriptor<QuestEventRecord>(
          predicate: #Predicate { $0.type == more || $0.type == less },
          sortBy: [SortDescriptor(\.timestamp)]))
        for record in records {
          if let seed = record.seedID { tastesBySeed[seed] = record.type == more }
        }
        persistence.tastes = tastesBySeed
      } catch {
        diagnostics.append("偏好读取失败：\(error.localizedDescription)")
      }
    }
    do {
      recentEvents = try fetchEvents(ascending: false, limit: 40)
    } catch {
      diagnostics.append("事件读取失败：\(error.localizedDescription)")
    }
  }

  func startIfNeeded(now: Date = Date()) {
    guard !started else { return }
    started = true
    appendEvent(.appOpened, quest: currentQuest, timestamp: now)
    guard hasSeenIntro, catalog != nil else { return }
    resume(now: now)
  }

  func completeIntro(now: Date = Date()) {
    persistence.hasSeenIntro = true
    hasSeenIntro = true
    if currentQuest == nil || snapshot.sessionID == nil {
      startNewSession(now: now)
    }
  }

  func resetIntro() {
    persistence.hasSeenIntro = false
    persistence.clearSession()
    hasSeenIntro = false
    snapshot = QuestSessionSnapshot()
    currentQuest = nil
    selectedState = nil
    activeContexts = snapshot.activeContexts
    contextProfile = nil
    isLabPresented = false
  }

  func appDidEnterBackground(now: Date = Date()) {
    guard started else { return }
    snapshot.lastBackgroundedAt = now
    snapshot.lastActivityAt = now
    snapshot.backgroundSurface = surface
    persistSnapshot()
    appendEvent(.appBackgrounded, quest: currentQuest, timestamp: now)
  }

  func appDidBecomeActive(now: Date = Date()) {
    guard started, hasSeenIntro else { return }
    resume(now: now)
  }

  private func resume(now: Date) {
    let backgroundedAt = snapshot.lastBackgroundedAt
    let alreadyHandled =
      snapshot.feedbackPromptDismissedSeedID == currentQuest?.id
      || hasFeedbackForCurrentQuest()
    if snapshot.pendingReflection == nil, snapshot.backgroundSurface == .home,
      let sessionID = snapshot.sessionID, let quest = currentQuest,
      SessionPolicy.shouldOfferFeedback(
        backgroundedAt: backgroundedAt,
        now: now,
        hasActiveQuest: currentQuest != nil,
        wasSkipped: snapshot.currentServeSkipped,
        alreadyHandled: alreadyHandled
      )
    {
      snapshot.pendingReflection = ReflectionCandidate(
        sessionID: sessionID, seedID: quest.id,
        selectedState: selectedState, contextProfile: contextProfile)
    }
    // A deliberately skipped/empty focus is still part of the current session.
    let sessionQuestID = currentQuest?.id ?? (snapshot.currentServeSkipped ? -1 : nil)
    if SessionPolicy.shouldStartNewSession(
      activeQuestID: sessionQuestID,
      lastBackgroundedAt: backgroundedAt, lastActivityAt: snapshot.lastActivityAt, now: now)
    {
      startNewSession(now: now)
    }
    snapshot.lastBackgroundedAt = nil
    snapshot.backgroundSurface = nil
    snapshot.lastActivityAt = now
    persistSnapshot()
    if currentQuest == nil && snapshot.currentServeSkipped && !isSkipHelpPresented
      && !isExplorePresented
    {
      updateState(.doNothing)
      serveRecommended(source: "skip_pause")
    }
    presentFeedbackIfPossible()
  }

  func presentFeedbackIfPossible() {
    guard snapshot.pendingReflection != nil, surface == .home else { return }
    isFeedbackPresented = true
  }

  func feedbackPromptDidAppear() {
    guard let candidate = snapshot.pendingReflection,
      !hasEvent(.attentionShiftPromptShown, candidate: candidate)
    else { return }
    appendReflectionEvent(.attentionShiftPromptShown, candidate: candidate)
  }

  func selectState(_ state: ExplorerState?) {
    guard selectedState != state else { return }
    updateState(state)
    serveRecommended(source: "state_change")
  }

  private func updateState(_ state: ExplorerState?) {
    guard selectedState != state else { return }
    snapshot.selectedState = state
    snapshot.consecutiveSkips = 0
    selectedState = state
    persistSnapshot()
    appendEvent(
      .stateChanged,
      quest: currentQuest,
      source: state == nil ? "cleared" : "selected",
      selectedState: state
    )
  }

  func selectContext(_ profile: ContextProfile?) {
    guard contextProfile != profile
      || (profile == .night && !activeContexts.contains("Safe Lit Space")) else { return }
    snapshot.contextProfile = profile
    contextProfile = profile
    activeContexts = profile?.confirmedContexts.sorted() ?? ["Anywhere"]
    snapshot.activeContexts = activeContexts
    persistSnapshot()
    appendEvent(
      .contextChanged, quest: currentQuest, source: profile == nil ? "cleared" : "selected")
  }

  func skipCurrent() {
    guard let quest = currentQuest else { return }
    let nextCount = snapshot.consecutiveSkips + 1
    snapshot.consecutiveSkips = nextCount
    snapshot.currentServeSkipped = true
    snapshot.activeQuestID = nil
    currentQuest = nil
    pendingSkipQuest = quest
    persistSnapshot()
    appendEvent(.questSkipped, quest: quest, source: "one_tap", selectedState: selectedState)
    switch SkipPolicy.action(
      afterConsecutiveSkipCount: nextCount,
      limit: recommendationConfiguration?.guardrails.maxDefaultRerollsBeforeStatePrompt ?? 0)
    {
    case .replaceImmediately:
      serveRecommended(source: "skip_replacement")
      pendingSkipQuest = nil
    case .askForReason:
      isSkipHelpPresented = true
    }
  }

  func resolvePendingSkip(reason: SkipReason) {
    guard let rejected = pendingSkipQuest else { return }
    appendEvent(
      .skipReasonSelected, quest: rejected, source: "reason_prompt",
      selectedState: selectedState, skipReason: reason)
    pendingSkipQuest = nil
    isSkipHelpPresented = false
    if reason == .notNow { updateState(.doNothing) }
    if reason == .contextMismatch { selectContext(nil) }
    snapshot.consecutiveSkips = 0
    persistSnapshot()
    serveRecommended(source: "skip_replacement", adjustment: reason, rejectedWorld: rejected.world)
  }

  func chooseStateFromSkip(_ state: ExplorerState) {
    guard pendingSkipQuest != nil else { return }
    pendingSkipQuest = nil
    isSkipHelpPresented = false
    updateState(state)
    snapshot.consecutiveSkips = 0
    serveRecommended(source: "state_change")
  }

  func openExploreFromSkip() {
    pendingSkipQuest = nil
    openExploreAfterSkipDismissal = true
    isSkipHelpPresented = false
  }

  func skipHelpDidDismiss() {
    if pendingSkipQuest != nil {
      pendingSkipQuest = nil
      updateState(.doNothing)
      serveRecommended(source: "skip_pause")
    }
    if openExploreAfterSkipDismissal {
      openExploreAfterSkipDismissal = false
      isExplorePresented = true
    }
  }

  func exploreDidDismiss() {
    if currentQuest == nil && snapshot.currentServeSkipped && pendingSkipQuest == nil {
      updateState(.doNothing)
      serveRecommended(source: "skip_pause")
    }
    presentFeedbackIfPossible()
  }

  func selectFromLibrary(
    _ quest: QuestDefinition,
    source: String,
    sourceDetail: String
  ) {
    if source == "explore_state",
      let state = ExplorerState.allCases.first(where: { $0.sourceDetail == sourceDetail })
    {
      updateState(state)
    }
    if source == "explore_context", let profile = ContextProfile(rawValue: sourceDetail) {
      selectContext(profile)
    }
    appendEvent(
      .questSelectedFromLibrary,
      quest: quest,
      source: source,
      sourceDetail: sourceDetail,
      selectedState: selectedState
    )
    snapshot.consecutiveSkips = 0
    serve(quest, source: source, scoreSummary: "用户从有限书架中选择", sourceDetail: sourceDetail)
    isExplorePresented = false
  }

  func recordTaste(more: Bool) {
    guard let currentQuest, currentTaste != more else { return }
    tastesBySeed[currentQuest.id] = more
    persistence.tastes = tastesBySeed
    appendEvent(
      more ? .moreLikeThis : .lessLikeThis,
      quest: currentQuest,
      source: "quest_menu",
      selectedState: selectedState
    )
  }

  func submitFeedback(_ value: FeedbackValue) {
    guard let candidate = snapshot.pendingReflection else { return }
    appendReflectionEvent(.attentionShiftFeedback, candidate: candidate, feedbackValue: value)
    finishFeedback(candidate)
  }

  func dismissFeedback() {
    guard let candidate = snapshot.pendingReflection else { return }
    appendReflectionEvent(.attentionShiftDismissed, candidate: candidate)
    finishFeedback(candidate)
  }

  private func finishFeedback(_ candidate: ReflectionCandidate) {
    if snapshot.sessionID == candidate.sessionID {
      snapshot.feedbackPromptDismissedSeedID = candidate.seedID
    }
    snapshot.pendingReflection = nil
    persistSnapshot()
    isFeedbackPresented = false
  }

  func exportEvents(now: Date = Date(), directory: URL? = nil) async {
    guard !isExporting else { return }
    isExporting = true
    exportError = nil
    exportURL = nil
    defer { isExporting = false }
    let container = modelContext.container
    let version = catalogVersion
    let recommendation = recommendationConfiguration?.version ?? "unknown"
    let destination = directory ?? exportDirectory
    let worker = Task.detached(priority: .utility) {
      try EventExporter.write(container: container, catalogVersion: version,
        recommendationVersion: recommendation, now: now, directory: destination)
    }
    do {
      exportURL = try await withTaskCancellationHandler {
        try await worker.value
      } onCancel: {
        worker.cancel()
      }
      appendEvent(.eventLogExported, quest: currentQuest, source: "lab", timestamp: now)
    } catch is CancellationError {
      exportError = "已取消生成文件。"
    } catch {
      exportError = "无法生成使用记录文件，请检查剩余空间后重试。"
      diagnostics.append("事件导出失败：\(error.localizedDescription)")
    }
  }

  func eraseLocalHistory() throws {
    if isExporting { throw HistoryEraseError.exportInProgress }
    try EventExporter.removeExports(in: exportDirectory)
    // Do not reset preferences or announce success if deleting the event store fails.
    try modelContext.delete(model: QuestEventRecord.self)
    try modelContext.save()
    persistence.tastes = nil
    tastesBySeed.removeAll()
    recentEvents.removeAll()
    diagnostics.removeAll()
    pendingSkipQuest = nil
    openExploreAfterSkipDismissal = false
    isFeedbackPresented = false
    isExplorePresented = false
    isSkipHelpPresented = false
    lastRecommendationSource = "—"
    lastRecommendationScore = "—"
    recommendationUnavailable = false
    exportURL = nil
    exportError = nil
    resetIntro()
  }

  private func startNewSession(now: Date) {
    let reflection = snapshot.pendingReflection
    pendingSkipQuest = nil
    openExploreAfterSkipDismissal = false
    isSkipHelpPresented = false
    snapshot = QuestSessionSnapshot(
      sessionID: UUID(), lastActivityAt: now, pendingReflection: reflection)
    selectedState = nil
    activeContexts = snapshot.activeContexts
    contextProfile = nil
    currentQuest = nil
    persistSnapshot()
    appendEvent(.sessionStarted, source: "session_default", timestamp: now)
    serveRecommended(source: "session_default")
  }

  private func serveRecommended(
    source: String,
    adjustment: SkipReason? = nil,
    rejectedWorld: String? = nil
  ) {
    guard let recommendationEngine, let recommendationConfiguration else { return }
    var context = makeRecommendationContext(
      cooldownDays: recommendationConfiguration.guardrails.sameSeedCooldownDays
    )
    apply(adjustment: adjustment, to: &context)
    if adjustment == .tasteMismatch, let rejectedWorld { context.avoidedWorlds = [rejectedWorld] }

    guard let result = recommendationEngine.recommend(from: quests, context: context) else {
      diagnostics.append("推荐失败：没有符合当前过滤条件的 Quest")
      currentQuest = nil
      snapshot.activeQuestID = nil
      recommendationUnavailable = true
      persistSnapshot()
      return
    }
    let serendipity = result.usedSerendipity ? " · controlled serendipity" : ""
    serve(
      result.quest,
      source: source,
      scoreSummary: String(
        format: "%.1f · %@%@ · fallback %d", result.totalScore, result.scoreSummary, serendipity,
        result.fallbackLevel),
      result: result
    )
  }

  private func serve(
    _ quest: QuestDefinition,
    source: String,
    scoreSummary: String,
    sourceDetail: String? = nil,
    result: RecommendationResult? = nil
  ) {
    currentQuest = quest
    recommendationUnavailable = false
    snapshot.lastActivityAt = clock()
    snapshot.activeQuestID = quest.id
    snapshot.currentServeSkipped = false
    snapshot.feedbackPromptDismissedSeedID = nil
    persistSnapshot()
    lastRecommendationSource = source
    lastRecommendationScore = scoreSummary
    appendEvent(
      .questServed,
      quest: quest,
      source: source,
      sourceDetail: sourceDetail,
      selectedState: selectedState,
      result: result
    )
  }

  private func makeRecommendationContext(cooldownDays: Int) -> RecommendationContext {
    let cutoff = clock().addingTimeInterval(-Double(cooldownDays) * 86_400)
    let servedType = QuestEventType.questServed.rawValue
    let order = [SortDescriptor(\QuestEventRecord.timestamp, order: .reverse)]
    let recent: [QuestEventRecord]
    let latest: [QuestEventRecord]
    do {
      recent = try modelContext.fetch(FetchDescriptor(
        predicate: #Predicate { $0.type == servedType && $0.timestamp >= cutoff }, sortBy: order))
      if recent.count >= 7 {
        latest = Array(recent.prefix(7))
      } else {
        var tail = FetchDescriptor<QuestEventRecord>(
          predicate: #Predicate { $0.type == servedType }, sortBy: order)
        tail.fetchLimit = 7
        latest = try modelContext.fetch(tail)
      }
    } catch {
      diagnostics.append("推荐历史读取失败：\(error.localizedDescription)")
      // Keep the session usable with its locally known recent history.
      let known = recentEvents.filter { $0.type == servedType }
      return recommendationContext(recent: known.filter { $0.timestamp >= cutoff },
        latest: Array(known.prefix(7)))
    }
    return recommendationContext(recent: recent, latest: latest)
  }

  private func recommendationContext(
    recent: [QuestEventRecord], latest: [QuestEventRecord]
  ) -> RecommendationContext {
    let recentForDiversity = latest.reversed()
    let worldVotes = tastesBySeed.reduce(into: [String: Int]()) { result, choice in
      if let world = catalog?.quest(id: choice.key)?.world {
        result[world, default: 0] += choice.value ? 1 : -1
      }
    }
    let allowedMovement: Set<String> =
      selectedState == .move
      ? ["Stay Here", "Few Steps", "Under 50m", "Short Walk"]
      : ["Stay Here", "Few Steps"]

    return RecommendationContext(
      selectedState: selectedState,
      allowedMovement: allowedMovement,
      activeContexts: Set(activeContexts),
      contextProfile: contextProfile,
      lastServedAt: Dictionary(
        latest.compactMap { event in event.seedID.map { ($0, event.timestamp) } },
        uniquingKeysWith: max),
      latestSeedIDs: Set(latest.prefix(2).compactMap(\.seedID)),
      recentSeedIDs: Set(recent.compactMap(\.seedID)),
      recentWorlds: recentForDiversity.compactMap(\.world),
      recentCanonicalLenses: recentForDiversity.compactMap(\.canonicalLens),
      recentFindHeavy: recentForDiversity.map { event in
        guard let seedID = event.seedID else { return false }
        return catalog?.quest(id: seedID)?.isFindHeavy ?? false
      },
      worldTaste: worldVotes,
      randomSeed: randomSeed()
    )
  }

  private func apply(
    adjustment: SkipReason?,
    to context: inout RecommendationContext
  ) {
    guard let adjustment else { return }
    switch adjustment {
    case .contextMismatch:
      context.avoidContextSpecific = true
    case .movementMismatch:
      context.allowedMovement = ["Stay Here"]
    case .tooMuchEffort:
      context.maximumCognitiveLoad = "Low"
    case .tasteMismatch:
      if let world = currentQuest?.world { context.avoidedWorlds = [world] }
    case .notNow:
      break
    }
  }

  private func hasFeedbackForCurrentQuest() -> Bool {
    guard let currentQuest, let sessionID = snapshot.sessionID else { return false }
    let candidate = ReflectionCandidate(
      sessionID: sessionID, seedID: currentQuest.id,
      selectedState: selectedState, contextProfile: contextProfile)
    return hasEvent(.attentionShiftFeedback, candidate: candidate)
      || hasEvent(.attentionShiftDismissed, candidate: candidate)
  }

  private func hasEvent(_ type: QuestEventType, candidate: ReflectionCandidate) -> Bool {
    let eventType = type.rawValue
    let sessionID = candidate.sessionID
    let seedID = candidate.seedID
    var descriptor = FetchDescriptor<QuestEventRecord>(
      predicate: #Predicate {
        $0.type == eventType && $0.sessionID == sessionID && $0.seedID == seedID
      })
    descriptor.fetchLimit = 1
    do { return try !modelContext.fetch(descriptor).isEmpty } catch {
      diagnostics.append("反馈查询失败：\(error.localizedDescription)")
      return false
    }
  }

  private func appendReflectionEvent(
    _ type: QuestEventType, candidate: ReflectionCandidate,
    feedbackValue: FeedbackValue? = nil
  ) {
    let record = QuestEventRecord(
      timestamp: clock(), type: type, sessionID: candidate.sessionID,
      quest: catalog?.quest(id: candidate.seedID), source: "return_prompt",
      selectedState: candidate.selectedState, feedbackValue: feedbackValue)
    record.contextProfile = candidate.contextProfile?.rawValue
    record.surface = AppSurface.feedback.rawValue
    record.recommendationVersion = recommendationConfiguration?.version
    saveEvent(record)
  }

  private func appendEvent(
    _ type: QuestEventType,
    quest: QuestDefinition? = nil,
    source: String? = nil,
    sourceDetail: String? = nil,
    selectedState: ExplorerState? = nil,
    skipReason: SkipReason? = nil,
    feedbackValue: FeedbackValue? = nil,
    timestamp: Date? = nil,
    result: RecommendationResult? = nil
  ) {
    let record = QuestEventRecord(
      timestamp: timestamp ?? clock(),
      type: type,
      sessionID: snapshot.sessionID,
      quest: quest,
      source: source,
      selectedState: selectedState,
      skipReason: skipReason,
      feedbackValue: feedbackValue
    )
    record.sourceDetail = sourceDetail
    record.surface = surface.rawValue
    record.contextProfile = contextProfile?.rawValue
    record.recommendationVersion = recommendationConfiguration?.version
    record.recommendationScore = result?.totalScore
    record.usedSerendipity = result?.usedSerendipity
    record.fallbackLevel = result?.fallbackLevel
    saveEvent(record)
  }

  private func saveEvent(_ record: QuestEventRecord) {
    modelContext.insert(record)
    do {
      try modelContext.save()
      // This store is the only writer in the application. Maintain its small UI
      // cache without sorting and fetching the event table after every tap.
      let index = recentEvents.firstIndex { $0.timestamp <= record.timestamp } ?? recentEvents.count
      if index < 40 {
        var latest = recentEvents
        latest.insert(record, at: index)
        recentEvents = Array(latest.prefix(40))
      }
    } catch {
      modelContext.rollback()
      diagnostics.append("事件保存失败：\(error.localizedDescription)")
    }
  }

  private func fetchEvents(ascending: Bool, limit: Int? = nil) throws -> [QuestEventRecord] {
    let order: SortOrder = ascending ? .forward : .reverse
    var descriptor = FetchDescriptor<QuestEventRecord>(
      sortBy: [SortDescriptor(\.timestamp, order: order)]
    )
    descriptor.fetchLimit = limit
    return try modelContext.fetch(descriptor)
  }

  private func persistSnapshot() {
    persistence.save(snapshot)
  }
}

private enum HistoryEraseError: LocalizedError {
  case exportInProgress

  var errorDescription: String? {
    switch self {
    case .exportInProgress: "正在生成使用记录文件，请完成后再清除。"
    }
  }
}
