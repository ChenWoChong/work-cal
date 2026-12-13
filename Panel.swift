import SwiftUI

struct CalendarPanel: View {
    let today: Date
    let options: Options
    let maxHeight: CGFloat
    let settings: () -> Void
    let pin: (Bool) -> Void
    @LocalState private var selected: Date
    let holidays: (@escaping (Date) -> Void) -> Void
    @LocalState private var pinned = false
    @LocalState private var slide = MonthSlide()
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var scheme

    init(today: Date, options: Options, maxHeight: CGFloat = 900,
         settings: @escaping () -> Void = {}, holidays: @escaping (@escaping (Date) -> Void) -> Void = { _ in },
         pin: @escaping (Bool) -> Void = { _ in }) {
        self.today = today
        self.options = options
        self.maxHeight = maxHeight
        self.settings = settings
        self.pin = pin
        self.holidays = holidays
        _selected = State(initialValue: today)
    }

    var body: some View {
        VStack(spacing: 0) {
            ViewThatFits(in: .vertical) {
                sections.fixedSize(horizontal: false, vertical: true)
                ScrollView { sections }.frame(height: maxHeight - 42)
            }
            .frame(maxHeight: maxHeight - 42)
            .fixedSize(horizontal: false, vertical: true)
            Divider()
            HStack(spacing: 16) {
                Button(action: settings) { Image(systemName: "gearshape").font(.title3) }
                    .help("设置 ⌘,").accessibilityLabel("设置").keyboardShortcut(",")
                Button(action: showHolidays) { Label("近期假期", systemImage: "calendar.badge.clock") }
                Spacer()
                Button {
                    pinned.toggle()
                    pin(pinned)
                } label: { Image(systemName: pinned ? "pin.fill" : "pin") }
                .help(pinned ? "取消固定" : "保持面板打开")
                Button { NSApp.terminate(nil) } label: { Image(systemName: "power") }
                    .help("退出 WorkCal").keyboardShortcut("q")
            }
            .foregroundStyle(.secondary)
            .frame(height: 41)
        }
        .buttonStyle(.plain)
        .padding(.horizontal, 14)
        .frame(width: options.density.width)
    }

    private func showHolidays() {
        holidays(select)
    }

    private func select(_ date: Date) {
        if date.first != selected.first {
            slide.distance = options.cellWidth * (date > selected ? -7 : 7)
        }
        selected = date
    }

    private var sections: some View {
        let blocks = options.blocks.filter { !options.hidden.contains($0) }
        return VStack(spacing: 0) {
            ForEach(blocks, id: \.self) { block in
                if block != blocks.first { Divider() }
                switch block {
                case .holiday:
                    Button(action: showHolidays) { countdown.contentShape(Rectangle()) }
                case .calendar:
                    monthHeader
                    monthGrid.padding(.bottom, 8)
                case .details: details
                case .weekend: weekend
                }
            }
        }
    }

    private var weekend: some View {
        let saturday = today.adding(5 - today.column)
        let days = [saturday, saturday.adding(1)]
        let shifts = days.filter { $0.shift != nil }
        let known = days.allSatisfy { Holiday.sources[$0.year] != nil }
        let message = !known ? "暂无调休数据" : shifts.isEmpty ? "周六、周日休息" :
            shifts.map { $0.short + $0.weekday }.joined(separator: "、") + "补班"
        return HStack {
            Label("本周末", systemImage: "calendar")
            Spacer()
            Text(message).foregroundColor(shifts.isEmpty ? .secondary : DayMark.work.text(in: scheme))
        }.font(.callout).frame(height: 39)
    }

    private var countdown: some View {
        HStack {
            if let vacation = today.upcoming {
                let active = today >= vacation.start
                let remaining = active ? today.days(to: vacation.end) + 1 : today.days(to: vacation.start)
                VStack(alignment: .leading, spacing: 4) {
                    Text(active ? "假期中 · \(vacation.countdown(today))" : "下一个假期")
                        .font(.caption).foregroundStyle(.secondary)
                    Text(vacation.name).font(.system(size: 23, weight: .bold))
                    Text("\(vacation.range) · 放假 \(vacation.length) 天")
                    Text(active ? vacation.shiftText : "还需上班 \(vacation.workdays(after: today)) 天 · \(vacation.shiftText)")
                        .foregroundStyle(.secondary).lineLimit(2).minimumScaleFactor(0.85)
                }
                .font(.caption)
                Spacer()
                VStack(alignment: .trailing, spacing: 0) {
                    Text(active ? "剩余（含今天）" : remaining == 1 ? "明天放假" : "距离放假")
                        .font(.caption2).foregroundStyle(.secondary)
                    HStack(alignment: .firstTextBaseline, spacing: 3) {
                        Text("\(remaining)").font(.system(size: 43, weight: .bold, design: .rounded))
                        Text("天").font(.headline)
                    }.foregroundStyle(scheme == .dark
                        ? Color(red: 1, green: 0.51, blue: 0.49)
                        : Color(red: 0.8, green: 0.18, blue: 0.2))
                }
            } else {
                Text("后续假期安排待更新").font(.headline)
                Spacer()
            }
            Image(systemName: "chevron.right").foregroundStyle(.tertiary)
        }.frame(height: 106)
    }

    private var monthHeader: some View {
        HStack(spacing: 12) {
            Text("\(String(selected.year))年 \(selected.month)月").font(.title3.bold())
            Spacer()
            Button { move(-1) } label: { Image(systemName: "chevron.left.circle.fill") }.help("上个月").keyboardShortcut(.leftArrow, modifiers: [])
            Button("今天") { select(today) }.font(.callout).keyboardShortcut("t", modifiers: [])
            Button { move(1) } label: { Image(systemName: "chevron.right.circle.fill") }.help("下个月").keyboardShortcut(.rightArrow, modifiers: [])
        }.font(.title3).frame(height: 42)
    }

    private func move(_ step: Int) {
        if let month = Calendar.china.date(byAdding: .month, value: step, to: selected) {
            select(month)
        }
    }

    private var monthGrid: some View {
        let month = selected.first
        let gridHeight = 6 * (options.density.height - 1)
        return VStack(spacing: 0) {
            HStack(spacing: 0) {
                ForEach(options.weekdays, id: \.self) { title in
                    Text(String(title)).font(.caption.weight(.medium))
                        .foregroundColor("六日".contains(title) ? DayMark.rest.text(in: scheme) : .secondary)
                        .frame(width: options.cellWidth, height: 22)
                }
            }
            ZStack {
                MonthPage(month: month, today: today, selected: selected, options: options,
                          height: gridHeight, select: select)
                    .id(month)
                    .transition(slide)
            }
            .frame(width: options.cellWidth * 7, height: gridHeight)
            .clipped()
            .animation(reduceMotion ? nil : .easeInOut(duration: 0.18), value: month)
        }
    }

    private var details: some View {
        let lunar = Lunar(selected)
        let distance = today.days(to: selected)
        let relative = distance == 0 ? "今天" : "\(abs(distance)) 天" + (distance > 0 ? "后" : "前")
        let reminder = selected == today && today.adding(1).shift != nil ? "明天补班" : nil
        return VStack(alignment: .leading, spacing: 5) {
            HStack {
                Text("\(relative) · \(selected.short) \(selected.weekday)").bold()
                Spacer()
                if options.week { Text("第 \(selected.week) 周").foregroundStyle(.secondary) }
            }
            Text("农历 \(lunar.month)\(lunar.day) · \(lunar.year)")
            HStack {
                Text([lunar.festival, selected.term, selected.status].compactMap { $0 }.joined(separator: " · "))
                Spacer()
                if let reminder { Text(reminder).foregroundStyle(DayMark.work.text(in: scheme)).bold() }
            }.font(.caption).foregroundStyle(.secondary)
        }.frame(height: 83)
    }
}

// The outgoing page needs the direction of this click, not the one that brought it in.
private final class MonthSlide: Transition {
    var distance: CGFloat = 0

    func body(content: Content, phase: TransitionPhase) -> some View {
        content.offset(x: phase.value * distance)
    }
}

private struct MonthPage: View {
    let month: Date
    let today: Date
    let selected: Date
    let options: Options
    let height: CGFloat
    let select: (Date) -> Void

    var body: some View {
        let dates = month.grid(firstDay: options.startDay)
        let marks = dates.map { DayMark(date: $0, month: month, showAdjacent: options.adjacent) }
        let rows = dates.count / 7
        let rowHeight = height / CGFloat(rows)
        return VStack(spacing: 0) {
            ForEach(0..<rows, id: \.self) { row in
                HStack(spacing: 0) {
                    ForEach(0..<7, id: \.self) { column in
                        let index = row * 7 + column
                        let date = dates[index]
                        let adjacent = date.month != month.month
                        if options.adjacent || !adjacent {
                            CalendarDay(date: date, current: date == today, selected: date == selected,
                                        adjacent: adjacent, mark: marks[index], joins: DayMark.joins(at: index, in: marks),
                                        options: options, select: select)
                        } else {
                            Color.clear.frame(width: options.cellWidth)
                        }
                    }
                }
                .frame(height: rowHeight)
            }
        }
    }
}

private struct CalendarDay: View {
    let date: Date
    let current: Bool
    let selected: Bool
    let adjacent: Bool
    let mark: DayMark?
    let joins: Edge.Set
    let options: Options
    let select: (Date) -> Void
    @LocalState private var hovered = false
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let lunar = Lunar(date)
        let festival = options.festivals ? lunar.festival : nil
        let term = options.terms ? date.term : nil
        let subtitle = festival ?? term ?? (options.lunar ? lunar.short : nil)
        let color: Color
        if festival != nil {
            color = DayMark.rest.text(in: scheme)
        } else if term != nil {
            color = scheme == .dark ? Color(red: 0.46, green: 0.82, blue: 0.81)
                                    : Color(red: 0.05, green: 0.37, blue: 0.39)
        } else {
            color = .secondary
        }
        return Button { select(date) } label: {
            DayLabel(number: date.number, subtitle: subtitle, subtitleColor: color, mark: mark,
                     options: options, joins: joins, current: current, selected: selected, adjacent: adjacent, hovered: hovered)
        }
        .onHover { hovered = $0 }
        .help("\(date.short) \(date.weekday) · \(lunar.month)\(lunar.day) · \(date.status)")
        .accessibilityLabel("\(date.short) \(date.weekday) \(subtitle ?? "") \(date.status)")
    }
}

enum DayMark: String {
    case rest = "休", work = "班"

    init?(date: Date, month: Date, showAdjacent: Bool) {
        guard showAdjacent || date.month == month.month else { return nil }
        if date.shift != nil { self = .work }
        else if date.holiday != nil { self = .rest }
        else { return nil }
    }

    // Only join visible rest days within the same calendar row.
    static func joins(at index: Int, in marks: [DayMark?]) -> Edge.Set {
        guard marks[index] == .rest else { return [] }
        var edges: Edge.Set = []
        if index % 7 > 0 && marks[index - 1] == .rest { edges.insert(.leading) }
        if index % 7 < 6 && index + 1 < marks.count && marks[index + 1] == .rest { edges.insert(.trailing) }
        return edges
    }

    struct Palette {
        let background, number, subtitle, badge: Color

        init(_ background: Int, _ number: Int, _ subtitle: Int, _ badge: Int) {
            func rgb(_ value: Int) -> Color {
                Color(red: Double(value >> 16) / 255, green: Double((value >> 8) & 255) / 255,
                      blue: Double(value & 255) / 255)
            }
            self.background = rgb(background)
            self.number = rgb(number)
            self.subtitle = rgb(subtitle)
            self.badge = rgb(badge)
        }
    }

    func palette(in scheme: ColorScheme) -> Palette {
        switch self {
        case .rest: scheme == .dark ? Palette(0x65343D, 0xFFB9B7, 0xF8AAA9, 0xB63D48)
                                    : Palette(0xF6D0D2, 0x90232E, 0x923A42, 0xB43843)
        case .work: scheme == .dark ? Palette(0x224871, 0xB8D9FF, 0xA1CEFF, 0x2B61A7)
                                    : Palette(0xC6DEFB, 0x164785, 0x305785, 0x2A60A4)
        }
    }

    func text(in scheme: ColorScheme) -> Color {
        switch self {
        case .rest: scheme == .dark ? Color(red: 1, green: 0.57, blue: 0.54)
                                    : Color(red: 0.66, green: 0.16, blue: 0.19)
        case .work: scheme == .dark ? Color(red: 0.55, green: 0.75, blue: 1)
                                    : Color(red: 0.13, green: 0.33, blue: 0.6)
        }
    }
}

struct DayLabel: View {
    let number: Int
    let subtitle: String?
    var subtitleColor: Color = .secondary
    let mark: DayMark?
    let options: Options
    var joins: Edge.Set = []
    var current = false
    var selected = false
    var adjacent = false
    var hovered = false
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 8, style: .continuous)
        let size = options.fontSize + CGFloat(options.fontOffset)
        let badgeSize: CGFloat = options.density == .compact ? 12 : 14
        let marked = mark != nil && options.badges
        let palette = mark?.palette(in: scheme)
        let left: CGFloat = joins.contains(.leading) ? 0 : 9
        let right: CGFloat = joins.contains(.trailing) ? 0 : 9
        let band = UnevenRoundedRectangle(topLeadingRadius: left, bottomLeadingRadius: left,
                                          bottomTrailingRadius: right, topTrailingRadius: right)
        return VStack(spacing: 0) {
            Text(String(number))
                .font(.system(size: size, weight: mark == nil ? .semibold : .bold, design: .rounded))
                .underline(current && mark != nil && !selected)
                .padding(.trailing, marked ? (number >= 10 ? 10 : 5) : 0)
            if options.lunar || options.festivals || options.terms {
                Text(subtitle ?? " ").lineLimit(1).minimumScaleFactor(0.8)
                    .font(.system(size: min(13, size * 0.67), weight: mark == nil ? .regular : .medium))
                    .foregroundStyle(palette?.subtitle ?? (current ? .white : subtitleColor))
            }
        }
        .foregroundStyle(palette?.number ?? (current ? Color.white : .primary))
        .opacity(adjacent && !current && mark == nil ? 0.48 : 1)
        .frame(width: options.cellWidth - 4, height: options.density.height - 4)
        .background {
            if current && mark == nil { shape.fill(options.tint.color) }
        }
        .overlay(shape.fill(hovered ? Color.primary.opacity(0.07) : .clear))
        .overlay {
            if selected && (!current || mark != nil) {
                shape.strokeBorder(palette?.number ?? options.tint.color, lineWidth: 1.5)
            }
        }
        .overlay(alignment: .topTrailing) {
            if let mark, let palette, marked {
                Text(mark.rawValue).font(.system(size: badgeSize - 4, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(width: badgeSize, height: badgeSize)
                    .background(palette.badge, in: RoundedRectangle(cornerRadius: 4))
                    .padding(.top, 1)
            }
        }
        .frame(width: options.cellWidth)
        .background {
            if let palette {
                band.fill(palette.background)
                    .padding(.leading, left == 0 ? 0 : 2)
                    .padding(.trailing, right == 0 ? 0 : 2)
            }
        }
        .contentShape(Rectangle())
    }
}
