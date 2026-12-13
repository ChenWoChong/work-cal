import SwiftUI
import ServiceManagement

private enum Page: String, CaseIterable {
    case general = "通用", appearance = "外观", layout = "模块", reminders = "提醒", data = "假期数据"
    var icon: String {
        switch self {
        case .general: "gearshape"
        case .appearance: "paintbrush.fill"
        case .layout: "square.grid.2x2.fill"
        case .reminders: "bell.fill"
        case .data: "arrow.triangle.2.circlepath"
        }
    }
    var color: Color {
        switch self {
        case .general: .blue
        case .appearance: .purple
        case .layout: .orange
        case .reminders: .yellow
        case .data: .green
        }
    }
}

enum Detail: String {
    case menu = "菜单栏图标", size = "日历尺寸", color = "字体与颜色"
}

struct SettingsView: View {
    @ObservedObject var prefs: Preferences
    @ObservedObject var reminders: Reminders
    @ObservedObject var updates: HolidayUpdates
    @LocalState private var page: Page = .general
    @LocalState private var detail: Detail?
    @LocalState private var sidebar = true
    @LocalState private var resetting = false

    var body: some View {
        HStack(spacing: 0) {
            if sidebar {
                VStack(alignment: .leading, spacing: 2) {
                    HStack { Spacer(); sidebarButton }.frame(height: 50)
                    ForEach(Page.allCases, id: \.self) { item in
                        Button {
                            page = item
                            detail = nil
                        } label: {
                            HStack(spacing: 12) {
                                Image(systemName: item.icon).font(.system(size: 15, weight: .medium))
                                    .frame(width: 28, height: 28).foregroundStyle(.white)
                                    .background(item.color, in: RoundedRectangle(cornerRadius: 7))
                                Text(item.rawValue).font(.system(size: 14, weight: item == page ? .bold : .medium))
                                Spacer()
                            }
                            .padding(.horizontal, 14).frame(height: 48).contentShape(Rectangle())
                            .foregroundColor(item == page ? .white : .primary)
                            .background(item == page ? Color.blue : .clear, in: RoundedRectangle(cornerRadius: 10))
                        }.buttonStyle(.plain)
                    }
                    Spacer()
                    Label("WorkCal  1.2", systemImage: "calendar").font(.headline).foregroundStyle(.secondary).padding(14)
                }.padding(.horizontal, 10).padding(.bottom, 14).frame(width: 244).background(.ultraThinMaterial)
                Divider()
            }
            VStack(spacing: 0) {
                HStack {
                    if !sidebar { sidebarButton.padding(.leading, 52) }
                    if let detail {
                        Button { self.detail = nil } label: { Image(systemName: "chevron.left").frame(width: 34, height: 34) }
                            .buttonStyle(.plain).background(.primary.opacity(0.1), in: Circle()).help("返回外观")
                        Text(detail.rawValue).font(.headline)
                    }
                    Spacer()
                    if page != .data && detail == nil {
                        Button { resetting = true } label: { Image(systemName: "arrow.counterclockwise") }
                            .buttonStyle(.plain).foregroundStyle(.secondary).help("恢复本页默认")
                    }
                }.padding(.horizontal, 12).frame(height: 52)
                if let detail {
                    if detail == .menu {
                        MenuEditor(options: $prefs.options) { self.detail = nil }
                    } else {
                        appearanceDetail(detail)
                    }
                } else {
                    switch page {
                    case .general: general
                    case .appearance: AppearanceView(prefs: prefs, detail: $detail)
                    case .layout:
                        ScrollView {
                            VStack {
                                Form { layout }.formStyle(.grouped).frame(height: 276)
                                preview
                            }
                        }
                    case .reminders: Form { reminders.form($prefs.options.alerts) }.formStyle(.grouped)
                    case .data: Form { updates.form($prefs.options.automatic) }.formStyle(.grouped)
                    }
                }
            }.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        }
        .frame(width: 800, height: 652)
        .ignoresSafeArea()
        .background(Color(nsColor: .windowBackgroundColor))
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            prefs.login = SMAppService.mainApp.status == .enabled
            reminders.refreshPermission()
        }
        .alert("恢复「\(page.rawValue)」默认设置？", isPresented: $resetting) {
            Button("取消", role: .cancel) {}
            Button("恢复默认", role: .destructive) { reset() }
        }
    }

    private var sidebarButton: some View {
        Button { sidebar.toggle() } label: {
            Image(systemName: "sidebar.left").font(.title3).frame(width: 36, height: 36)
                .background(.primary.opacity(0.12), in: Circle())
        }.buttonStyle(.plain).help("切换侧栏")
    }

    private var preview: some View {
        CalendarPanel(today: .today, options: prefs.options)
            .background(PanelBackground())
            .background(.regularMaterial)
            .clipShape(RoundedRectangle(cornerRadius: 14))
            .allowsHitTesting(false).padding(.bottom, 16)
    }

    private func reset() {
        var config = prefs.options
        let initial = Options()
        switch page {
        case .general:
            config.shortcut = ""
            config.settingsKey = nil
            config.firstDay = 0
            config.adjacent = true
        case .appearance: config.applyAppearance(initial)
        case .layout:
            config.blocks = initial.blocks
            config.hidden = initial.hidden
        case .reminders: config.alerts = initial.alerts
        case .data: break
        }
        prefs.options = config
    }

    private var general: some View {
        ScrollView {
            VStack(spacing: 30) {
                SettingsGroup("启动") {
                    HStack {
                        Text("登录时启动")
                        Spacer()
                        Toggle("登录时启动", isOn: Binding(get: { prefs.login }, set: { _ in prefs.toggleLogin() })).labelsHidden()
                    }.frame(height: 40)
                }
                SettingsGroup("日历") {
                    HStack {
                        Text("显示相邻月份日期")
                        Spacer()
                        Toggle("显示相邻月份日期", isOn: $prefs.options.adjacent).labelsHidden()
                    }.frame(height: 40)
                    HStack(spacing: 6) {
                        Text("每周开始于")
                        Spacer()
                        ForEach([6,0,1,2,3,4,5], id: \.self) { index in
                            Button { prefs.options.firstDay = index } label: {
                                Text("周" + String(Array("一二三四五六日")[index]))
                                    .font(.system(size: 12, weight: .semibold))
                                    .frame(width: 34, height: 23)
                                    .foregroundColor(prefs.options.startDay == index ? .white : .primary)
                                    .background(prefs.options.startDay == index ? Color.blue : .primary.opacity(0.15),
                                                in: RoundedRectangle(cornerRadius: 4))
                            }.buttonStyle(.plain)
                        }
                    }.frame(height: 40)
                    HStack {
                        Text("节假日地区")
                        Spacer()
                        Text("中国大陆").frame(width: 140, height: 24)
                            .background(.primary.opacity(0.08), in: RoundedRectangle(cornerRadius: 5))
                    }.frame(height: 40)
                }
                SettingsGroup("键盘快捷键") {
                    HStack { Text("显示或隐藏日历"); Spacer(); KeyRecorder(value: $prefs.options.shortcut) }.frame(height: 40)
                    HStack {
                        Text("显示或隐藏设置")
                        Spacer()
                        KeyRecorder(value: Binding(get: { prefs.options.settingsKey ?? "" }, set: { prefs.options.settingsKey = $0 }))
                    }.frame(height: 40)
                    if !prefs.shortcutError.isEmpty { Text(prefs.shortcutError).foregroundStyle(.red).padding(.bottom) }
                }
            }.toggleStyle(.switch).padding(20)
        }
    }

    private func appearanceDetail(_ detail: Detail) -> some View {
        ScrollView {
            VStack(spacing: 18) {
                SettingsGroup(detail.rawValue) {
                    if detail == .size {
                        Picker("日期格尺寸", selection: $prefs.options.density) {
                            ForEach(Density.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                        }.pickerStyle(.segmented).frame(height: 46)
                    } else {
                        Stepper("日期字号   \(Int(prefs.options.fontSize) + prefs.options.fontOffset) pt",
                                value: $prefs.options.fontOffset, in: -2...2).frame(height: 38)
                        Picker("今日与选中颜色", selection: $prefs.options.tint) {
                            ForEach(Tint.allCases, id: \.self) { tint in Text(tint.rawValue).tag(tint) }
                        }.frame(height: 38)
                    }
                }
                preview
            }.padding(20)
        }
    }

    private func move(_ block: Block, by offset: Int) {
        guard let index = prefs.options.blocks.firstIndex(of: block),
              prefs.options.blocks.indices.contains(index + offset) else { return }
        prefs.options.blocks.swapAt(index, index + offset)
    }

    private var layout: some View {
        Section("拖动调整顺序") {
            ForEach(prefs.options.blocks, id: \.self) { block in
                HStack {
                    Image(systemName: "line.3.horizontal")
                        .foregroundStyle(.secondary)
                        .frame(width: 24, height: 24)
                        .contentShape(Rectangle())
                        .draggable(block.rawValue)
                    Text(block.rawValue)
                    Spacer()
                    Button { move(block, by: -1) } label: { Image(systemName: "chevron.up") }
                        .buttonStyle(.borderless).disabled(block == prefs.options.blocks.first).help("上移")
                    Button { move(block, by: 1) } label: { Image(systemName: "chevron.down") }
                        .buttonStyle(.borderless).disabled(block == prefs.options.blocks.last).help("下移")
                    if block == .calendar {
                        Text("始终显示").foregroundStyle(.secondary)
                    } else {
                        Toggle(block.rawValue, isOn: Binding(get: { !prefs.options.hidden.contains(block) }, set: { visible in
                            if visible { prefs.options.hidden.remove(block) } else { prefs.options.hidden.insert(block) }
                        })).labelsHidden().toggleStyle(.switch)
                    }
                }
                .contentShape(Rectangle())
                .dropDestination(for: String.self) { items, _ in
                    guard let value = items.first, let source = Block(rawValue: value),
                          let from = prefs.options.blocks.firstIndex(of: source),
                          let to = prefs.options.blocks.firstIndex(of: block), from != to else { return false }
                    prefs.options.blocks.move(fromOffsets: [from], toOffset: from < to ? to + 1 : to)
                    return true
                }
            }
            Text("设置、近期假期和固定按钮始终保留在底部。").font(.callout).foregroundStyle(.secondary)
        }
    }
}
