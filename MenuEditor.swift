import SwiftUI

enum MenuToken: Codable, Equatable {
    case iconStyle(Int)
    case literal(String)
    case field(MenuField)
    case year, shortYear, cycle, month, paddedMonth, chineseMonth, lunarMonth, day, paddedDay, lunarDay
    case longWeekday, shortWeekday, weekNumber, ordinal

    var icon: Int? {
        if case .iconStyle(let index) = self { return index }
        return nil
    }

    var color: Color {
        switch self {
        case .cycle, .lunarMonth, .lunarDay: .black
        case .literal(let text) where !text.trimmingCharacters(in: .whitespaces).isEmpty:
            Color(red: 0.71, green: 0.55, blue: 0.36)
        default: Color(red: 0.03, green: 0.29, blue: 0.85)
        }
    }

    func text(_ date: Date) -> String {
        switch self {
        case .iconStyle: ""
        case .literal(let value): value
        case .field(let field): field.value(date)
        case .year: String(date.year)
        case .shortYear: String(date.year % 100)
        case .cycle: String(Lunar(date).year.prefix(2))
        case .month: String(date.month)
        case .paddedMonth: String(format: "%02d", date.month)
        case .chineseMonth: ["一","二","三","四","五","六","七","八","九","十","十一","十二"][date.month-1]
        case .lunarMonth: String(Lunar(date).month.dropLast())
        case .day: String(date.number)
        case .paddedDay: String(format: "%02d", date.number)
        case .lunarDay: Lunar(date).day
        case .longWeekday: "星期" + date.weekday.suffix(1)
        case .shortWeekday: String(date.weekday.suffix(1))
        case .weekNumber: String(date.week)
        case .ordinal: String(Calendar.china.ordinality(of: .day, in: .year, for: date)!)
        }
    }
}

extension Options {
    var menuTokens: [MenuToken] {
        if let tokens { return tokens }
        var result: [MenuToken] = icon ? [.iconStyle(iconIndex)] : []
        for (index, field) in fields.enumerated() {
            if index > 0 && !separator.isEmpty { result.append(.literal(separator)) }
            result.append(.field(field))
        }
        return result
    }

    var validTokens: Bool {
        let items = menuTokens
        guard items.count <= 20, icon == (items.first?.icon != nil),
              icon || !items.map({ $0.text(.today) }).joined().trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        else { return false }
        for (index, item) in items.enumerated() {
            if let style = item.icon, index != 0 || !MenuIcon.names.indices.contains(style) { return false }
            if case .literal(let text) = item, text.count > 16 || text.contains(where: \.isNewline) { return false }
        }
        return true
    }
}

struct MenuSample: View {
    let options: Options
    let date: Date
    var body: some View {
        HStack(spacing: 3) {
            if options.icon { Image(nsImage: MenuIcon.image(options.iconIndex, day: date.number)) }
            Text(options.title(date)).lineLimit(1).truncationMode(.tail)
        }
    }
}

struct MenuEditor: View {
    @Binding var options: Options
    let done: () -> Void
    @LocalState private var draft: Options
    @LocalState private var editing = false
    @LocalState private var custom = ""
    private let today = Date.today

    init(options: Binding<Options>, done: @escaping () -> Void) {
        self._options = options
        self.done = done
        var initial = options.wrappedValue
        initial.tokens = initial.menuTokens
        _draft = State(initialValue: initial)
    }

    var body: some View {
        VStack(spacing: 12) {
            ScrollView {
                VStack(spacing: 11) {
                    row("年", [.year, .shortYear, .cycle, .literal("年")])
                    row("月", [.month, .paddedMonth, .chineseMonth, .lunarMonth, .literal("月")])
                    row("日", [.paddedDay, .day, .lunarDay, .literal("日")])
                    row("星期", [.longWeekday, .field(.weekday), .shortWeekday])
                    row("周数 / 天数", [.weekNumber, .ordinal])
                    row("图标", MenuIcon.names.indices.map(MenuToken.iconStyle))
                    row("间隔", [.literal(" "), .literal("   "), .literal(" · "), .literal(" | ")])
                    row("假期", [.field(.holiday), .field(.workdays), .field(.status), .field(.term)])
                    HStack(spacing: 24) {
                        Text("预览").frame(width: 110, alignment: .trailing)
                        MenuSample(options: draft, date: today)
                        Spacer()
                    }.frame(height: 30)
                }.padding(.horizontal, 16)
            }
            Toggle("智能切换假期与补班提示", isOn: $draft.smart).toggleStyle(.switch)
            HStack {
                ScrollViewReader { proxy in
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(Array(draft.menuTokens.enumerated()), id: \.offset) { index, token in
                                Button { remove(index) } label: {
                                    chip(token)
                                        .overlay(alignment: .topTrailing) {
                                            Image(systemName: "xmark.circle.fill").foregroundStyle(.white, .red)
                                                .font(.system(size: 12)).offset(x: 5, y: -4)
                                        }
                                }.buttonStyle(.plain).id(index)
                            }
                        }.padding(8)
                    }
                    .onChange(of: draft.menuTokens.count) { _, count in
                        if count > 0 { proxy.scrollTo(count-1, anchor: .trailing) }
                    }
                }
                .frame(height: 44).background(.secondary.opacity(0.18), in: RoundedRectangle(cornerRadius: 7))
                Button { editing = true } label: {
                    Image(systemName: "pencil.line").font(.title2).frame(width: 32, height: 32)
                        .foregroundStyle(.white).background(.orange, in: Circle())
                }.buttonStyle(.plain).help("自定义字符")
                .popover(isPresented: $editing) {
                    HStack {
                        TextField("文字或 Emoji", text: $custom).frame(width: 160)
                        Button("添加") { append(.literal(custom)); editing = false; custom = "" }
                            .disabled(custom.isEmpty || custom.count > 16)
                    }.padding()
                }
            }.padding(.horizontal, 36)
            HStack {
                Button("清空") { draft.tokens = []; draft.icon = false }
                Button("应用") {
                    options.tokens = draft.tokens
                    options.icon = draft.icon
                    options.smart = draft.smart
                    done()
                }.buttonStyle(.borderedProminent).controlSize(.large).disabled(!draft.validTokens)
            }.padding(.bottom, 22)
        }
    }

    private func append(_ token: MenuToken) {
        var items = draft.menuTokens
        if token.icon != nil {
            items.removeAll { $0.icon != nil }
            items.insert(token, at: 0)
        } else {
            items.append(token)
        }
        guard items.count <= 20 else { NSSound.beep(); return }
        draft.tokens = items
        draft.icon = items.first?.icon != nil
    }

    private func remove(_ index: Int) {
        draft.tokens?.remove(at: index)
        draft.icon = draft.tokens?.first?.icon != nil
    }

    private func row(_ title: String, _ items: [MenuToken]) -> some View {
        HStack(spacing: 24) {
            Text(title).frame(width: 110, alignment: .trailing)
            HStack(spacing: 10) {
                ForEach(items.indices, id: \.self) { index in
                    Button { append(items[index]) } label: { chip(items[index]) }
                        .buttonStyle(.plain)
                        .help(hint(items[index]))
                }
            }
            Spacer(minLength: 0)
        }.frame(height: 28)
    }

    private func hint(_ token: MenuToken) -> String {
        switch token {
        case .paddedDay, .paddedMonth: "保留两位数字"
        case .ordinal: "今年第几天"
        case .weekNumber: "本年第几周"
        case .iconStyle(let index): MenuIcon.names[index]
        case .literal(let text) where text.allSatisfy(\.isWhitespace): "\(text.count) 个空格"
        default: token.text(today)
        }
    }

    @ViewBuilder private func chip(_ item: MenuToken) -> some View {
        if let icon = item.icon {
            Image(nsImage: MenuIcon.image(icon, day: today.number)).frame(width: 25, height: 24).contentShape(Rectangle())
        } else {
            let title: String = {
                if case .field(let field) = item, field != .weekday { return field.rawValue }
                return item.text(today)
            }()
            Text(title).font(.system(size: 13, weight: .medium)).lineLimit(1)
                .foregroundStyle(.white).padding(.horizontal, 6).frame(minWidth: title == "   " ? 34 : 22, minHeight: 25)
                .background(item.color, in: RoundedRectangle(cornerRadius: 5))
        }
    }
}
