import SwiftUI

struct HomeView: View {
  @ObservedObject var store: ExplorerStore
  @EnvironmentObject private var savedQuests: SavedQuestLibrary
  @Environment(\.dynamicTypeSize) private var typeSize
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  var body: some View {
    ScrollViewReader { scroller in
      ScrollView {
        VStack(alignment: .leading, spacing: 24) {
          if let quest = store.currentQuest {
            QuestCard(quest: quest, saved: savedQuests.ids.contains(quest.id),
                      onSave: { savedQuests.toggle(quest.id) })
              .id("current-card-top")
            HStack {
              Button { store.skipCurrent() } label: {
                Label("不适合我", systemImage: "arrow.triangle.2.circlepath")
                  .padding(.horizontal, 8)
                  .frame(minHeight: 44)
              }
              .buttonStyle(.bordered)
              .buttonBorderShape(.capsule)
              .accessibilityHint("换一张探索卡")
              Spacer(minLength: 8)
              Menu {
                Button { store.recordTaste(more: true) } label: {
                  Label("这类不错", systemImage: store.currentTaste == true ? "checkmark" : "hand.thumbsup")
                }
                Button { store.recordTaste(more: false) } label: {
                  Label("这类不适合我", systemImage: store.currentTaste == false ? "checkmark" : "hand.thumbsdown")
                }
              } label: {
                Image(systemName: store.currentTaste.map { $0 ? "hand.thumbsup.fill" : "hand.thumbsdown.fill" } ?? "slider.horizontal.3")
                  .frame(width: 44, height: 44)
                  .background(Color(uiColor: .secondarySystemGroupedBackground), in: Circle())
              }
              .accessibilityLabel("调整这类探索的推荐")
              .accessibilityIdentifier("quest-taste")
            }
          } else if store.catalogError != nil {
            ContentUnavailableView("探索卡暂时未能载入", systemImage: "book.closed",
                                   description: Text("请重新打开应用。如果仍然无法载入，可以在首页的使用说明中查看诊断信息。"))
          } else {
            ContentUnavailableView("换个方向看看", systemImage: "paperplane",
                                   description: Text("试试下方的另一种状态，也可以打开探索目录自己挑选。"))
          }

          VStack(alignment: .leading, spacing: 8) {
            Text("此刻想做什么？")
              .font(.headline)
              .accessibilityAddTraits(.isHeader)
            ScrollView(.horizontal, showsIndicators: true) {
              HStack(spacing: 8) {
                stateChip("随便一个", state: nil)
                ForEach(ExplorerState.allCases) { state in stateChip(state.title, state: state) }
              }
              .padding(.vertical, 3)
            }
            if let profile = store.contextProfile {
              Button { store.selectContext(nil) } label: {
                Label("\(profile.title) · 清除情境", systemImage: "xmark.circle")
                  .font(.subheadline)
                  .frame(minHeight: 44)
              }
            }
          }
        }
        .frame(maxWidth: 560, alignment: .leading)
        .padding(.horizontal, 20)
        .padding(.top, 14)
        .padding(.bottom, 28)
        .frame(maxWidth: .infinity)
      }
      .onChange(of: store.currentQuest?.id) { _, newID in
        guard newID != nil else { return }
        withAnimation(reduceMotion ? nil : .easeOut(duration: 0.2)) {
          scroller.scrollTo("current-card-top", anchor: .top)
        }
      }
    }
    .background(Color(uiColor: .systemGroupedBackground))
    .navigationTitle("5分钟探索")
    .navigationBarTitleDisplayMode(.inline)
    .toolbar {
      ToolbarItem(placement: .topBarLeading) {
        Button { store.isLabPresented = true } label: {
          Image(systemName: "info.circle")
        }
        .accessibilityLabel("使用说明与数据")
        .accessibilityIdentifier("app-info")
      }
      ToolbarItem(placement: .topBarTrailing) {
        Button { store.isExplorePresented = true } label: {
          if typeSize.isAccessibilitySize {
            Image(systemName: "books.vertical")
          } else {
            HStack(spacing: 5) {
              Image(systemName: "books.vertical")
              Text("探索更多").fixedSize()
            }
          }
        }
        .accessibilityLabel("探索更多")
        .disabled(store.quests.isEmpty)
      }
    }
  }

  private func stateChip(_ title: String, state: ExplorerState?) -> some View {
    let selected = store.selectedState == state
    return Button { store.selectState(state) } label: {
      HStack(spacing: 5) {
        if selected { Image(systemName: "checkmark").font(.caption.bold()) }
        Text(title).font(.subheadline.weight(selected ? .semibold : .regular))
      }
      .fixedSize()
      .padding(.horizontal, 14)
      .frame(minHeight: 44)
      .background(selected ? FieldStyle.blue : Color(uiColor: .secondarySystemGroupedBackground), in: Capsule())
      .foregroundStyle(selected ? Color.white : Color.primary)
    }
    .buttonStyle(.plain)
    .accessibilityAddTraits(selected ? .isSelected : [])
  }
}

private struct QuestCard: View {
  @Environment(\.dynamicTypeSize) private var typeSize
  let quest: QuestDefinition
  let saved: Bool
  let onSave: () -> Void

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      VStack(alignment: .leading, spacing: 10) {
        if typeSize.isAccessibilitySize {
          Text(WorldPresentation.title(for: quest.world))
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(.white)
        } else {
          Text("随身探索卡   /   \(String(format: "%03d", quest.id))")
            .font(.caption.weight(.semibold).monospacedDigit())
            .foregroundStyle(.white.opacity(0.84))
          Label(WorldPresentation.title(for: quest.world), systemImage: FieldStyle.symbol(quest.world))
            .font(.headline)
            .foregroundStyle(.white)
        }
      }
      .frame(maxWidth: .infinity, alignment: .leading)
      .padding(20)
      .background(alignment: .trailing) {
        if !typeSize.isAccessibilitySize {
          GeometryReader { geo in
            FlightPathArt()
              .frame(width: geo.size.width * 0.39)
              .frame(maxWidth: .infinity, alignment: .trailing)
          }
        }
      }
      .clipped()
      .background(LinearGradient(colors: [FieldStyle.deepBlue, FieldStyle.blue], startPoint: .leading, endPoint: .trailing))
      VStack(alignment: .leading, spacing: 18) {
        Text(quest.title)
          .font(.title.bold())
          .fixedSize(horizontal: false, vertical: true)
          .accessibilityAddTraits(.isHeader)
          .accessibilityIdentifier("quest-title")
        Text(quest.text)
          .font(.title3)
          .lineSpacing(4)
          .fixedSize(horizontal: false, vertical: true)
        ViewThatFits(in: .horizontal) {
          HStack(spacing: 18) { metadata }.fixedSize()
          VStack(alignment: .leading, spacing: 7) { metadata }
        }
        .font(.subheadline)
        .foregroundStyle(.secondary)
        if !quest.requirementLabels.isEmpty {
          Text(quest.requirementLabels.joined(separator: " · "))
            .font(.footnote)
            .foregroundStyle(.secondary)
        }
        if quest.movement != "Stay Here" {
          Label("只在安全步行区域进行。请收起手机，不要为了探索过马路。", systemImage: "figure.walk")
            .font(.footnote)
            .foregroundStyle(.secondary)
        }
        Divider()
        HStack(alignment: .center, spacing: 10) {
          Text("读完就可以把手机收起来。")
            .font(.callout)
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, alignment: .leading)
          Button(action: onSave) {
            Image(systemName: saved ? "bookmark.fill" : "bookmark")
              .frame(width: 44, height: 44)
              .background(Color.accentColor.opacity(0.09), in: Circle())
          }
          .accessibilityIdentifier("quest-bookmark")
          .accessibilityLabel(saved ? "取消收藏" : "收藏这张探索卡")
          .accessibilityHint("可在探索目录中查看收藏")
          .sensoryFeedback(.selection, trigger: saved)
        }
      }
      .padding(20)
    }
    .background(Color(uiColor: .secondarySystemGroupedBackground))
    .clipShape(RoundedRectangle(cornerRadius: 22))
    .overlay { RoundedRectangle(cornerRadius: 22).strokeBorder(Color.primary.opacity(0.08), lineWidth: 1) }
  }

  @ViewBuilder private var metadata: some View {
    Label(quest.localizedTime, systemImage: "clock")
    Label(quest.localizedMovement, systemImage: "figure.stand")
  }
}
