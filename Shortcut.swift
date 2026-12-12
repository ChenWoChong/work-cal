import Carbon
import SwiftUI

final class Shortcut {
    private let id: UInt32
    private var hotKey: EventHotKeyRef?
    private var handler: EventHandlerRef?
    private let action: () -> Void

    init(id: UInt32, action: @escaping () -> Void) {
        self.id = id
        self.action = action
        var type = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(), { _, event, context in
            guard let context, let event else { return OSStatus(eventNotHandledErr) }
            var identifier = EventHotKeyID()
            GetEventParameter(event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID),
                              nil, MemoryLayout<EventHotKeyID>.size, nil, &identifier)
            guard identifier.signature == 0x5743414C else { return OSStatus(eventNotHandledErr) }
            let shortcut = Unmanaged<Shortcut>.fromOpaque(context).takeUnretainedValue()
            guard identifier.id == shortcut.id else { return OSStatus(eventNotHandledErr) }
            shortcut.action()
            return noErr
        }, 1, &type, Unmanaged.passUnretained(self).toOpaque(), &handler)
    }

    func register(_ name: String) -> Bool {
        if let hotKey { UnregisterEventHotKey(hotKey) }
        hotKey = nil
        guard !name.isEmpty else { return true }
        guard let key = Self.keys.first(where: { name.hasSuffix($0.value) }), handler != nil else { return false }
        let code = key.key
        var flags = 0
        if name.contains("⌘") { flags |= cmdKey }
        if name.contains("⌥") { flags |= optionKey }
        if name.contains("⌃") { flags |= controlKey }
        if name.contains("⇧") { flags |= shiftKey }
        return RegisterEventHotKey(UInt32(code), UInt32(flags), EventHotKeyID(signature: 0x5743414C, id: id),
                                   GetApplicationEventTarget(), 0, &hotKey) == noErr
    }

    static let keys: [Int: String] = {
        let letters = [kVK_ANSI_A, kVK_ANSI_B, kVK_ANSI_C, kVK_ANSI_D, kVK_ANSI_E, kVK_ANSI_F,
                       kVK_ANSI_G, kVK_ANSI_H, kVK_ANSI_I, kVK_ANSI_J, kVK_ANSI_K, kVK_ANSI_L,
                       kVK_ANSI_M, kVK_ANSI_N, kVK_ANSI_O, kVK_ANSI_P, kVK_ANSI_Q, kVK_ANSI_R,
                       kVK_ANSI_S, kVK_ANSI_T, kVK_ANSI_U, kVK_ANSI_V, kVK_ANSI_W, kVK_ANSI_X,
                       kVK_ANSI_Y, kVK_ANSI_Z, kVK_ANSI_0, kVK_ANSI_1, kVK_ANSI_2, kVK_ANSI_3,
                       kVK_ANSI_4, kVK_ANSI_5, kVK_ANSI_6, kVK_ANSI_7, kVK_ANSI_8, kVK_ANSI_9]
        var keys = Dictionary(uniqueKeysWithValues: zip(letters, "ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789".map(String.init)))
        keys[kVK_Space] = "Space"
        return keys
    }()

    deinit {
        if let handler { RemoveEventHandler(handler) }
        if let hotKey { UnregisterEventHotKey(hotKey) }
    }
}

struct KeyRecorder: View {
    @Binding var value: String
    @LocalState private var monitor: Any?
    @FocusState private var focused: Bool

    var body: some View {
        Button {
            if monitor != nil { stop(); return }
            focused = true
            monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
                if event.keyCode == 53 { stop(); return nil }
                if event.keyCode == 51 { value = ""; stop(); return nil }
                let flags = event.modifierFlags
                guard !flags.intersection([.option, .command, .control]).isEmpty,
                      let key = Shortcut.keys[Int(event.keyCode)] else { NSSound.beep(); return nil }
                value = (flags.contains(.control) ? "⌃" : "") + (flags.contains(.option) ? "⌥" : "")
                      + (flags.contains(.shift) ? "⇧" : "") + (flags.contains(.command) ? "⌘" : "") + key
                stop()
                return nil
            }
        } label: {
            Text(monitor != nil ? "请按快捷键…" : value.isEmpty ? "录制快捷键" : value)
                .foregroundStyle(value.isEmpty && monitor == nil ? Color.secondary : .primary)
                .frame(width: 130, height: 26)
                .background(.black.opacity(0.22), in: Capsule())
                .overlay(Capsule().stroke(monitor == nil ? .secondary.opacity(0.2) : Color.blue))
        }.buttonStyle(.plain).focused($focused)
        .help("按下修饰键和字母、数字或空格。删除键清除，Esc 取消。")
        .onChange(of: focused) { _, active in if !active { stop() } }
        .onDisappear { stop() }
        .onReceive(NotificationCenter.default.publisher(for: NSWindow.didResignKeyNotification)) { _ in stop() }
    }

    private func stop() {
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
    }
}
