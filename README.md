# 5分钟探索 · Five-Minute Explorer

打开 App，读一张探索卡，再收起手机留意周围。可以按心情换一张、按主题或情境浏览，也可以用中文关键词搜索，把喜欢的卡片收藏到本机。

这是一个离线 iPhone 应用，支持 iOS 18.0 及以上版本和竖屏。目录内有 580 条经过整理的记录，其中 572 条可浏览，8 条实验内容不对用户展示。应用不要求账号或定位。推荐偏好、收藏、当前探索和使用记录均保存在设备上。

在 Xcode 中打开 `FiveMinuteExplorer.xcodeproj`，运行共享方案 `FiveMinuteExplorer`。自动化测试目标需要 iOS 26.5 或更新的模拟器。

```bash
python3 scripts/verify-static.py
python3 scripts/test-automation.py
scripts/ci-ios.sh
scripts/ci-ios.sh --full-qa
```

Full QA 额外覆盖搜索、收藏、退出后恢复、大字号和后台停留后返回的反馈流程。原始任务表与原型包保留作对照。签名与发布流程见 [Release SOP](docs/RELEASE_SOP.md)。
