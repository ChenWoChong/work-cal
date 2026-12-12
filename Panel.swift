import SwiftUI

struct CalendarPanel: View {
    let today: Date
    let options: Options
    let maxHeight: CGFloat
    let settings: () -> Void
    let pin: (Bool) -> Void
    @LocalState private var selected: Date
    let holidays: (@escaping (Date) -> Void) -> Void
    let resize: () -> Void
    @LocalState private var pinned = false
    @LocalState private var hovered: Date?

    init(today: Date, options: Options, maxHeight: CGFloat = 900,
         settings: @escaping () -> Void = {}, holidays: @escaping (@escaping (Date) -> Void) -> Void = { _ in },
         resize: @escaping () -> Void = {}, pin: @escaping (Bool) -> Void = { _ in }) {
        self.today = today
        self.options = options
        self.maxHeight = maxHeight
        self.settings = settings
        self.pin = pin
        self.holidays = holidays
        self.resize = resize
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
        .onChange(of: selected) { _, _ in resize() }
    }

    private func showHolidays() {
        holidays { selected = $0 }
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
            Text(message).foregroundColor(shifts.isEmpty ? .secondary : .orange)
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
                    }.foregroundStyle(.red)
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
            Button("今天") { selected = today }.font(.callout).keyboardShortcut("t", modifiers: [])
            Button { move(1) } label: { Image(systemName: "chevron.right.circle.fill") }.help("下个月").keyboardShortcut(.rightArrow, modifiers: [])
        }.font(.title3).frame(height: 42)
    }

    private func move(_ step: Int) {
        if let month = Calendar.china.date(byAdding: .month, value: step, to: selected) {
            selected = month
        }
    }

    private var monthGrid: some View {
        let dates = selected.grid(firstDay: options.startDay)
        return VStack(spacing: 0) {
            HStack(spacing: 0) {
                ForEach(options.weekdays, id: \.self) { title in
                    Text(String(title)).font(.caption.weight(.medium))
                        .foregroundColor("六日".contains(title) ? .red : .secondary)
                        .frame(width: options.cellWidth, height: 22)
                }
            }
            ForEach(0..<(dates.count / 7), id: \.self) { row in
                HStack(spacing: 0) {
                    ForEach(0..<7, id: \.self) { column in
                        let index = row * 7 + column
                        let date = dates[index]
                        if options.adjacent || date.month == selected.month {
                            cell(date)
                        } else {
                            Color.clear.frame(width: options.cellWidth, height: options.density.height)
                        }
                    }
                }
            }
        }
    }

    private func cell(_ date: Date) -> some View {
        let lunar = Lunar(date)
        let current = date == today
        let off = date.holiday != nil
        let shift = date.shift != nil
        let festival = options.festivals ? lunar.festival : nil
        let term = options.terms ? date.term : nil
        let subtitle = festival ?? term ?? (options.lunar ? lunar.short : nil)
        let tag: Color? = off ? .red : shift ? .blue : nil
        let shade: Color = tag ?? (festival != nil ? .red : term != nil ? .teal : .secondary)
        let size = options.fontSize + CGFloat(options.fontOffset)
        let shape = RoundedRectangle(cornerRadius: 9)
        return Button { selected = date } label: {
            VStack(spacing: 1) {
                Text("\(date.number)").font(.system(size: size, weight: .medium, design: .rounded))
                if options.lunar || options.festivals || options.terms {
                    Text(subtitle ?? " ").lineLimit(1).minimumScaleFactor(0.8)
                        .font(.system(size: min(13, size * 0.68))).foregroundColor(current ? .white : shade)
                }
            }
            .frame(width: options.cellWidth - 2, height: options.density.height - 2)
            .foregroundColor(current ? .white : tag ?? .primary)
            .background(shape.fill(current ? options.tint.color : hovered == date ? .primary.opacity(0.08) : (tag ?? .clear).opacity(0.12)))
            .overlay(shape.stroke(date == selected && !current ? options.tint.color : .clear))
            .overlay(alignment: .topTrailing) {
                if options.badges && (off || shift) {
                    Text(shift ? "班" : "休").font(.system(size: options.density == .compact ? 8 : 9, weight: .bold))
                        .foregroundStyle(.white).padding(1)
                        .background(shift ? Color.blue : .red, in: RoundedRectangle(cornerRadius: 3))
                }
            }
            .opacity(date.month == selected.month || current ? 1 : 0.55)
            .frame(width: options.cellWidth, height: options.density.height)
            .contentShape(Rectangle())
        }
        .onHover { inside in hovered = inside ? date : nil }
        .help("\(date.short) \(date.weekday) · \(lunar.month)\(lunar.day) · \(date.status)")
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
                if let reminder { Text(reminder).foregroundStyle(.orange).bold() }
            }.font(.caption).foregroundStyle(.secondary)
        }.frame(height: 83)
    }
}
