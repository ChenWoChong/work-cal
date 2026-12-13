# WorkCal 架构与数据契约

保护 [功能基线](FEATURES.md)。只改样式时遵守 [设计契约](DESIGN.md)，不得顺带修改下列接口、格式或默认行为。

## 依赖方向

- `WorkCal.swift` 是主应用入口和装配点。主线程协调菜单栏、窗口、偏好变更、系统事件和服务回调。`MenuPanel.swift` 管理浮窗几何及材质，`Panel.swift` 管理选日和月视图。面板关闭统一走 `dismiss()`，释放事件监听、关闭侧窗并清除高亮。
- 视图 → `Preferences` / 服务接口 → 系统能力。`Settings.swift`、`Appearance.swift`、`MenuEditor.swift` 通过绑定或方法修改状态。`Preferences.changed` 驱动重排通知、检查更新与刷新。禁止在视图新增直接读写偏好、网络、文件或通知调度逻辑。现有 `AppearanceView.transfer` 负责文件选择、读取及原子导出，编解码及校验由 `Options` 负责。
- 主应用、WidgetKit 扩展 → `Calendar.swift` + `Holidays.swift` → Foundation。共享层不依赖 AppKit、SwiftUI、网络或主应用状态。`Widget/` 单独编译，沙盒内只读随包数据，不访问主应用偏好。两端共用日期规则，不复制算法。

## 数据模型与存储

| 实体或键 | 不可静默更改的契约 |
| --- | --- |
| `Date` / `Lunar` | 北京零点代表自然日。`Date.day(year, MMDD)` 用月 × 100 + 日。`Lunar` 派生 `year, month, day` 字符串及可空 `festival`，不落盘。 |
| `Holiday` | `name: String`、`start, end: Date`、`shifts: [Date]`。`id = start`，两端均含，补班可在假期外。`all` 按首日升序，`sources` 映射年份到通知链接。 |
| `options.v1` | 主应用 UserDefaults 的 JSON Data，结构为 `Options: Codable`。读取失败现回退旧 `style` 或默认预设，见 P01。登录项以 `SMAppService.mainApp.status` 为准。 |
| `holidays.<年份>` / `lastHolidayCheck` | 前者为通过校验的原始 JSON Data，启动从 2028 逐年读，缺失或损坏即停止。后者为 Date，成功添加或收到 404 后更新。 |
| `HolidayFeed` | `year: Int`、`papers: [String]`、`days: [Entry]`。每项 `name, date: String` 和 `isOffDay: Bool`，日期约定 YYYY-MM-DD，真为放假，假为补班。 |
| `WidgetDay` | `date, lunar, holiday?, summary, detail` 为一次时间线快照。连续 8 个北京自然日，刷新策略 `.after(start.adding(7))`。 |

### Options 兼容清单

| 分组 | 字段和默认值 |
| --- | --- |
| 菜单 | `fields: [MenuField]` 默认农历及假期倒计时，`icon = true`，`separator = " · "`，`smart = false`。`tokens: [MenuToken]?` 有值时优先于 fields。 |
| 通用 | `adjacent = true`。`firstDay: Int?` 取 0 周一至 6 周日，缺失时按旧 `sunday` 布尔值回退，默认 false。 |
| 外观 | `lunar, terms, festivals, badges, week` 均为 true。`density = .standard`，`fontOffset = 0`，`tint = .blue`。 |
| 模块 | `blocks: [Block]` 默认按假期、月历、详情、本周调休排列，各出现一次。`hidden: Set<Block>` 默认仅本周调休，禁止隐藏月历。 |
| 服务 | `automatic = false`。`alerts: AlertOptions` 默认 `enabled = false`，`start, end, shift` 均为 true，`hour = 20, minute = 0`。 |

- **迁移**。键名、属性、枚举中文原始值、`MenuToken` 关联值编码及图标索引均属于存储格式。变更须显式兼容旧数据，提供旧样本、迁移与回读验证。先完整解码校验，再写新值。失败保留原数据，不把默认值当迁移结果覆盖。禁止借改文案修改持久化值。
- **旧快捷键兼容**。读取旧 `options.v1` 和外观 JSON 时，Codable 忽略已移除的 `shortcut`、`settingsKey`，保留其他字段。下次保存或导出自然省略这两个键，启动时无需改写用户数据。
- **外观文件**。导出在全新 `Options` 上应用白名单，导入只拷贝菜单和外观两行所列字段。禁止覆盖周首日、相邻月、模块、提醒或自动检查。字号偏移 −2…2，fields ≤ 4，分隔符 ≤ 8 字符，组合 ≤ 20 项。图标只可在首位且索引 0…5，与 icon 一致。无图标时内容不能全空白，单段文字 ≤ 16 字符且不换行。导出原子写，导入失败不改变当前值。

## 业务不变量

1. 使用 `Asia/Shanghai` 下的公历、农历和 ISO 周历。自然日运算走 `Calendar.china`，不能用系统本地时区或固定秒数跨天。周首日只改变布局。节日、节气不决定是否放假。
2. 补班优先，其余工作日为周一至周五且不在放假区间。剩余工作日只算明天至放假前一天。倒计时到放假首日，假中剩余含今天。当前年份无来源时 `upcoming` 返回 nil。
3. `HolidayUpdates` 只补已收录年份之后的下一年，目标为 `max(2028, 已知最大年份 + 1)`。社区源 holiday-cn 超时 15 秒，响应 ≤ 128000 字节。校验目标年份、HTTPS 政府域名 gov.cn 或其子域、20…60 条、有效且唯一的年内日期、名称 1…12 字符、七类节日覆盖、同名放假连续、补班有对应假期。验证后才安装、排序、缓存、刷新和重排提醒。链接校验不证明内容正确，内置更新需核对 [通知原文与节气表](README.md#数据)。
4. `AlertOptions.schedule` 按北京日期合并同日消息，过滤已过时间，`Reminders` 仅安排最近 60 条，重排只清理 `workcal.` 前缀请求。权限拒绝不能伪报已安排。
5. 保持 `com.wochong.WorkCal`、`com.wochong.WorkCal.Widget`、`WorkCalCalendar` 和 `workcal://calendar` 稳定。冷启动等状态栏锚点就绪再展开。保留 Makefile 的扩展入口 `_NSExtensionMain`、沙盒权限、先签扩展再签主包及图标资源生成流程。有 actool 时生成 AppIcon.icns 和 Assets.car，并在打包时写入 CFBundleIconName。仅有命令行工具时保留 AppIcon.icns 回退路径。
