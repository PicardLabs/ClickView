import Foundation
import Network

final class BridgeServer {
    static let port: UInt16 = 45821
    private let model: OverlayModel
    private let queue = DispatchQueue(label: "com.example.ClickView.maya-bridge")
    private var listener: NWListener?
    private var pendingZBrushModifier: DispatchWorkItem?
    private var lastZBrushClick = Date.distantPast

    init(model: OverlayModel) { self.model = model }

    func start() {
        guard let port = NWEndpoint.Port(rawValue: Self.port), let listener = try? NWListener(using: .tcp, on: port) else { return }
        self.listener = listener
        listener.newConnectionHandler = { [weak self] connection in self?.receive(connection, buffer: Data()) }
        listener.start(queue: queue)
    }

    func stop() { listener?.cancel(); listener = nil }

    private func receive(_ connection: NWConnection, buffer: Data) {
        connection.start(queue: queue)
        connection.receive(minimumIncompleteLength: 1, maximumLength: 8192) { [weak self] data, _, isComplete, _ in
            guard let self, let data else { connection.cancel(); return }
            var buffer = buffer
            buffer.append(data)
            while let newline = buffer.firstIndex(of: 10) {
                let line = Data(buffer[..<newline])
                buffer.removeSubrange(...newline)
                self.handle(String(decoding: line, as: UTF8.self))
            }
            if isComplete { connection.cancel() } else { self.receive(connection, buffer: buffer) }
        }
    }

    private func handle(_ message: String) {
        // ZBrush 2022 cannot emit the JSON payload used by the Maya bridge
        // conveniently from ZScript, so its bridge also accepts a tiny
        // localhost-only text protocol: KEYCODE|<status>, MODIFIER|<status>,
        // and CLICK|left|<status>.
        if message.hasPrefix("KEYCODE|") {
            let value = String(message.dropFirst("KEYCODE|".count)).trimmingCharacters(in: .whitespacesAndNewlines)
            if let status = Int(value) {
                DispatchQueue.main.async { [weak self] in self?.model.key(Self.zBrushKeyText(status: status)) }
            }
            return
        }
        if message.hasPrefix("MODIFIER|") {
            let value = String(message.dropFirst("MODIFIER|".count)).trimmingCharacters(in: .whitespacesAndNewlines)
            if let status = Int(value) {
                let modifiers = Self.zBrushModifiers(status: status)
                if !modifiers.isEmpty {
                    DispatchQueue.main.async { [weak self] in
                        guard let self else { return }
                        self.pendingZBrushModifier?.cancel()
                        if Date().timeIntervalSince(self.lastZBrushClick) < 0.6 {
                            self.model.click(label: "L", color: self.model.settings.leftColor, modifierText: modifiers)
                            return
                        }
                        let work = DispatchWorkItem { [weak self] in self?.model.key(modifiers) }
                        self.pendingZBrushModifier = work
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3, execute: work)
                    }
                }
            }
            return
        }
        if message.hasPrefix("CLICK|") {
            let parts = message.split(separator: "|", omittingEmptySubsequences: false)
            guard parts.count >= 2 else { return }
            let button = String(parts[1])
            let status = parts.count > 2 ? Int(parts[2]) ?? 0 : 0
            DispatchQueue.main.async { [weak self] in
                guard let self else { return }
                // ZBrush 2022 bridge intentionally forwards left clicks only.
                guard button == "left" else { return }
                self.pendingZBrushModifier?.cancel()
                self.lastZBrushClick = Date()
                self.model.noteBridgeMouseEvent()
                let modifiers = Self.zBrushModifiers(status: status)
                self.model.click(label: "L", color: self.model.settings.leftColor, modifierText: modifiers)
            }
            return
        }
        guard let data = message.data(using: .utf8), let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any], let type = object["type"] as? String else { return }
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            if type == "key", let text = object["text"] as? String { self.model.key(text) }
            if type == "click", let button = object["button"] as? String {
                self.model.noteBridgeMouseEvent()
                let label = button == "left" ? "L" : button == "right" ? "R" : "M"
                let color = button == "left" ? self.model.settings.leftColor : button == "right" ? self.model.settings.rightColor : self.model.settings.otherColor
                let modifiers = object["modifiers"] as? String ?? ""
                self.model.click(label: label, color: color, modifierText: modifiers)
            }
        }
    }

    private static func zBrushModifiers(status: Int) -> String {
        var result = ""
        // ZBrush 2022 on this installation reports the modifier flags in
        // Observed order for this ZBrush 2022 installation: 256=Shift and
        // 1024=Option.
        let hasShift = status & 256 != 0
        let hasOption = status & 1024 != 0
        // ZBrush's documented Ctrl-style flag should be displayed as Ctrl.
        // A separate Command flag, when exposed by a build, remains mapped
        // to Command.
        // ZBrush can leave the Ctrl-style bit set while Shift or Option is
        // pressed, so do not show that stale bit alongside those modifiers.
        if status & 512 != 0 && !hasShift && !hasOption { result += "⌃" }
        if status & 2048 != 0 && !hasShift && !hasOption { result += "⌘" }
        if hasShift { result += "⇧" }
        if hasOption { result += "⌥" }
        return result
    }

    private static func zBrushKeyText(status: Int) -> String {
        let modifiers = zBrushModifiers(status: status)
        // ZBrush stores modifier flags above the low byte. Using the low
        // byte keeps the actual letter/navigation key even with extra flags.
        let base = status % 256
        if base == 0 { return modifiers }
        let key: String
        switch base {
        case 1: key = "home"
        case 5: key = "end"
        case 8: key = "delete"
        case 9: key = "tab"
        case 13: key = "return"
        case 27: key = "esc"
        case 28: key = "←"
        case 29: key = "→"
        case 30: key = "↑"
        case 31: key = "↓"
        case 32: key = "space"
        case 127: key = "delete"
        case 33...126:
            key = String(UnicodeScalar(base)!)
        default:
            key = "ZBrush (base)"
        }
        return modifiers + key
    }
}
