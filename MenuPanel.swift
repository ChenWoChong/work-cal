import SwiftUI

final class MenuPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    var escape: (() -> Void)?

    init() {
        super.init(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        isOpaque = false
        backgroundColor = .clear
        hasShadow = true
        level = .popUpMenu
        hidesOnDeactivate = false
        isReleasedWhenClosed = false
        collectionBehavior = [.moveToActiveSpace, .fullScreenAuxiliary]
        animationBehavior = .none
    }

    override func cancelOperation(_ sender: Any?) { escape?() }

    func install<Content: View>(_ root: Content) {
        let view = NSHostingView(rootView: root)
        view.sizingOptions = [.intrinsicContentSize]
        let glass = NSVisualEffectView()
        glass.material = .popover
        glass.blendingMode = .behindWindow
        glass.state = .active
        glass.wantsLayer = true
        glass.layer?.cornerRadius = 13
        glass.layer?.masksToBounds = true
        glass.layer?.borderWidth = 0.7
        glass.layer?.borderColor = NSColor.white.withAlphaComponent(0.17).cgColor
        contentView = glass
        glass.addSubview(view)
        view.frame = glass.bounds
        view.autoresizingMask = [.width, .height]
    }

    var idealSize: NSSize {
        let size = contentView?.subviews.last?.intrinsicContentSize ?? .zero
        return NSSize(width: ceil(size.width), height: ceil(size.height))
    }

    static func frames(anchor: NSRect, screen: NSRect, main: NSSize, side: NSSize?) -> (NSRect, NSRect?) {
        let top = min(anchor.minY, screen.maxY) - 1
        let center = (anchor.midX - main.width / 2).rounded()
        var frame = NSRect(x: min(max(screen.minX, center), screen.maxX - main.width),
                           y: top - main.height, width: main.width, height: main.height)
        guard let side else { return (frame, nil) }
        let left = frame.minX - screen.minX
        let right = screen.maxX - frame.maxX
        let placeLeft = left >= side.width || (right < side.width && left >= right)
        if placeLeft { frame.origin.x = max(frame.minX, screen.minX + side.width) }
        else { frame.origin.x = min(frame.minX, screen.maxX - main.width - side.width) }
        let other = NSRect(x: placeLeft ? frame.minX - side.width : frame.maxX,
                           y: top - side.height, width: side.width, height: side.height)
        return (frame, other)
    }
}

struct FutureHolidays: View {
    let today: Date
    let includeNext: Bool
    let select: (Date) -> Void
    @LocalState private var hovered: Date?
    private let colors = [0xB496FF, 0xFFA59C, 0x6CE6AC, 0xF5A5DC, 0xFF9FAB, 0xB496FF]

    var holidays: [Holiday] {
        Array(Holiday.all.filter { $0.start > today && (includeNext || $0.id != today.upcoming?.id) }.prefix(6))
    }

    var body: some View {
        let entries = holidays
        VStack(spacing: 0) {
            if entries.isEmpty {
                Text("暂无更多已公布的假期").foregroundStyle(.secondary).padding()
            }
            ForEach(Array(entries.enumerated()), id: \.element.id) { index, holiday in
                let days = today.days(to: holiday.start)
                let rgb = colors[index]
                let color = Color(red: Double(rgb >> 16) / 255, green: Double((rgb >> 8) & 255) / 255, blue: Double(rgb & 255) / 255)
                Button { select(holiday.start) } label: {
                    HStack(spacing: 13) {
                        Text("\(days)").font(.system(size: 18, weight: .bold, design: .rounded))
                            .foregroundStyle(.black).frame(width: 40, height: 40)
                            .background(color, in: RoundedRectangle(cornerRadius: 10))
                        VStack(alignment: .leading, spacing: 5) {
                            HStack(spacing: 4) {
                                Text("还有 \(days) 天到").fontWeight(.medium)
                                Text(holiday.name).bold().foregroundStyle(.red)
                            }.font(.system(size: 14))
                            HStack {
                                Text(String(format: "%04d-%02d-%02d", holiday.start.year, holiday.start.month, holiday.start.number))
                                    .foregroundStyle(.secondary)
                                Spacer()
                                Text("放假 \(holiday.length) 天").bold()
                            }.font(.system(size: 12))
                        }
                    }
                    .padding(.horizontal, 10).frame(height: 60)
                    .background(hovered == holiday.id ? Color.primary.opacity(0.08) : Color.clear)
                    .contentShape(Rectangle())
                }
                .onHover { hovered = $0 ? holiday.id : nil }
                .help("\(holiday.range) · \(holiday.shiftText)")
            }
        }
        .buttonStyle(.plain)
        .padding(.vertical, 5)
        .frame(width: 276)
    }
}
