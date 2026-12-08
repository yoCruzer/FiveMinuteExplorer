import SwiftUI

struct LabView: View {
  @Environment(\.dismiss) private var dismiss
  @EnvironmentObject private var savedQuests: SavedQuestLibrary
  @State private var confirmErase = false
  @State private var eraseError: String?
  @ObservedObject var store: ExplorerStore

  var body: some View {
    NavigationStack {
      Form {
        Section("怎样探索") {
          Label("在首页读一张卡，然后收起手机，抬头看看周围。", systemImage: "eye")
          Label("可以按心情换一张，也可以在目录里按主题或情境找。", systemImage: "books.vertical")
          Label("点卡片上的书签就能收藏，下次打开目录还可以找到它。", systemImage: "bookmark")
        }

        Section("这台设备上的数据") {
          Text("探索目录随应用提供，离线也能使用。收藏、推荐偏好和使用记录保存在设备上，无需登录。")
          NavigationLink {
            PrivacyDetailsView()
          } label: { Label("隐私政策", systemImage: "hand.raised") }
          .accessibilityIdentifier("app-privacy")
          Button {
            Task { await store.exportEvents() }
          } label: {
            if store.isExporting {
              HStack { ProgressView(); Text("正在生成文件…") }
            } else {
              Label("生成使用记录文件", systemImage: "doc.badge.gearshape")
            }
          }
          .disabled(store.isExporting)
          if let url = store.exportURL {
            ShareLink(item: url) { Label("分享 JSON 文件", systemImage: "square.and.arrow.up") }
          }
          if let error = store.exportError {
            Text(error).font(.footnote).foregroundStyle(.red)
          }
        }

        Section {
          Button("删除本机探索数据", systemImage: "trash", role: .destructive) {
            confirmErase = true
          }
          .disabled(store.isExporting)
          .accessibilityIdentifier("erase-local-data")
          if let eraseError {
            Text(eraseError).font(.footnote).foregroundStyle(.red)
          }
        }

        Section("技术支持") {
          if let help = URL(string: "https://github.com/yoCruzer/FiveMinuteExplorer/issues") {
            Link(destination: help) { Label("问题反馈（GitHub）", systemImage: "arrow.up.right.square") }
          }
          Text("反馈会公开显示。请勿附上私人信息或完整使用记录。")
            .font(.footnote)
            .foregroundStyle(.secondary)
        }

        Section {
          DisclosureGroup("诊断信息") {
            LabeledContent("目录版本", value: store.catalogVersion)
            LabeledContent("目录卡片数", value: "\(store.quests.count)")
            if let quest = store.currentQuest {
              LabeledContent("当前卡片", value: "#\(quest.id)  \(quest.title)")
            }
            LabeledContent("推荐来源", value: store.lastRecommendationSource)
            LabeledContent("当前状态", value: store.selectedState?.title ?? "随便一个")
            LabeledContent("情境", value: store.activeContexts.joined(separator: ", "))
            Text(store.lastRecommendationScore)
              .font(.footnote.monospaced())
              .textSelection(.enabled)
            if !recentExplorations.isEmpty {
              DisclosureGroup("最近展示和跳过的卡片") {
                ForEach(recentExplorations, id: \.id) { event in
                  let skipped = event.type == QuestEventType.questSkipped.rawValue
                  let number = event.seedID.map { "#\($0)" } ?? "—"
                  LabeledContent("\(skipped ? "跳过" : "展示") \(number)") {
                    Text(event.timestamp, format: .dateTime.hour().minute().second())
                  }
                }
              }
            }
            ForEach(Array(store.diagnostics.enumerated()), id: \.offset) { _, item in
              Text(item).font(.footnote.monospaced()).textSelection(.enabled)
            }
          }
        }
      }
      .alert("删除本机探索数据？", isPresented: $confirmErase) {
        Button("取消", role: .cancel) {}
        Button("删除所有记录", role: .destructive) {
          do {
            try store.eraseLocalHistory()
            savedQuests.removeAll()
          } catch {
            eraseError = "删除未完成。请稍后再试。\n\(error.localizedDescription)"
          }
        }
      } message: {
        Text("将删除本应用中的使用记录、收藏、推荐偏好和探索进度，并返回首次使用说明。此操作无法撤销。已分享或另存的文件不受影响。")
      }
      .navigationTitle("使用说明与数据")
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarItem(placement: .topBarTrailing) { Button("完成") { dismiss() } }
      }
    }
  }

  private var recentExplorations: [QuestEventRecord] {
    Array(store.recentEvents.lazy.filter {
      $0.type == QuestEventType.questServed.rawValue || $0.type == QuestEventType.questSkipped.rawValue
    }.prefix(10))
  }
}
