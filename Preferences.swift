import SwiftUI
import ServiceManagement

typealias LocalState<Value> = SwiftUI.State<Value>

enum MenuField: String, Codable, CaseIterable {
    case date = "公历", weekday = "星期", lunar = "农历", holiday = "假期倒计时"
    case workdays = "剩余工作日", status = "休班状态", week = "周数", term = "下个节气"

    func value(_ today: Date) -> String {
        switch self {
        case .date: return today.short
        case .weekday: return today.weekday
        case .lunar:
            let lunar = Lunar(today)
            return lunar.month + lunar.day
        case .holiday:
            guard let vacation = today.upcoming else { return "假期待更新" }
            return today < vacation.start ? "\(vacation.name) \(today.days(to: vacation.start))天" :
                "\(vacation.name)第\(vacation.start.days(to: today)+1)天"
        case .workdays:
            guard let vacation = today.upcoming else { return "假期待更新" }
            if today >= vacation.start { return "还休\(today.days(to: vacation.end)+1)天" }
            return "再上\(vacation.workdays(after: today))天班"
        case .status:
            if today.shift != nil { return "补班" }
            return today.holiday == nil ? today.status : "放假"
        case .week: return "第\(today.week)周"
        case .term:
            for offset in 0...18 {
                if let name = today.adding(offset).term { return offset == 0 ? name : "\(name) \(offset)天" }
            }
            return "节气待更新"
        }
    }
}

enum MenuStyle: String, CaseIterable {
    case lunar = "日期和农历", countdown = "日期和假期", both = "农历和假期", compact = "仅日期"

    var fields: [MenuField] {
        switch self {
        case .lunar: [.lunar]
        case .countdown: [.holiday]
        case .both: [.lunar, .holiday]
        case .compact: []
        }
    }
}

enum Block: String, CaseIterable, Codable {
    case holiday = "假期倒计时", calendar = "月历", details = "日期详情", weekend = "本周调休"
}

enum Density: String, CaseIterable, Codable {
    case compact = "紧凑", standard = "标准", large = "宽松"
    var width: CGFloat {
        switch self { case .compact: 322; case .standard: 364; case .large: 406 }
    }
    var height: CGFloat {
        switch self { case .compact: 36; case .standard: 44; case .large: 50 }
    }
}

enum Tint: String, CaseIterable, Codable {
    case blue = "海蓝", purple = "紫罗兰", green = "松绿", orange = "橙红"
    var color: Color {
        switch self {
        case .blue: .blue
        case .purple: .purple
        case .green: Color(red: 0.02, green: 0.50, blue: 0.40)
        case .orange: Color(red: 0.84, green: 0.27, blue: 0.12)
        }
    }
}

struct Options: Codable, Equatable {
    var fields = MenuStyle.both.fields
    var icon = true
    var separator = " · "
    var smart = false
    var shortcut = ""
    var sunday = false
    var firstDay: Int?
    var tokens: [MenuToken]?
    var settingsKey: String?
    var startDay: Int { firstDay ?? (sunday ? 6 : 0) }
    var weekdays: [Character] {
        let names = Array("一二三四五六日")
        return (0..<7).map { names[($0 + startDay) % 7] }
    }
    var adjacent = true
    var lunar = true
    var terms = true
    var festivals = true
    var badges = true
    var week = true
    var density = Density.standard
    var fontOffset = 0
    var tint = Tint.blue
    var blocks = Block.allCases
    var hidden: Set<Block> = [.weekend]
    var alerts = AlertOptions()
    var automatic = false

    mutating func preset(_ style: MenuStyle) {
        tokens = nil
        icon = true
        fields = style.fields
        separator = " · "
        smart = false
    }

    func title(_ date: Date) -> String {
        if smart {
            if date.shift != nil { return "今天补班" }
            if date.adding(1).shift != nil { return "明天补班" }
            if let holiday = date.holiday {
                return "\(holiday.name) \(holiday.start.days(to: date)+1)/\(holiday.length)天"
            }
            if let holiday = date.adding(1).holiday { return "明天放假 · \(holiday.name)" }
            if let festival = Lunar(date).festival { return festival }
        }
        if let tokens { return tokens.map { $0.text(date) }.joined() }
        return fields.map { $0.value(date) }.joined(separator: separator)
    }

    var iconIndex: Int { tokens?.first?.icon ?? 4 }
    var menuImage: NSImage? {
        guard icon else { return nil }
        return MenuIcon.image(iconIndex, day: Date.today.number)
    }
    var cellWidth: CGFloat { (density.width - 28) / 7 }
    var fontSize: CGFloat { density == .compact ? 14 : density == .standard ? 16 : 18 }
}

@MainActor
final class Preferences: ObservableObject {
    private let defaults: UserDefaults
    var refreshMenu: (() -> Void)?
    var changed: ((Options, Options) -> Void)?
    @Published var options: Options {
        didSet {
            guard options != oldValue else { return }
            defaults.set(try? JSONEncoder().encode(options), forKey: "options.v1")
            changed?(oldValue, options)
        }
    }
    @Published var login = SMAppService.mainApp.status == .enabled
    @Published var shortcutError = ""

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        if let data = defaults.data(forKey: "options.v1"), let saved = try? JSONDecoder().decode(Options.self, from: data) {
            options = saved
        } else {
            var initial = Options()
            initial.preset(MenuStyle(rawValue: defaults.string(forKey: "style") ?? "") ?? .both)
            options = initial
        }
    }

    func toggleLogin() {
        let service = SMAppService.mainApp
        do {
            switch service.status {
            case .enabled: try service.unregister()
            case .requiresApproval: SMAppService.openSystemSettingsLoginItems()
            default:
                try service.register()
                if service.status == .requiresApproval { SMAppService.openSystemSettingsLoginItems() }
            }
        } catch { NSAlert(error: error).runModal() }
        login = service.status == .enabled
    }
}
