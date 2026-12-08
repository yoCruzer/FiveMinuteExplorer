# 5分钟探索 1.0 (2) 验收记录

产品源码对应本地提交 `5aace53`。使用 Apple Silicon、macOS 27.0.1 (26A434)、Xcode 27.2 (27B52)，测试数据与用户记录隔离。此记录不代表 Apple 已接收构建或启动审核。

| 本机验证 | 结果 |
| --- | --- |
| iPhone 17 Pro Max，iOS 27.0，单元及主流程 | 59 通过，0 失败，0 跳过，0 运行时警告 |
| iPhone SE 三代，iOS 27.0，搜索收藏与最大辅助字号返回流程 | 2 通过，0 失败，0 跳过，0 运行时警告 |
| 6,020 条历史记录，同机配对回放 | 推荐切换的上中位数由 91.16 ms 降至 3.95 ms，详见[数据记录](../DATA_QA_2026-12-08.md) |
| 商店截图 | 3 张真实运行截图，1320 × 2868、无透明通道 JPEG，已目检 |
| 真机 Release 构建 | 1.0 (2)，arm64，iPhone，最低 iOS 18.0，zh-Hans；真实开发签名校验通过，已导出设备 IPA |

主要用例包括第一次打开展示探索卡，中文搜索命中与无结果恢复，选择卡片后收藏，终止再开后恢复并从收藏选回，查看离线隐私政策，导出，取消删除，确认删除并检查收藏已清空，以及离开 65 秒返回后回答反馈。定向测试还包括 SwiftData 打开失败重试、隔离存储、导出取消、喜好影响推荐与旧数据迁移。没有将不同设备重复测试的项目相加作为独立用例数。

实际命令的核心参数如下。使用 `-parallel-testing-enabled NO`，未向测试宿主注入用户数据。

```sh
xcodebuild test -project FiveMinuteExplorer.xcodeproj -scheme FiveMinuteExplorer \
  -destination 'platform=iOS Simulator,id=9FCBBC5C-8385-4864-8C59-90502DF33CF5' \
  -parallel-testing-enabled NO -derivedDataPath /tmp/FME-Dec08-qa \
  -resultBundlePath /tmp/FME-Dec08-final.xcresult -only-testing:FiveMinuteExplorerTests \
  -only-testing:FiveMinuteExplorerUITests/FiveMinuteExplorerUITests/testPrivacyExportAndEraseConfirmation \
  -only-testing:FiveMinuteExplorerUITests/FiveMinuteExplorerUITests/testBrowseSaveRestoreAndSearch
xcodebuild test -project FiveMinuteExplorer.xcodeproj -scheme FiveMinuteExplorer \
  -destination 'platform=iOS Simulator,id=6892BD3C-AE78-4014-ACF0-7947F719697A' \
  -parallel-testing-enabled NO -derivedDataPath /tmp/FME-Dec08-se \
  -resultBundlePath /tmp/FME-Dec08-final-se.xcresult \
  -only-testing:FiveMinuteExplorerUITests/FiveMinuteExplorerUITests/testBrowseSaveRestoreAndSearch \
  -only-testing:FiveMinuteExplorerUITests/FiveMinuteExplorerUITests/testStabilizationLargeTextFlow
xcodebuild archive -project FiveMinuteExplorer.xcodeproj -scheme FiveMinuteExplorer \
  -configuration Release -destination 'generic/platform=iOS' -allowProvisioningUpdates \
  -derivedDataPath /tmp/FME-Dec08-release -archivePath .ci-artifacts/app-store/Release-1.0-2.xcarchive
```

本机真机安装包位于 `.ci-artifacts/app-store/Device-1.0-2/FiveMinuteExplorer.ipa`，SHA-256 为 `ca7c21f2592c4397a11a428937161bde787a8c6e725860b60681c4f23778493e`。这是开发签名，适用于描述文件支持的注册设备。尚未在个人 iPhone 或 iOS 18 运行时进行实测。真机优先体验无网络首次使用、口袋里停留几分钟后的返回、常用字号的可读性和真实场景下卡片是否易于行动。

在同一台 Pro Max 模拟器上单独运行 `testLaunchPerformance`，用 XCTApplicationLaunchMetric 测得 5 次启动 2.75、3.76、2.54、2.18、1.94 秒，中位数 2.54 秒（Debug，结果包 `/tmp/FME-Dec08-launch.xcresult`）。模拟器指标无法代表用户设备的冷启动体验。首次并行测试有明显系统负载干扰，包含 9.27 秒样本，未将它用作与旧版配对的性能对照。

签名归档通过 `codesign --verify --deep --strict`，开发设备 IPA 导出通过。本机运行 `xcodebuild -exportArchive` 并选择 `app-store-connect` 导出时返回 `No Accounts` 与找不到相应的 App Store provisioning profile。本机可用签名身份计数为开发 1、分发 0。商店版本对应 Apple ID 6809268897。上述设备 IPA 不能上传到商店替代分发包。旧版 Cloud 成功记录不能计为 1.0 (2) 通过。
