import SwiftUI

struct ContentView: View {
  @ObservedObject var store: ExplorerStore
  @ObservedObject var savedQuests: SavedQuestLibrary
  @Environment(\.scenePhase) private var scenePhase

  var body: some View {
    NavigationStack {
      if store.hasSeenIntro {
        HomeView(store: store)
      } else {
        IntroView { store.completeIntro() }
      }
    }
    .task { store.startIfNeeded() }
    .onChange(of: scenePhase) { _, newPhase in
      switch newPhase {
      case .active: store.appDidBecomeActive()
      case .background: store.appDidEnterBackground()
      case .inactive: break
      @unknown default: break
      }
    }
    .sheet(isPresented: $store.isExplorePresented, onDismiss: store.exploreDidDismiss) {
      ExploreView(quests: store.quests, onSelect: store.selectFromLibrary)
    }
    .sheet(isPresented: $store.isLabPresented, onDismiss: store.presentFeedbackIfPossible) {
      LabView(store: store)
    }
    .sheet(
      isPresented: $store.isSkipHelpPresented,
      onDismiss: store.skipHelpDidDismiss
    ) {
      SkipHelpView(store: store)
        .presentationDetents([.medium, .large])
    }
    .sheet(
      isPresented: $store.isFeedbackPresented,
      onDismiss: store.dismissFeedback
    ) {
      FeedbackPromptView(store: store)
        .presentationDetents([.medium, .large])
        .onAppear { store.feedbackPromptDidAppear() }
    }
    .environmentObject(savedQuests)
  }
}

private struct IntroView: View {
  let onStart: () -> Void

  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 24) {
        ZStack(alignment: .bottomLeading) {
          LinearGradient(colors: [FieldStyle.deepBlue, FieldStyle.blue], startPoint: .bottomLeading, endPoint: .topTrailing)
          FlightPathArt()
          Label("5分钟探索", systemImage: "viewfinder")
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(.white)
            .padding(20)
        }
        .frame(height: 146)
        .clipShape(RoundedRectangle(cornerRadius: 22))
        .accessibilityHidden(true)
        Text("给我 5 分钟，让我重新看见这里")
          .font(.largeTitle.bold())
          .accessibilityAddTraits(.isHeader)
        VStack(alignment: .leading, spacing: 16) {
          Label("抽一张探索卡，留意身边的一点细节。", systemImage: "rectangle.portrait.on.rectangle.portrait")
          Label("读完就收起手机，按自己的节奏试试。", systemImage: "eye")
          Label("合心意的卡片可以收藏，随时再看。", systemImage: "bookmark")
        }
        .font(.body)
        .foregroundStyle(.secondary)
        Button(action: onStart) {
          Label("开始探索", systemImage: "arrow.right")
            .font(.headline)
            .frame(maxWidth: .infinity, minHeight: 42)
        }
        .buttonStyle(.borderedProminent)
        .controlSize(.large)
        .accessibilityHint("翻开第一张探索卡")
      }
      .frame(maxWidth: 520, alignment: .leading)
      .padding(24)
      .frame(maxWidth: .infinity)
    }
  }
}

private struct FeedbackPromptView: View {
  @ObservedObject var store: ExplorerStore

  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 22) {
        HStack(alignment: .top) {
          VStack(alignment: .leading, spacing: 8) {
            if let quest = store.reflectionQuest {
              Text(quest.title)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.secondary)
            }
            Text("刚才有没有留意到平时会错过的东西？")
          }
            .font(.title3.weight(.semibold))
          Spacer()
          Button {
            store.dismissFeedback()
          } label: {
            Image(systemName: "xmark")
              .frame(width: 44, height: 44)
          }
          .accessibilityLabel("暂不回答")
        }
        VStack(spacing: 12) {
          ForEach([FeedbackValue.yes, .no, .notTried], id: \.rawValue) { value in
            Button { store.submitFeedback(value) } label: {
              Text(value.title).frame(maxWidth: .infinity, minHeight: 28)
            }
              .buttonStyle(.bordered)
              .controlSize(.large)
              .frame(maxWidth: .infinity)
          }
        }
        Text("随时可以跳过。回答只保存在这台设备上。")
          .font(.footnote)
          .foregroundStyle(.secondary)
      }
      .padding(24)
    }
  }
}

private struct SkipHelpView: View {
  @ObservedObject var store: ExplorerStore

  var body: some View {
    NavigationStack {
      List {
        Section("哪里不太合适？") {
          ForEach(SkipReason.allCases) { reason in
            Button(reason.title) { store.resolvePendingSkip(reason: reason) }
          }
        }
        Section("换个状态") {
          ForEach(ExplorerState.allCases) { state in
            Button(state.title) { store.chooseStateFromSkip(state) }
          }
        }
        Section {
          Button("去探索更多") { store.openExploreFromSkip() }
        }
      }
      .navigationTitle("换个方向")
      .navigationBarTitleDisplayMode(.inline)
    }
  }
}
