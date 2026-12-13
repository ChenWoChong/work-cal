# WorkCal 仓库级 AI 指令

**严禁破坏 `FEATURES.md` 中已打勾的功能。** 本文件适用于整个仓库。

## 三条铁律

1. **先读后写**。每次修改代码前完整读取 [FEATURES.md](FEATURES.md)、[ARCHITECTURE.md](ARCHITECTURE.md)、[DESIGN.md](DESIGN.md)，再检查相关实现、`git status --short --branch`、`git diff` 和 `git diff --cached`。列出受影响的功能编号、预期行为、验证方式。不得通过删勾、降级验收标准或修改测试预期来掩盖回退。
2. **改动隔离**。一次只解决一个明确问题。样式改动禁止修改数据接口、存储格式和日期规则。底层重构保持对外签名、行为及存量数据兼容。用户明确要求变更契约时同步更新相关文档和回归检查，数据变更必须有迁移路径。待优化与远期候选不构成开发授权。
3. **逐项自检**。完成后对照全部已勾选项，逐条判断直接影响和间接影响。先跑核心检查和构建，再实测受影响的入口。回复说明涉及的功能编号、实际执行的命令与结果、未验证项和风险。最后一行列出**涉及模块**。构建通过、进程在运行或扩展已注册都不能证明界面正常。

## 一次改动的工作流

- 开始前用 `git rev-parse --short HEAD` 记录还原点，保留用户未提交的改动。修复缺陷先复现，再做最小修改。新增或变更行为时补对应检查。新功能验收后在 FEATURES.md 追加稳定编号、触发入口和预期行为，既有编号不重排。
- 在 macOS 14+ 仓库根目录执行 `sed -n '/^set -eu$/,/^git diff --check$/p' AGENTS.md | /bin/sh -e` 运行下方脚本。它使用临时目录和独立偏好域，离线检查五条链路，不申请权限、不触发真实通知。根目录 `*.swift` 都会编进主程序，禁止把临时测试入口放在那里。
- 本机验收前确认测试的是本轮构建。退出旧实例后用 `make run`。切换工具链或签名时用 `make -B`。仅文档变更检查链接、命令和差异，无需启动应用。
- 验证通过后立即将本任务作为单独提交，遵守用户指定的交付范围。只暂存相关文件或改动块，先审阅 `git diff --cached` 和 `git diff --cached --check`。推送须有明确指示。出现回退先停下，隔离并撤销本次错误改动，已共享提交优先用 `git revert`。未经明确授权禁止 `git reset --hard`、强推或清空用户工作区。

## 按影响范围手测

| 涉及范围 | 最少验证 |
| --- | --- |
| 菜单栏与浮窗 | 实际点击并松开，确认高亮持续且无弹跳。底栏仅保留设置、固定和退出。点击假期倒计时开合侧窗，固定、点外部、再点图标，检查两窗和高亮同步收起。右键菜单不显示快捷键。浅深背景检查贴边与四角。 |
| 日期与月历 | 点击箭头连续双向翻月再点「今天」，确认方向键、T、Esc、⌘, 和 ⌘Q 不触发面板操作，检查四到六行月份高度、跨年、相邻月、连续假期色带与补班分隔。核对三档尺寸、浅深模式和减少动态效果。 |
| 设置与服务 | 修改相关选项后重启核对，恢复测试前状态。确认通用页没有快捷键录制入口。按改动覆盖无效导入、拒绝授权或更新失败。不得覆盖用户真实配置来模拟失败。 |
| 小组件与打包 | 按 [README](README.md#验证小组件) 核对安装路径、图库左侧祥云图标、三种预览及点击回到今天。冷启动和已运行都要测，记录系统未能验证的部分。 |

## 最小回归检查

```sh
set -eu
tmp=$(mktemp -d)
trap 'rm -f "$tmp/main.swift" "$tmp/check"; rmdir "$tmp"' EXIT
cat > "$tmp/main.swift" <<'SWIFT'
import Foundation

// 1. 北京日期、跨年倒计时、农历和小组件时间线
let day = Date.day(2026, 1213)
let next = day.upcoming!
precondition(Lunar(day).month + Lunar(day).day == "冬月初五")
precondition(next.name == "元旦" && day.days(to: next.start) == 19)
precondition(next.workdays(after: day) == 14 && next.length == 3)
MainActor.assumeIsolated {
    let entries = FutureHolidays(today: day) { _ in }.holidays
    precondition(entries.count == 6 && entries.first?.name == "春节" && !entries.contains { $0.id == next.id })
}
precondition(Lunar(.day(2027, 206)).festival == "春节" && Date.day(2027, 214).isWorkday)
let timeline = WidgetDay.timeline(from: day)
precondition(timeline.entries.map { $0.date } == (0..<8).map { day.adding($0) })

// 2. 旧偏好回退和保存后重读
try MainActor.assumeIsolated {
    let suite = "WorkCal.test." + UUID().uuidString
    let store = UserDefaults(suiteName: suite)!
    defer { store.removePersistentDomain(forName: suite) }
    store.set("仅日期", forKey: "style")
    let prefs = Preferences(defaults: store)
    precondition(prefs.options.fields.isEmpty && prefs.options.icon)
    var legacy = try JSONSerialization.jsonObject(with: JSONEncoder().encode(prefs.options)) as! [String: Any]
    legacy["shortcut"] = "⌘K"
    legacy["settingsKey"] = "⌥S"
    legacy["firstDay"] = 5
    store.set(try JSONSerialization.data(withJSONObject: legacy), forKey: "options.v1")
    let upgraded = Preferences(defaults: store)
    precondition(upgraded.options.startDay == 5 && upgraded.options.fields.isEmpty)
    upgraded.options.fontOffset = 1
    let saved = try JSONSerialization.jsonObject(with: store.data(forKey: "options.v1")!) as! [String: Any]
    precondition(saved["shortcut"] == nil && saved["settingsKey"] == nil)
    precondition(Preferences(defaults: store).options == upgraded.options)
}

// 3. 外观往返、非外观隔离及非法输入回滚
var source = Options()
source.tint = .purple
let data = try source.exportedAppearance()
var target = Options()
target.automatic = true
target.alerts.enabled = true
target.firstDay = 6
target.adjacent = false
try target.importAppearance(data)
precondition(target.tint == .purple && target.automatic && target.alerts.enabled && target.startDay == 6 && !target.adjacent)
var oldFile = try JSONSerialization.jsonObject(with: data) as! [String: Any]
precondition(oldFile["shortcut"] == nil && oldFile["settingsKey"] == nil)
oldFile["shortcut"] = "⌘K"
oldFile["settingsKey"] = "⌥S"
let expected = target
target.tint = .blue
try target.importAppearance(JSONSerialization.data(withJSONObject: oldFile))
precondition(target == expected)
let saved = target
source.fontOffset = 3
let invalid = try source.exportedAppearance()
do { try target.importAppearance(invalid); fatalError("越界字号未被拒绝") }
catch { precondition(target == saved) }

// 4. 用随包假期生成离线样本，验证有效数据和重复日期拒绝
let days = Holiday.all.filter { $0.start.year == 2027 }.flatMap { h in
    (0..<h.length).map { i in
        let d = h.start.adding(i)
        return HolidayFeed.Entry(name: h.name, date: String(format: "2027-%02d-%02d", d.month, d.number), isOffDay: true)
    }
}
let papers = [Holiday.sources[2027]!]
let valid = try HolidayFeed(year: 2027, papers: papers, days: days).validated(for: 2027)
precondition(valid.1.count == 7)
let duplicate = HolidayFeed(year: 2027, papers: papers, days: days + [days[0]])
precondition((try? duplicate.validated(for: 2027)) == nil)

// 5. 假期结束和次日补班提醒合并
var alerts = AlertOptions()
alerts.enabled = true
let messages = alerts.schedule(Holiday.all, after: .day(2027, 212)).filter {
    Calendar.china.isDate($0.date, inSameDayAs: .day(2027, 213))
}
precondition(messages.count == 1 && messages[0].body.contains("最后一天") && messages[0].body.contains("补班"))
print("WorkCal 5/5 通过")
SWIFT
set -- "$tmp/main.swift" Widget/CalendarWidgetView.swift
for file in *.swift; do
    if [ "$file" != WorkCal.swift ]; then set -- "$@" "$file"; fi
done
swiftc -target "$(uname -m)-apple-macosx14.0" "$@" -o "$tmp/check"
"$tmp/check"
make
codesign --verify --deep --strict build/WorkCal.app
git diff --check
```
