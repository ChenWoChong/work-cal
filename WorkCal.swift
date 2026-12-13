import AppKit
import SwiftUI
import ServiceManagement

@main
@MainActor
final class WorkCal: NSObject, NSApplicationDelegate {
    private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    private let menuHighlight = CALayer()
    private var menuAppearance: NSKeyValueObservation?
    private let panel = MenuPanel()
    private let side = MenuPanel()
    private var pinned = false
    private var outsideMonitor: Any?
    private var localMonitor: Any?
    private var timer: Timer?
    private let prefs = Preferences()
    private let reminders = Reminders()
    private let updates = HolidayUpdates()
    private var settingsWindow: NSWindow?
    private var pendingCalendar = false
    private lazy var shortcut = Shortcut(id: 1) { [weak self] in self?.toggle() }
    private lazy var settingsShortcut = Shortcut(id: 2) { [weak self] in
        if self?.settingsWindow?.isVisible == true { self?.settingsWindow?.close() }
        else { self?.showSettings() }
    }

    static func main() {
        let application = NSApplication.shared
        let delegate = WorkCal()
        application.delegate = delegate
        application.setActivationPolicy(.accessory)
        withExtendedLifetime(delegate) { application.run() }
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        panel.escape = { [weak self] in self?.dismiss() }
        side.escape = panel.escape
        NotificationCenter.default.addObserver(self, selector: #selector(positionPanels),
            name: NSApplication.didChangeScreenParametersNotification, object: nil)
        if let statusWindow = item.button?.window {
            NotificationCenter.default.addObserver(self, selector: #selector(statusItemMoved),
                name: NSWindow.didMoveNotification, object: statusWindow)
        }
        item.button?.target = self
        item.button?.action = #selector(toggle)
        item.button?.sendAction(on: [.leftMouseUp, .rightMouseUp])
        item.button?.imageScaling = .scaleNone
        if let button = item.button { installHighlight(on: button) }
        NSWorkspace.shared.notificationCenter.addObserver(self, selector: #selector(refresh),
            name: NSWorkspace.didWakeNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(refresh),
            name: NSNotification.Name.NSSystemClockDidChange, object: nil)
        prefs.refreshMenu = { [weak self] in self?.refreshTitle() }
        prefs.changed = { [weak self] before, after in
            guard let self else { return }
            if before.shortcut != after.shortcut || before.settingsKey != after.settingsKey { self.registerShortcut() }
            if before.alerts != after.alerts { self.reminders.apply(after.alerts) }
            if !before.automatic && after.automatic { self.updates.check() }
            self.refreshTitle()
        }
        updates.onUpdate = { [weak self] in
            guard let self else { return }
            self.prefs.objectWillChange.send()
            self.reminders.apply(self.prefs.options.alerts)
            self.refreshTitle()
        }
        registerShortcut()
        reminders.apply(prefs.options.alerts)
        refresh()
        if pendingCalendar { openCalendar() }
    }

    func application(_ application: NSApplication, open urls: [URL]) {
        guard urls.contains(where: { $0.scheme == "workcal" && $0.host == "calendar" }) else { return }
        pendingCalendar = true
        if item.button?.action != nil { openCalendar() }
    }

    private func openCalendar() {
        guard let anchor = item.button?.window, anchor.frame.height > 0,
              anchor.frame.maxY > (anchor.screen?.visibleFrame.maxY ?? .infinity) else { return }
        pendingCalendar = false
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            if self.panel.isVisible { self.dismiss() }
            self.showCalendar()
        }
    }

    @objc private func statusItemMoved() {
        if pendingCalendar { openCalendar() }
        else if panel.isVisible { positionPanels() }
    }

    private func registerShortcut() {
        _ = settingsShortcut.register("")
        let menuOK = shortcut.register(prefs.options.shortcut)
        let settingsOK = settingsShortcut.register(prefs.options.settingsKey ?? "")
        prefs.shortcutError = menuOK && settingsOK ? "" : "快捷键已占用，请录制其他组合。"
    }

    @objc private func showSettings() {
        dismiss()
        if settingsWindow == nil {
            let root = SettingsView(prefs: prefs, reminders: reminders, updates: updates)
            let controller = NSHostingController(rootView: root)
            controller.sizingOptions = []
            let window = NSWindow(contentViewController: controller)
            window.title = "WorkCal 设置"
            window.styleMask = [.titled, .closable, .fullSizeContentView]
            window.titleVisibility = .hidden
            window.titlebarAppearsTransparent = true
            window.isMovableByWindowBackground = true
            window.isReleasedWhenClosed = false
            window.setFrame(NSRect(x: 0, y: 0, width: 800, height: 652), display: false)
            window.center()
            settingsWindow = window
        }
        NSApp.activate(ignoringOtherApps: true)
        settingsWindow?.makeKeyAndOrderFront(nil)
        reminders.refreshPermission()
    }

    private func installHighlight(on button: NSStatusBarButton) {
        // AppKit clears the pressed state on release. Keep the panel indicator independent.
        button.wantsLayer = true
        menuHighlight.isHidden = true
        menuHighlight.actions = ["hidden": NSNull(), "backgroundColor": NSNull()]
        menuHighlight.frame = button.bounds
        menuHighlight.cornerRadius = button.bounds.height / 2
        menuHighlight.autoresizingMask = [.layerWidthSizable, .layerHeightSizable]
        button.layer?.insertSublayer(menuHighlight, at: 0)
        menuAppearance = button.observe(\.effectiveAppearance, options: [.initial, .new]) { [weak self] button, _ in
            MainActor.assumeIsolated {
                button.effectiveAppearance.performAsCurrentDrawingAppearance {
                    self?.menuHighlight.backgroundColor = NSColor.labelColor.withAlphaComponent(0.18).cgColor
                }
            }
        }
    }

    private func refreshTitle() {
        let today = Date.today
        let options = prefs.options
        let button = item.button
        let title = options.title(today)
        button?.imagePosition = options.icon && title.isEmpty ? .imageOnly : .imageLeading
        button?.image = options.menuImage
        button?.title = (options.icon && !title.isEmpty ? " " : "") + title
        let lunar = Lunar(today)
        button?.toolTip = "\(today.short) \(today.weekday) · \(lunar.year) \(lunar.month)\(lunar.day)\n\(today.status) · \(MenuField.holiday.value(today))"
        if panel.isVisible { loadPanel() }
    }

    @objc private func refresh() {
        refreshTitle()
        if prefs.options.automatic { updates.checkIfNeeded() }
        timer?.invalidate()
        let midnight = Timer(fireAt: Date.today.adding(1), interval: 0, target: self,
                             selector: #selector(refresh), userInfo: nil, repeats: false)
        RunLoop.main.add(midnight, forMode: .common)
        timer = midnight
    }

    private func loadPanel() {
        hideSide()
        pinned = false
        let limit = (item.button?.window?.screen?.visibleFrame.height ?? 800) - 12
        panel.install(CalendarPanel(today: .today, options: prefs.options, maxHeight: limit,
            settings: { [weak self] in self?.showSettings() },
            holidays: { [weak self] select in self?.toggleHolidays(select) },
            pin: { [weak self] in self?.pinned = $0 }))
        positionPanels()
    }

    @objc private func positionPanels() {
        layoutPanels(withSide: side.isVisible)
    }

    private func layoutPanels(withSide: Bool) {
        guard let anchor = item.button?.window, let screen = anchor.screen else { return }
        let frames = MenuPanel.frames(anchor: anchor.frame, screen: screen.visibleFrame,
                                      main: panel.idealSize, side: withSide ? side.idealSize : nil)
        panel.setFrame(frames.0, display: true)
        if let other = frames.1 { side.setFrame(other, display: true) }
    }

    private func hideSide() {
        if side.parent === panel { panel.removeChildWindow(side) }
        side.orderOut(nil)
    }

    private func toggleHolidays(_ select: @escaping (Date) -> Void) {
        if side.isVisible {
            hideSide()
            positionPanels()
        } else {
            side.install(FutureHolidays(today: .today, includeNext: prefs.options.hidden.contains(.holiday)) { [weak self] date in
                self?.hideSide()
                self?.panel.makeKey()
                select(date)
                self?.positionPanels()
            })
            layoutPanels(withSide: true)
            panel.addChildWindow(side, ordered: .above)
            side.orderFront(nil)
        }
    }

    private func dismiss() {
        if let outsideMonitor { NSEvent.removeMonitor(outsideMonitor) }
        if let localMonitor { NSEvent.removeMonitor(localMonitor) }
        outsideMonitor = nil
        localMonitor = nil
        hideSide()
        panel.orderOut(nil)
        menuHighlight.isHidden = true
    }

    private func watchOutsideClicks() {
        let clicks: NSEvent.EventTypeMask = [.leftMouseDown, .rightMouseDown, .otherMouseDown]
        outsideMonitor = NSEvent.addGlobalMonitorForEvents(matching: clicks) { [weak self] _ in
            self?.handleMouseDown(window: nil, at: NSEvent.mouseLocation)
        }
        localMonitor = NSEvent.addLocalMonitorForEvents(matching: clicks) { [weak self] event in
            let point = event.window?.convertPoint(toScreen: event.locationInWindow) ?? NSEvent.mouseLocation
            self?.handleMouseDown(window: event.window, at: point)
            return event
        }
    }

    private func handleMouseDown(window: NSWindow?, at point: NSPoint) {
        guard !pinned, window !== panel, window !== side else { return }
        // The system can forward a status item click without our button's window.
        // Leave that click to toggle() on mouse-up.
        if let anchor = item.button?.window, window === anchor || anchor.frame.contains(point) { return }
        dismiss()
    }

    @objc private func toggle() {
        guard let button = item.button else { return }
        if NSApp.currentEvent?.type == .rightMouseUp {
            dismiss()
            settings().popUp(positioning: nil, at: NSPoint(x: 0, y: button.bounds.maxY), in: button)
        } else if panel.isVisible {
            dismiss()
        } else {
            showCalendar()
        }
    }

    private func showCalendar() {
        loadPanel()
        panel.makeKeyAndOrderFront(nil)
        menuHighlight.isHidden = false
        watchOutsideClicks()
    }

    private func settings() -> NSMenu {
        let menu = NSMenu()
        menu.addItem(withTitle: "设置…", action: #selector(showSettings), keyEquivalent: ",").target = self
        menu.addItem(.separator())
        menu.addItem(withTitle: "菜单栏显示", action: nil, keyEquivalent: "")
        for mode in MenuStyle.allCases {
            let entry = menu.addItem(withTitle: mode.rawValue, action: #selector(changeStyle), keyEquivalent: "")
            entry.target = self
            entry.state = prefs.options.tokens == nil && prefs.options.icon && !prefs.options.smart && prefs.options.fields == mode.fields ? .on : .off
        }
        menu.addItem(.separator())
        let login = menu.addItem(withTitle: "登录时启动", action: #selector(toggleLogin), keyEquivalent: "")
        login.target = self
        login.state = SMAppService.mainApp.status == .enabled ? .on : .off
        menu.addItem(withTitle: "退出 WorkCal", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        return menu
    }

    @objc private func changeStyle(_ sender: NSMenuItem) {
        prefs.options.preset(MenuStyle(rawValue: sender.title) ?? .both)
    }

    @objc private func toggleLogin() {
        prefs.toggleLogin()
    }
}
