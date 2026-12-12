import AppKit

enum MenuIcon {
    static let names = ["线框", "实心", "蓝色翻页", "绿色挂历", "日历", "紫色日历"]

    static func image(_ index: Int, day: Int) -> NSImage {
        let image = NSImage(size: NSSize(width: 22, height: 22), flipped: false) { bounds in
            let outline = NSBezierPath(roundedRect: bounds.insetBy(dx: 0.75, dy: 0.75), xRadius: 2, yRadius: 2)
            outline.lineWidth = 1.5
            var ink = NSColor.black
            var center: CGFloat = 11
            switch index {
            case 0:
                ink.setStroke()
                outline.stroke()
            case 1:
                ink.setFill()
                NSBezierPath(roundedRect: bounds, xRadius: 2, yRadius: 2).fill()
            case 2:
                NSColor.systemBlue.setFill()
                NSBezierPath(roundedRect: bounds.insetBy(dx: 1.5, dy: 1.5), xRadius: 2, yRadius: 2).fill()
                let sheet = NSBezierPath()
                sheet.move(to: NSPoint(x: 0, y: 19))
                sheet.line(to: NSPoint(x: 22, y: 19))
                sheet.line(to: NSPoint(x: 19, y: 3))
                sheet.line(to: NSPoint(x: 3, y: 3))
                sheet.close()
                NSColor(srgbRed: 0.13, green: 0.61, blue: 0.96, alpha: 1).setFill()
                sheet.fill()
                ink = .white
            case 3:
                NSColor(srgbRed: 0.04, green: 0.65, blue: 0.38, alpha: 1).setFill()
                NSBezierPath(roundedRect: bounds.insetBy(dx: 1, dy: 1), xRadius: 2, yRadius: 2).fill()
                NSColor.systemOrange.setFill()
                NSRect(x: 1, y: 17, width: 20, height: 2.5).fill()
                NSColor.white.setFill()
                for position in [5, 16] {
                    NSBezierPath(roundedRect: NSRect(x: position, y: 17, width: 2, height: 5), xRadius: 1, yRadius: 1).fill()
                }
                ink = .white
                center = 9
            default:
                let calendar = NSBezierPath(roundedRect: NSRect(x: 0.75, y: 0.75, width: 20.5, height: 18.75),
                                            xRadius: 3, yRadius: 3)
                calendar.lineWidth = 1.5
                calendar.lineCapStyle = .round
                for position in [6.0, 16.0] {
                    calendar.move(to: NSPoint(x: position, y: 18))
                    calendar.line(to: NSPoint(x: position, y: 21.25))
                }
                calendar.move(to: NSPoint(x: 1, y: 15.5))
                calendar.line(to: NSPoint(x: 21, y: 15.5))
                if index == 5 {
                    ink = .systemPurple
                    NSColor.systemIndigo.setStroke()
                } else {
                    ink.setStroke()
                }
                calendar.stroke()
                if index == 5 {
                    NSColor.systemOrange.setFill()
                    NSBezierPath(ovalIn: NSRect(x: 17, y: 0, width: 5, height: 5)).fill()
                }
                center = 8.5
            }
            let font = NSFont.monospacedDigitSystemFont(ofSize: index >= 4 ? 11.5 : 12, weight: .bold)
            let number = NSAttributedString(string: String(day), attributes: [.font: font, .foregroundColor: ink])
            let origin = NSPoint(x: (bounds.width - number.size().width) / 2,
                                 y: center - font.capHeight / 2 - (number.size().height - font.ascender))
            NSGraphicsContext.saveGraphicsState()
            if index == 1 { NSGraphicsContext.current?.cgContext.setBlendMode(.destinationOut) }
            number.draw(at: origin)
            NSGraphicsContext.restoreGraphicsState()
            return true
        }
        image.isTemplate = index == 0 || index == 1 || index == 4
        image.accessibilityDescription = "\(day)日"
        return image
    }
}
