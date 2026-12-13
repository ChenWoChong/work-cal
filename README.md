# WorkCal

适用于 macOS 14 及以上的原生菜单栏日历。安装 Apple Command Line Tools 后，在项目目录执行 `make run`。生成的 `build/WorkCal.app` 使用本机架构和临时签名。重新编译前先退出正在运行的旧版本。

- 左键展开月历，点击日期查看农历、星期和调休状态。图钉让面板保持打开。
- 点击顶部倒计时或「近期假期」展开独立侧窗，展示后续最多六个假期，不重复顶部已显示的假期。点击一项跳到放假首日，再次点击倒计时可收起侧窗。
- 右键菜单栏图标可以选择显示内容、切换登录时启动或退出。需要登录启动时，建议先将应用复制到「应用程序」目录，从那里启动后再开启。

- 点左下角齿轮或在日历中按 `⌘,` 打开设置。左右方向键翻月，`T` 回到今天。全局快捷键默认关闭，可在「通用」中分别录制日历和设置快捷键。录制时按删除键清除，按 Esc 取消。
- 在「外观 → 菜单栏图标 → 自定义」点选日期字段、图标、间隔或自定义文字，最多 20 项。单击底部已选项可移除，点「应用」保存。右键选择预设会重置组合并关闭智能切换。智能切换优先展示补班和假期状态。
- 「外观」支持两种休班标签、三档尺寸、字号、强调色、农历开关和 JSON 外观文件导入导出。「模块」里可拖动左侧手柄到目标行或用上下箭头排序。两页均使用今天的数据预览。
- 「提醒」默认关闭，开启后申请系统通知权限。可选择放假前、假期最后一天和补班前的提醒及发送时间。合并同日通知，可用测试按钮检查系统通知是否可见。

日期和通知按北京时间计算，每周默认从周一开始，可选任意一天。倒计时以假期首日为准。剩余工作日从明天数到放假前一天，排除周末与假期，计入补班。假期剩余天数包含今天。

## 桌面与通知中心小组件

运行一次应用后，右键桌面选择「编辑小组件」，或在通知中心底部点击「编辑小组件」，搜索 WorkCal。小号显示今日和假期，中号显示本周，大号显示整月。点击组件打开菜单栏日历。

组件按北京时间预排今天和随后七天的内容。实际刷新时机由 WidgetKit 调度。组件固定周一开头，使用随应用打包的 2026、2027 年安排，暂不读取主应用的个人偏好和联网缓存。

`make` 会构建并嵌入 WidgetKit 扩展，先签名扩展，再签名主应用。默认使用本地临时签名。如需指定证书，可运行 `make -B SIGN_IDENTITY="证书名称"`。更新已安装版本时，退出旧应用，将整个 `build/WorkCal.app` 替换到原安装位置并重新打开。

构建时若能找到 Xcode 的 `actool`，会从同一张祥云原图生成 `AppIcon.icns` 和 `Assets.car`，供系统按文件和资源名读取图标。仅安装命令行工具时生成独立的 `AppIcon.icns`。切换工具链后使用 `make -B` 重新构建。

### 验证小组件

1. 用 `pluginkit -m -vv -i com.wochong.WorkCal.Widget` 确认系统选中的是刚更新的安装路径。这个命令只验证注册信息。
2. 重新打开「编辑小组件」，搜索 WorkCal。单独检查左栏应用名称旁是否为红色祥云日历，再检查右侧「WorkCal 日历」的小、中、大三个预览是否均有内容。无需添加到桌面。
3. 若已注册却搜不到，检查 `~/Library/Logs/DiagnosticReports/WorkCalWidget*.ips` 和下面的系统日志。若在 `_EXRunningExtension._shared` 崩溃，检查 Makefile 是否仍通过 `-Xlinker -e -Xlinker _NSExtensionMain` 指定扩展入口，改动后用 `make -B` 重新构建并更新安装。

```sh
/usr/bin/log show --last 5m --style compact --info --predicate 'process == "WorkCalWidget" OR ((process == "chronod" OR process == "NotificationCenter") AND eventMessage CONTAINS[c] "WorkCal")'
```

## 数据

「假期数据」可手动检查下一个未收录的年份，或开启每周检查。通过 [holiday-cn](https://github.com/NateScarlet/holiday-cn) 获取社区整理的 JSON。检查年份、政府网站链接、基本节日覆盖、重复日期和连续区间后缓存到本机，保留内置年份。自动检查默认关闭。来源链接校验不能替代对官方通知正文的核对。

离线内置国务院办公厅的 [2026 年安排](https://www.beijing.gov.cn/cs/gncs/zcwj/202603/t20260327_4568275.html) 和 [2027 年安排](https://chinajob.mohrss.gov.cn/h5/c/2026-11-09/635850.shtml)。新增年份时，在 Holidays.swift 中添加通知链接、假期起止日期及补班日期，按时间排序，日期数字采用月乘以 100 加日的格式。

农历由 Foundation 转换。节气参考香港天文台的 [2026 年对照表](https://www.hko.gov.hk/tc/gts/time/calendar/text/files/T2026c.txt) 和 [2027 年对照表](https://www.hko.gov.hk/tc/gts/time/calendar/text/files/T2027c.txt)。在 Calendar.swift 中按小寒至冬至顺序填写 24 个节气的日号。联网更新仅补充假期和调休，不更新节气。
