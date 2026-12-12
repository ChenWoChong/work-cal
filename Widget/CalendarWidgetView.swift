import SwiftUI
import WidgetKit

struct WidgetDay: TimelineEntry {
    let date: Date
    let lunar: Lunar
    let holiday: Holiday?
    let summary: String
    let detail: String

    init(date: Date) {
        let today = Calendar.china.startOfDay(for: date)
        self.date = today
        lunar = Lunar(today)
        holiday = today.upcoming
        if let vacation = holiday {
            if today >= vacation.start {
                summary = "\(vacation.name)第 \(vacation.start.days(to: today) + 1) 天"
            } else {
                summary = "距\(vacation.name) \(today.days(to: vacation.start)) 天"
            }
        } else {
            summary = "假期待更新"
        }
        if today.shift != nil {
            detail = "今天补班"
        } else if today.adding(1).shift != nil {
            detail = "明天补班"
        } else if let vacation = holiday {
            if today >= vacation.start {
                detail = today == vacation.end ? "假期最后一天" : "含今天还休 \(today.days(to: vacation.end) + 1) 天"
            } else {
                let workdays = vacation.workdays(after: today)
                detail = workdays > 0 ? "还需上班 \(workdays) 天" : "连休 \(vacation.length) 天"
            }
        } else {
            detail = lunar.festival ?? today.term ?? lunar.month + lunar.day
        }
    }

    var week: [Date] { (0..<7).map { date.adding($0 - date.column) } }

    static func timeline(from date: Date) -> Timeline<WidgetDay> {
        let start = Calendar.china.startOfDay(for: date)
        let entries = (0..<8).map { WidgetDay(date: start.adding($0)) }
        return Timeline(entries: entries, policy: .after(start.adding(7)))
    }
}

struct CalendarWidgetView: View {
    let entry: WidgetDay
    let family: WidgetFamily
    let fullColor: Bool
    private let red = Color(red: 1, green: 0.26, blue: 0.28)
    private var accent: Color { fullColor ? red : .primary }
    private var date: Date { entry.date }
    private var small: Bool { family == .systemSmall }
    private var large: Bool { family == .systemLarge }

    var body: some View {
        GeometryReader { geometry in
            let size = geometry.size
            let headerHeight = small ? size.height * 0.33 : min(54, size.height * 0.24)
            VStack(spacing: 0) {
                header.frame(height: headerHeight)
                if small {
                    dayCard
                } else {
                    let footerHeight: CGFloat = large ? 34 : 29
                    calendar(height: size.height - headerHeight - footerHeight)
                    footer.frame(height: footerHeight)
                }
            }
            .frame(width: size.width, height: size.height)
        }
        .lineLimit(1)
        .minimumScaleFactor(0.75)
    }

    private var header: some View {
        let cycle = String(entry.lunar.year.prefix(3))
        return Group {
            if small {
                VStack(spacing: 1) {
                    Text(String(date.year)).font(.system(size: 21, weight: .bold, design: .rounded))
                    Text("\(cycle) \(entry.lunar.month)\(entry.lunar.day)").font(.system(size: 11, weight: .medium))
                }
            } else {
                HStack {
                    Text("\(cycle) \(entry.lunar.month)\(entry.lunar.day)").font(.system(size: 16, weight: .semibold))
                    Spacer()
                    HStack(alignment: .firstTextBaseline, spacing: 5) {
                        Text(String(date.year)).font(.system(size: 17, weight: .semibold)).opacity(0.7)
                        Text("\(date.month)月").font(.system(size: 25, weight: .bold, design: .rounded))
                    }
                }.padding(.horizontal, 18)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .foregroundStyle(fullColor ? Color.white : .primary)
        .background(fullColor ? red : .primary.opacity(0.1))
        .widgetAccentable()
    }

    private var dayCard: some View {
        HStack(spacing: 7) {
            VStack(spacing: 0) {
                Text("\(date.number)").font(.system(size: 45, weight: .bold, design: .rounded))
                Text("\(date.month)月 \(date.weekday)").font(.system(size: 11, weight: .medium))
            }
            .frame(maxWidth: .infinity)
            Divider().frame(height: 55)
            VStack(alignment: .leading, spacing: 7) {
                if let holiday = entry.holiday {
                    let active = date >= holiday.start
                    Text(holiday.name).font(.system(size: 13, weight: .bold)).foregroundStyle(accent)
                    Text(active ? "假期第 \(holiday.start.days(to: date)+1) 天" : "还有 \(date.days(to: holiday.start)) 天")
                        .font(.system(size: 12, weight: .semibold))
                } else {
                    Text(entry.summary).font(.caption)
                }
                Text(entry.detail).font(.system(size: 10)).foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }.padding(.horizontal, 10).frame(maxHeight: .infinity)
    }

    private func calendar(height: CGFloat) -> some View {
        let days = large ? date.grid(firstDay: 0) : entry.week
        let rows = days.count / 7
        let cellHeight = (height - 22) / CGFloat(rows)
        return VStack(spacing: 0) {
            HStack(spacing: 0) {
                ForEach(Array("一二三四五六日"), id: \.self) { label in
                    Text(String(label)).font(.system(size: 11, weight: .semibold))
                        .foregroundStyle("六日".contains(label) ? accent : .primary)
                        .frame(maxWidth: .infinity)
                }
            }.frame(height: 22)
            ForEach(0..<rows, id: \.self) { row in
                HStack(spacing: 0) {
                    ForEach(0..<7, id: \.self) { column in
                        cell(days[row * 7 + column], height: cellHeight)
                    }
                }.frame(height: cellHeight)
            }
        }
        .padding(.horizontal, 10).frame(height: height)
    }

    private func cell(_ day: Date, height: CGFloat) -> some View {
        let current = day == date
        let lunar = Lunar(day)
        let badge = day.shift != nil ? "班" : day.holiday != nil ? "休" : ""
        let compact = height < 39
        let label = lunar.festival ?? day.term ?? lunar.short
        return VStack(spacing: 1) {
            Text("\(day.number)")
                .font(.system(size: compact ? 15 : 19, weight: current ? .bold : .medium, design: .rounded))
            Text(label).font(.system(size: compact ? 9 : 10))
                .foregroundStyle(lunar.festival != nil ? accent : .secondary)
        }
        .frame(maxWidth: .infinity).frame(height: min(52, height - 2))
        .overlay {
            if current {
                RoundedRectangle(cornerRadius: 7).strokeBorder(accent, lineWidth: 1.8).widgetAccentable()
            }
        }
        .overlay(alignment: .topTrailing) {
            if !badge.isEmpty {
                Text(badge).font(.system(size: 8, weight: .bold))
                    .foregroundStyle(fullColor ? Color.white : .primary)
                    .frame(width: 11, height: 11)
                    .background(fullColor ? (badge == "休" ? red : .blue) : .secondary.opacity(0.25), in: Circle())
            }
        }
        .opacity(large && day.month != date.month && badge.isEmpty ? 0.4 : 1)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(current ? "今天" : "")\(day.short) \(day.weekday) \(lunar.month)\(lunar.day) \(day.status)")
    }

    private var footer: some View {
        HStack(spacing: 6) {
            Image(systemName: "clock")
            Text(entry.summary).foregroundStyle(accent).bold().widgetAccentable()
            Spacer(minLength: 4)
            Image(systemName: "calendar.badge.clock").foregroundStyle(accent)
            Text(entry.detail)
        }
        .font(.system(size: 12, weight: .medium))
        .padding(.horizontal, 17)
        .padding(.bottom, 4)
    }
}
