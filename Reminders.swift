import SwiftUI
import UserNotifications

struct AlertOptions: Codable, Equatable {
    var enabled = false
    var start = true
    var end = true
    var shift = true
    var hour = 20
    var minute = 0

    func schedule(_ holidays: [Holiday], after now: Date) -> [AlertDay] {
        guard enabled else { return [] }
        var messages: [Date: [String]] = [:]
        for holiday in holidays {
            if start {
                messages[holiday.start.adding(-1), default: []].append("明天开始\(holiday.name)假期，放假 \(holiday.length) 天。")
            }
            if end {
                messages[holiday.end, default: []].append("今天是\(holiday.name)假期最后一天。")
            }
            if shift {
                for date in holiday.shifts {
                    messages[date.adding(-1), default: []].append("明天\(date.short)（\(date.weekday)）需要补班。")
                }
            }
        }
        return messages.keys.sorted().compactMap { day in
            guard let date = Calendar.china.date(bySettingHour: hour, minute: minute, second: 0, of: day),
                  date > now else { return nil }
            return AlertDay(date: date, body: messages[day]!.joined())
        }
    }
}

struct AlertDay {
    let date: Date
    let body: String
    var request: UNNotificationRequest {
        var components = Calendar.china.dateComponents([.year, .month, .day, .hour, .minute], from: date)
        components.timeZone = Calendar.china.timeZone
        let content = UNMutableNotificationContent()
        content.title = body.contains("补班") ? "明天补班" : "假期提醒"
        content.body = body
        content.sound = .default
        return UNNotificationRequest(identifier: "workcal.\(date.year).\(date.month).\(date.number)",
            content: content, trigger: UNCalendarNotificationTrigger(dateMatching: components, repeats: false))
    }
}

@MainActor
final class Reminders: ObservableObject {
    @Published private var status = UNAuthorizationStatus.notDetermined
    @Published private var result = ""
    private var scheduling: Task<Void, Never>?
    private var configured = false

    func refreshPermission() {
        Task { status = await UNUserNotificationCenter.current().notificationSettings().authorizationStatus }
    }

    func apply(_ options: AlertOptions) {
        guard configured || options.enabled else { return }
        configured = true
        scheduling?.cancel()
        scheduling = Task {
            let center = UNUserNotificationCenter.current()
            do {
                if options.enabled {
                    let allowed = try await center.requestAuthorization(options: [.alert, .sound])
                    status = await center.notificationSettings().authorizationStatus
                    guard allowed else { return }
                }
                let pending = await center.pendingNotificationRequests()
                try Task.checkCancellation()
                center.removePendingNotificationRequests(withIdentifiers: pending.map(\.identifier).filter { $0.hasPrefix("workcal.") })
                let days = options.schedule(Holiday.all, after: Date())
                for day in days.prefix(60) {
                    try Task.checkCancellation()
                    try await center.add(day.request)
                }
                result = options.enabled ? "已安排 \(min(60, days.count)) 条提醒" : ""
            } catch is CancellationError {
                return
            } catch { result = error.localizedDescription }
        }
    }

    private func test() {
        Task {
            let content = UNMutableNotificationContent()
            content.title = "WorkCal 测试通知"
            content.body = "假期与补班提醒已就绪。"
            content.sound = .default
            do {
                try await UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: "sample",
                    content: content, trigger: UNTimeIntervalNotificationTrigger(timeInterval: 3, repeats: false)))
                result = "将在 3 秒后发送测试通知"
            } catch { result = error.localizedDescription }
        }
    }

    @ViewBuilder func form(_ options: Binding<AlertOptions>) -> some View {
        Section("系统通知") {
            Toggle("开启假期和补班提醒", isOn: options.enabled)
            if status == .denied {
                Text("系统通知已关闭，请在系统设置中允许 WorkCal 发送通知。").foregroundStyle(.orange)
                Button("打开通知设置") {
                    NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.Notifications-Settings.extension")!)
                }
            } else {
                Text("开启后才会申请权限。仅按已收录的放假安排发送，同一天的消息会合并。").foregroundStyle(.secondary)
            }
        }
        Section("提醒时机") {
            Toggle("放假前一天", isOn: options.start)
            Toggle("假期最后一天", isOn: options.end)
            Toggle("补班前一天", isOn: options.shift)
            HStack {
                Text("提醒时间（北京时间）")
                Spacer()
                Picker("时", selection: options.hour) {
                    ForEach(0..<24, id: \.self) { Text(String(format: "%02d", $0)).tag($0) }
                }.labelsHidden().frame(width: 72)
                Text(":")
                Picker("分", selection: options.minute) {
                    ForEach(0..<60, id: \.self) { Text(String(format: "%02d", $0)).tag($0) }
                }.labelsHidden().frame(width: 72)
            }
            HStack {
                Button("发送测试通知", action: test).disabled(status != .authorized)
                Text(result).foregroundStyle(.secondary)
            }
        }.disabled(!options.wrappedValue.enabled)
    }
}
