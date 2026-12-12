import Foundation

struct Holiday: Identifiable {
    let name: String
    let start: Date
    let end: Date
    let shifts: [Date]
    var id: Date { start }
    var length: Int { start.days(to: end) + 1 }
    var range: String { length == 1 ? start.short : "\(start.short) – \(end.short)" }
    var shiftText: String {
        shifts.isEmpty ? "无需补班" : shifts.map(\.short).joined(separator: "、") + " 补班"
    }

    init(_ year: Int, _ name: String, _ first: Int, _ last: Int, _ shifts: [Int] = []) {
        self.name = name
        start = .day(year, first)
        end = .day(year, last)
        self.shifts = shifts.map { .day(year, $0) }
    }

    func workdays(after today: Date) -> Int {
        var count = 0
        var date = today.adding(1)
        while date < start {
            if date.isWorkday { count += 1 }
            date = date.adding(1)
        }
        return count
    }

    func countdown(_ today: Date) -> String {
        if today > end { return "已结束" }
        if today >= start { return "第 \(start.days(to: today) + 1) 天" }
        return today.adding(1) == start ? "明天放假" : "还有 \(today.days(to: start)) 天"
    }

    static var sources = [
        2026: "https://www.beijing.gov.cn/cs/gncs/zcwj/202603/t20260327_4568275.html",
        2027: "https://chinajob.mohrss.gov.cn/h5/c/2026-11-09/635850.shtml"
    ]
    static var all = [
        Holiday(2026, "元旦", 101, 103, [104]),
        Holiday(2026, "春节", 215, 223, [214, 228]),
        Holiday(2026, "清明节", 404, 406),
        Holiday(2026, "劳动节", 501, 505, [509]),
        Holiday(2026, "端午节", 619, 621),
        Holiday(2026, "中秋节", 925, 927),
        Holiday(2026, "国庆节", 1001, 1007, [920, 1010]),
        Holiday(2027, "元旦", 101, 103),
        Holiday(2027, "春节", 205, 213, [131, 214]),
        Holiday(2027, "清明节", 403, 405),
        Holiday(2027, "劳动节", 501, 505, [508]),
        Holiday(2027, "端午节", 609, 609),
        Holiday(2027, "中秋节", 915, 915),
        Holiday(2027, "国庆节", 1001, 1007, [926, 1009])
    ]
}
