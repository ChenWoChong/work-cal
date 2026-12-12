import SwiftUI

struct HolidayFeed: Decodable {
    struct Entry: Decodable {
        let name: String
        let date: String
        let isOffDay: Bool
    }
    let year: Int
    let papers: [String]
    let days: [Entry]

    func validated(for expected: Int) throws -> (String, [Holiday]) {
        let invalid = URLError(.cannotParseResponse)
        guard year == expected, let source = papers.first(where: {
            guard let url = URL(string: $0), let host = url.host else { return false }
            return url.scheme == "https" && (host == "gov.cn" || host.hasSuffix(".gov.cn"))
        }), (20...60).contains(days.count) else { throw invalid }
        var dates = Set<Date>()
        var off: [String: [Int]] = [:]
        var work: [String: [Int]] = [:]
        for day in days {
            let parts = day.date.split(separator: "-").compactMap { Int($0) }
            guard parts.count == 3, parts[0] == year, (1...12).contains(parts[1]),
                  (1...31).contains(parts[2]), (1...12).contains(day.name.count) else { throw invalid }
            let key = parts[1] * 100 + parts[2]
            let date = Date.day(year, key)
            guard date.month == parts[1], date.number == parts[2], dates.insert(date).inserted else { throw invalid }
            if day.isOffDay { off[day.name, default: []].append(key) }
            else { work[day.name, default: []].append(key) }
        }
        guard Set(work.keys).isSubset(of: Set(off.keys)), ["元旦","春节","清明","劳动","端午","中秋","国庆"].allSatisfy({ name in
            off.keys.contains { $0.contains(name) }
        }) else { throw invalid }
        let holidays = try off.map { name, dates in
            let holiday = Holiday(year, name, dates.min()!, dates.max()!, work[name]?.sorted() ?? [])
            guard holiday.length == dates.count else { throw invalid }
            return holiday
        }
        return (source, holidays)
    }
}

@MainActor
final class HolidayUpdates: ObservableObject {
    @Published private var message = ""
    @Published private var busy = false
    var onUpdate: (() -> Void)?
    private let defaults = UserDefaults.standard
    private let key = "lastHolidayCheck"
    private var lastCheck: Date? { defaults.object(forKey: key) as? Date }

    init() {
        var year = 2028
        while let data = defaults.data(forKey: "holidays.\(year)") {
            do { try install(data, year: year) } catch { break }
            year += 1
        }
    }

    private func install(_ data: Data, year: Int) throws {
        let feed = try JSONDecoder().decode(HolidayFeed.self, from: data)
        let (source, holidays) = try feed.validated(for: year)
        Holiday.sources[year] = source
        Holiday.all.removeAll { $0.start.year == year }
        Holiday.all.append(contentsOf: holidays)
        Holiday.all.sort { $0.start < $1.start }
    }

    func checkIfNeeded() {
        if lastCheck.map({ Date().timeIntervalSince($0) < 86400 * 7 }) != true { check() }
    }

    func check() {
        guard !busy else { return }
        busy = true
        Task {
            defer { busy = false }
            do {
                let year = max(2028, Holiday.sources.keys.max()! + 1)
                let url = URL(string: "https://raw.githubusercontent.com/NateScarlet/holiday-cn/master/\(year).json")!
                let (data, response) = try await URLSession.shared.data(for: URLRequest(url: url, timeoutInterval: 15))
                switch (response as? HTTPURLResponse)?.statusCode {
                case 404: message = "\(year) 年数据暂不可用，保留现有安排。"
                case 200:
                    guard data.count <= 128_000 else { throw URLError(.dataLengthExceedsMaximum) }
                    try install(data, year: year)
                    defaults.set(data, forKey: "holidays.\(year)")
                    message = "已添加 \(year) 年放假安排"
                    onUpdate?()
                default: throw URLError(.badServerResponse)
                }
                defaults.set(Date(), forKey: key)
            } catch { message = "检查失败，保留现有安排。\(error.localizedDescription)" }
        }
    }

    @ViewBuilder func form(_ automatic: Binding<Bool>) -> some View {
        Section("中国大陆 · 放假与调休") {
            ForEach(Holiday.sources.keys.sorted(), id: \.self) { year in
                Link("\(String(year)) 年放假通知 ↗", destination: URL(string: Holiday.sources[year]!)!)
            }
            Text("内置 2026、2027 年假期和节气，农历由系统计算。").foregroundStyle(.secondary)
        }
        Section("补充后续年份") {
            Toggle("每周自动检查", isOn: automatic)
            Text("通过 GitHub 的 NateScarlet/holiday-cn 社区数据检查下一年度安排。仅添加附有政府网站来源且格式完整的年份，不覆盖内置数据。节气不随此数据更新。")
                .foregroundStyle(.secondary)
            HStack {
                Button(busy ? "正在检查…" : "检查更新", action: check).disabled(busy)
                if let lastCheck { Text("上次检查 \(lastCheck.formatted())").font(.caption).foregroundStyle(.secondary) }
            }
            if !message.isEmpty { Text(message) }
        }
    }
}
