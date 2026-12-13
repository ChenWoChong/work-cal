import SwiftUI

// Keep the blur, but limit how much the wallpaper changes text contrast.
struct PanelBackground: View {
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorSchemeContrast) private var contrast

    var body: some View {
        let dark = scheme == .dark
        let opaque = reduceTransparency || contrast == .increased
        Color(white: dark ? 0.13 : 0.98)
            .opacity(opaque ? 1 : (dark ? 0.82 : 0.76))
    }
}

private final class PanelGlass: NSVisualEffectView {
    static let radius: CGFloat = 13

    override func layout() {
        super.layout()
        guard !bounds.isEmpty, maskImage?.size != bounds.size else { return }

        // A layer corner radius alone doesn't mask the behind-window blur or its shadow.
        let radius = Self.radius
        maskImage = NSImage(size: bounds.size, flipped: false) { rect in
            NSColor.black.setFill()
            NSBezierPath(roundedRect: rect, xRadius: radius, yRadius: radius).fill()
            return true
        }
        window?.invalidateShadow()
    }
}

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
        let view = NSHostingView(rootView: root.background(PanelBackground())
            .clipShape(RoundedRectangle(cornerRadius: PanelGlass.radius, style: .circular)))
        view.sizingOptions = [.intrinsicContentSize]
        let glass = PanelGlass()
        glass.material = .popover
        glass.blendingMode = .behindWindow
        glass.state = .active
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
        let top = min(anchor.minY, screen.maxY)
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
    @Environment(\.colorScheme) private var scheme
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
                                Text(holiday.name).bold().foregroundStyle(DayMark.rest.text(in: scheme))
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
                    .background(hovered == holiday.id ? Color.primary.opacity(0.05) : Color.clear)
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
