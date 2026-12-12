import SwiftUI
import UniformTypeIdentifiers

struct SettingsGroup<Content: View>: View {
    let title: String
    let content: Content
    init(_ title: String, @ViewBuilder content: () -> Content) {
        self.title = title
        self.content = content()
    }
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title).font(.system(size: 15, weight: .bold)).padding(.leading, 4)
            VStack(alignment: .leading, spacing: 0) { content }
                .font(.system(size: 13, weight: .medium))
                .padding(.horizontal, 16).frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.secondary.opacity(0.14), in: RoundedRectangle(cornerRadius: 9))
        }
    }
}

extension Options {
    mutating func applyAppearance(_ source: Options) {
        fields = source.fields
        icon = source.icon
        tokens = source.tokens
        separator = source.separator
        smart = source.smart
        density = source.density
        tint = source.tint
        fontOffset = source.fontOffset
        lunar = source.lunar
        terms = source.terms
        festivals = source.festivals
        badges = source.badges
        week = source.week
    }

    func exportedAppearance() throws -> Data {
        var appearance = Options()
        appearance.applyAppearance(self)
        return try JSONEncoder().encode(appearance)
    }

    mutating func importAppearance(_ data: Data) throws {
        let config = try JSONDecoder().decode(Options.self, from: data)
        guard (-2...2).contains(config.fontOffset), config.fields.count <= 4, config.separator.count <= 8,
              config.validTokens else { throw CocoaError(.fileReadCorruptFile) }
        applyAppearance(config)
    }
}

struct AppearanceView: View {
    @ObservedObject var prefs: Preferences
    @Binding var detail: Detail?
    @LocalState private var today = Date.today

    var body: some View {
        ScrollView {
            VStack(spacing: 29) {
                SettingsGroup("菜单栏图标") {
                    HStack(spacing: 18) {
                        MenuSample(options: prefs.options, date: today)
                            .padding(.horizontal, 9).frame(height: 26)
                            .background(.black.opacity(0.25), in: RoundedRectangle(cornerRadius: 6))
                        Button { today = .today; prefs.refreshMenu?() } label: {
                            Label("刷新", systemImage: "arrow.clockwise")
                        }
                        Spacer()
                        customize(.menu)
                    }.buttonStyle(.plain).padding(.top, 16)
                    Text("这里显示的是当前菜单栏中的图标和文字。")
                        .foregroundStyle(.secondary).font(.callout).padding(.vertical, 13)
                }
                SettingsGroup("日历菜单") {
                    Text("标签样式").padding(.top, 16)
                    HStack(spacing: 20) {
                        tagStyle(true)
                        tagStyle(false)
                    }.padding(.leading, 24).padding(.vertical, 20)
                    Divider()
                    HStack { Text("日历尺寸"); Spacer(); customize(.size) }.frame(height: 39)
                    Divider()
                    HStack { Text("字体与颜色"); Spacer(); customize(.color) }.frame(height: 39)
                }
                SettingsGroup("导入与导出") {
                    transferRow("导出外观…", "保存菜单栏、日历尺寸、字体和颜色，方便换机使用。", export: true)
                    Divider()
                    transferRow("导入外观…", "从文件恢复外观，将替换当前外观设置。", export: false)
                }
                SettingsGroup("月历显示") {
                    Toggle("农历日期", isOn: $prefs.options.lunar).frame(height: 38)
                    Toggle("二十四节气", isOn: $prefs.options.terms).frame(height: 38)
                    Toggle("节日名称", isOn: $prefs.options.festivals).frame(height: 38)
                    Toggle("详情中的周数", isOn: $prefs.options.week).frame(height: 38)
                }.toggleStyle(.switch)
            }.padding(20)
        }
    }

    private func customize(_ destination: Detail) -> some View {
        Button { detail = destination } label: {
            HStack { Text("自定义"); Image(systemName: "chevron.right").foregroundStyle(.secondary) }
        }.buttonStyle(.plain)
    }

    private func tagStyle(_ badges: Bool) -> some View {
        Button { prefs.options.badges = badges } label: {
            VStack(spacing: 10) {
                HStack(spacing: 8) {
                    tag("1", "元旦", badges ? "休" : "", .red)
                    tag("29", "廿七", badges ? "班" : "", .blue)
                }
                Image(systemName: badges == prefs.options.badges ? "checkmark.square.fill" : "square")
                    .font(.system(size: 18, weight: .bold)).foregroundStyle(.blue)
            }.contentShape(Rectangle())
        }.buttonStyle(.plain).help(badges ? "色块和休班角标" : "仅色块")
    }

    private func tag(_ number: String, _ subtitle: String, _ badge: String, _ color: Color) -> some View {
        VStack(spacing: 1) {
            Text(number).font(.system(size: 16))
            Text(subtitle).font(.system(size: 9))
        }.foregroundStyle(color).frame(width: 36, height: 36)
            .background(color.opacity(0.17), in: RoundedRectangle(cornerRadius: 6))
            .overlay(alignment: .topTrailing) {
                if !badge.isEmpty {
                    Text(badge).font(.system(size: 8).bold()).foregroundStyle(.white).padding(1)
                        .background(color, in: RoundedRectangle(cornerRadius: 3))
                }
            }
    }

    private func transferRow(_ title: String, _ hint: String, export: Bool) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                Text(hint).font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
            Spacer()
            Button(title) { transfer(export: export) }.frame(width: 136)
        }.frame(minHeight: 65)
    }

    private func transfer(export: Bool) {
        let panel = export ? NSSavePanel() : NSOpenPanel()
        panel.allowedContentTypes = [.json]
        if export { panel.nameFieldStringValue = "WorkCal 外观.json" }
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            if export {
                try prefs.options.exportedAppearance().write(to: url, options: .atomic)
            } else {
                let data = try Data(contentsOf: url)
                try prefs.options.importAppearance(data)
            }
        } catch { NSAlert(error: error).runModal() }
    }
}
