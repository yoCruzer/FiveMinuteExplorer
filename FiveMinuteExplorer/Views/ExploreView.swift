import SwiftUI

struct ExploreView: View {
  @Environment(\.dismiss) private var dismiss
  @EnvironmentObject private var savedQuests: SavedQuestLibrary
  let quests: [QuestDefinition]
  let onSelect: (QuestDefinition, String, String) -> Void
  @State private var index: QuestLibraryIndex?
  @State private var query = ""

  var body: some View {
    NavigationStack {
      Group {
        if let index {
          if query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            List {
              Section {
                NavigationLink {
                  let saved = index.saved(savedQuests.ids)
                  if saved.isEmpty {
                    ContentUnavailableView("还没有收藏", systemImage: "bookmark",
                      description: Text("在探索卡片上轻点书签，就能在这里找回来。"))
                  } else {
                    questList(saved, title: "我的收藏", source: "explore_saved", detail: "saved")
                  }
                } label: {
                  shelfLabel("我的收藏", icon: "bookmark", count: index.saved(savedQuests.ids).count)
                }
                .accessibilityIdentifier("library-saved")
              }
              shelves("此刻想要什么？", index.states)
              shelves("换一种方式看世界", index.worlds)
              shelves("你现在在哪？", index.contexts)
            }
          } else {
            let matches = index.results(for: query)
            if matches.isEmpty {
              ContentUnavailableView {
                Label("没有找到相关探索", systemImage: "magnifyingglass")
              } description: {
                Text("试试“声音”“颜色”或“在家”。")
              } actions: {
                Button("清除搜索") { query = "" }
              }
            } else {
              List {
                Section("找到 \(matches.count) 条探索") {
                  rows(matches, source: "explore_search", detail: "search")
                }
              }
              .scrollDismissesKeyboard(.immediately)
            }
          }
        } else {
          ProgressView("正在打开目录")
        }
      }
      .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always),
                  prompt: "搜索主题、场景或关键词")
      .navigationTitle("探索更多")
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarItem(placement: .topBarTrailing) { Button("完成") { dismiss() } }
      }
      .task { if index == nil { index = QuestLibraryIndex(quests) } }
    }
  }

  @ViewBuilder private func rows(_ quests: [QuestDefinition], source: String, detail: String) -> some View {
    ForEach(quests) { quest in
      Button {
        onSelect(quest, source, detail)
        dismiss()
      } label: {
        VStack(alignment: .leading, spacing: 6) {
          Text(quest.title).font(.headline).foregroundStyle(.primary)
          Text(quest.text).font(.subheadline).foregroundStyle(.secondary)
          Text(([quest.localizedTime, quest.localizedMovement] + quest.requirementLabels).joined(separator: " · "))
            .font(.caption).foregroundStyle(.secondary)
        }
        .fixedSize(horizontal: false, vertical: true)
        .padding(.vertical, 7)
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
      }
      .buttonStyle(.plain)
      .accessibilityIdentifier("library-quest-\(quest.id)")
      .accessibilityHint("选择这条探索并返回主页")
    }
  }

  private func questList(_ quests: [QuestDefinition], title: String, source: String, detail: String) -> some View {
    List { rows(quests, source: source, detail: detail) }
      .navigationTitle(title)
      .navigationBarTitleDisplayMode(.inline)
  }

  private func shelves(_ title: String, _ shelves: [QuestLibraryIndex.Shelf]) -> some View {
    Section(title) {
      ForEach(shelves) { shelf in
        NavigationLink {
          questList(shelf.quests, title: shelf.title, source: shelf.source, detail: shelf.detail)
        } label: {
          shelfLabel(shelf.title, icon: shelf.symbol, count: shelf.quests.count)
        }
        .accessibilityIdentifier("shelf-" + shelf.id)
      }
    }
  }

  private func shelfLabel(_ title: String, icon: String, count: Int) -> some View {
    HStack {
      Label(title, systemImage: icon)
      Spacer()
      Text(count, format: .number).font(.footnote.monospacedDigit()).foregroundStyle(.secondary)
    }
    .frame(minHeight: 44)
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(title)
    .accessibilityValue("\(count) 条探索")
  }
}
