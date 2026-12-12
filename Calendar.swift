import Foundation

extension Calendar {
    static func beijing(_ id: Identifier) -> Calendar {
        var calendar = Calendar(identifier: id)
        calendar.timeZone = TimeZone(identifier: "Asia/Shanghai")!
        return calendar
    }
    static let china = beijing(.gregorian)
    static let lunar = beijing(.chinese)
    static let weeks = beijing(.iso8601)
}

extension Date {
    static var today: Date { Calendar.china.startOfDay(for: Date()) }
    static func day(_ year: Int, _ monthDay: Int) -> Date {
        Calendar.china.date(from: DateComponents(year: year, month: monthDay / 100, day: monthDay % 100))!
    }

    func adding(_ days: Int) -> Date { Calendar.china.date(byAdding: .day, value: days, to: self)! }
    func days(to date: Date) -> Int { Calendar.china.dateComponents([.day], from: self, to: date).day! }
    var year: Int { Calendar.china.component(.year, from: self) }
    var month: Int { Calendar.china.component(.month, from: self) }
    var number: Int { Calendar.china.component(.day, from: self) }
    var week: Int { Calendar.weeks.component(.weekOfYear, from: self) }
    var column: Int { (Calendar.china.component(.weekday, from: self) + 5) % 7 }
    var weekday: String { "周" + String(Array("一二三四五六日")[column]) }
    var short: String { "\(month)月\(number)日" }
    var first: Date { adding(1 - number) }
    func grid(firstDay: Int) -> [Date] {
        let start = first
        let offset = (start.column + 7 - firstDay) % 7
        let count = Calendar.china.range(of: .day, in: .month, for: start)!.count
        return (0..<((offset + count + 6) / 7 * 7)).map { start.adding($0 - offset) }
    }

    var holiday: Holiday? { Holiday.all.first { ($0.start...$0.end).contains(self) } }
    var shift: Holiday? { Holiday.all.first { $0.shifts.contains(self) } }
    var upcoming: Holiday? {
        guard Holiday.sources[year] != nil else { return nil }
        return Holiday.all.first { $0.end >= self }
    }
    var isWorkday: Bool { shift != nil || (column < 5 && holiday == nil) }
    var status: String {
        if let shift { return "\(shift.name)补班" }
        if let holiday { return "\(holiday.name)假期 · 第 \(holiday.start.days(to: self) + 1)/\(holiday.length) 天" }
        if Holiday.sources[year] == nil { return "暂无该年调休数据" }
        return isWorkday ? "工作日" : "周末休息"
    }

    var term: String? {
        let dates = [
            2026: [5,20,4,18,5,20,5,20,5,21,5,21,7,23,7,23,7,23,8,23,7,22,7,22],
            2027: [5,20,4,19,6,21,5,20,6,21,6,21,7,23,8,23,8,23,8,23,7,22,7,22]
        ]
        let index = (month - 1) * 2 + (number > 15 ? 1 : 0)
        guard dates[year]?[index] == number else { return nil }
        return ["小寒","大寒","立春","雨水","惊蛰","春分","清明","谷雨","立夏","小满","芒种","夏至",
                "小暑","大暑","立秋","处暑","白露","秋分","寒露","霜降","立冬","小雪","大雪","冬至"][index]
    }
}

struct Lunar {
    let year: String
    let month: String
    let day: String
    let festival: String?
    var short: String { day == "初一" ? month : day }

    init(_ date: Date) {
        let parts = Calendar.lunar.dateComponents([.year, .month, .day, .isLeapMonth], from: date)
        let cycle = parts.year! - 1
        let leap = parts.isLeapMonth == true
        year = "\(Array("甲乙丙丁戊己庚辛壬癸")[cycle % 10])\(Array("子丑寅卯辰巳午未申酉戌亥")[cycle % 12])年 · \(Array("鼠牛虎兔龙蛇马羊猴鸡狗猪")[cycle % 12])年"
        month = (leap ? "闰" : "") + String(Array("正二三四五六七八九十冬腊")[parts.month! - 1]) + "月"
        day = ["初一","初二","初三","初四","初五","初六","初七","初八","初九","初十",
               "十一","十二","十三","十四","十五","十六","十七","十八","十九","二十",
               "廿一","廿二","廿三","廿四","廿五","廿六","廿七","廿八","廿九","三十"][parts.day! - 1]
        let festivals = [101:"春节",115:"元宵",202:"龙抬头",505:"端午",707:"七夕",715:"中元",815:"中秋",909:"重阳",1208:"腊八"]
        if parts.month == 12 && Calendar.lunar.component(.month, from: date.adding(1)) == 1 {
            festival = "除夕"
        } else {
            festival = (leap ? nil : festivals[parts.month! * 100 + parts.day!])
                ?? [101:"元旦",501:"劳动节",1001:"国庆"][date.month * 100 + date.number]
        }
    }
}
