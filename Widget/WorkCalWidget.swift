import SwiftUI
import WidgetKit

struct CalendarProvider: TimelineProvider {
    func placeholder(in context: Context) -> WidgetDay { WidgetDay(date: .today) }

    func getSnapshot(in context: Context, completion: @escaping (WidgetDay) -> Void) {
        completion(WidgetDay(date: .today))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<WidgetDay>) -> Void) {
        completion(WidgetDay.timeline(from: .today))
    }
}

private struct WidgetContent: View {
    @Environment(\.widgetFamily) private var family
    @Environment(\.widgetRenderingMode) private var mode
    let entry: WidgetDay

    var body: some View {
        CalendarWidgetView(entry: entry, family: family, fullColor: mode == .fullColor)
            .containerBackground(for: .widget) { Color(nsColor: .windowBackgroundColor) }
            .widgetURL(URL(string: "workcal://calendar"))
    }
}

@main
struct WorkCalWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "WorkCalCalendar", provider: CalendarProvider()) { entry in
            WidgetContent(entry: entry)
        }
        .configurationDisplayName("WorkCal 日历")
        .description("查看农历、放假倒计时和调休安排。")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
        .contentMarginsDisabled()
    }
}
