# 1.0 首发后台核对

北京时间 2026 年 12 月 8 日。目标为 [5分钟探索的 App Store Connect 分发页](https://appstoreconnect.apple.com/apps/6809268897/distribution)，Apple ID 为 `6809268897`，Bundle ID 为 `com.yocruzer.FiveMinuteExplorer`。核对时 iOS 1.0 状态为「准备提交」，尚未提交审核。

| 项目 | 后台回读结果 |
| --- | --- |
| App 信息 | 「已保存」。简体中文名为「5分钟探索」，副标题为「从眼前的一件小事开始」，主要类别为「生活」。 |
| 版本资料 | 在第二个标签页从 App 信息重新进入 iOS 1.0，核对推广文案、572 条探索的介绍、关键词、技术支持网址、版权、英文审核备注均已保存。无需登录，审核通过后手动发布。版本资料与 [zh-Hans.json](zh-Hans.json) 对应。 |
| 截屏 | 媒体管理的大显示屏组显示 3/10，顺序为首页、目录、聆听卡片。文件名依次为 01-focus.jpg、02-library.jpg、03-listening.jpg。中等显示屏组通过「使用现有素材」显示相同三张图片。 |
| 隐私 | 已发布。后台显示发布时间并回读「未收集数据」及隐私政策 URL。公开的[隐私政策](https://github.com/yoCruzer/FiveMinuteExplorer/blob/store-support/docs/app-store/PRIVACY.md)和[技术支持](https://github.com/yoCruzer/FiveMinuteExplorer/blob/store-support/docs/app-store/SUPPORT.md)均经匿名 HTTP GET 验证为 200。 |
| 年龄分级 | 已填问卷。后台 App 信息页显示 9+。探索提示含日常生活方式建议，应用不提供医疗或治疗信息。各地区以 Apple 显示的分级为准。 |
| 定价 | 首次设置基准美国价格 $0.00。确认页包含 175 个地区的对应价格点，保存后回到「当前定价」时间表。 |
| 构建 | 尚未将本次 1.0 构建选入版本。先前 [Xcode Cloud 归档成功记录](https://appstoreconnect.apple.com/teams/e47fce78-79c8-4993-88a4-32f833bc1936/apps/6809268897/ci/builds/057a1643-7f7a-4efb-a6c8-53ec94857b01/action/684bc85d-5540-4060-af9c-55169e3d9e81)属于旧版。见[本次候选验证](VALIDATION.md)。 |

提交仍需处理以下事项。

1. 完成新构建的分发签名和上传，等待 Apple 处理，选择正确构建。开发签名的真机测试 IPA 不能用于这一步。
2. 填写审核联系人的姓名、电话和邮箱。该版本的联系字段为空。自动审批拒绝将同团队已发布 App 的既有审核联系人传入本 App 的 Apple 审核联系页，原因是缺少用户对具体个人资料和目的地的明确授权。没有传输或在工程中记录联系方式。
3. 选择首批供应国家或地区。该 App 没有既有供应范围，界面默认建议全部 175 个地区，尚未确认。苹果[明确要求在提审前设置供应范围](https://developer.apple.com/help/app-store-connect/manage-your-apps-availability/manage-availability-for-your-app-on-the-app-store/)。设置免费价格不会自动启用任何地区。
4. 完成「内容版权」声明。目录来自随项目提供的原型和审计工作簿。当前资料不能独立证明其全部原创或全部第三方授权，需权利人按真实情况确认。
5. 如发行地区包括中国大陆，App 合规表中「安全评估」和「人工智能生成或合成内容」两项目前显示缺少信息，ICP 栏未设置。按实际功能回答，适用时再提供相应的备案或文件。本应用不提供生成式 AI 或聊天服务。苹果的[合规信息说明](https://developer.apple.com/help/app-store-connect/reference/app-information/app-and-compliance-information)列明各要求的适用范围。

本次没有签署新的账户协议，也没有更改已有账户级别的设置。未记录用户的真机体验，未把保存资料或发布隐私说明计为提交审核。
