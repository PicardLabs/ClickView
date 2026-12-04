import AppKit
import CoreGraphics
import SwiftUI
import Carbon.HIToolbox
import ApplicationServices
import Combine

// Keyboard and mouse use independent taps. This mirrors KeyCastr's important
// reliability boundary: a denied key tap must not disable mouse visualization.
final class InputMonitor {
    private let settings: SettingsStore
    private let model: OverlayModel
    private var keyTap: CFMachPort?
    private var mouseTap: CFMachPort?
    private var keySource: CFRunLoopSource?
    private var mouseSource: CFRunLoopSource?
    private var globalFallback: [Any] = []
    private var localFallback: [Any] = []
    private var cleanupTimer: Timer?
    private var lastKeyboardSignature = ""
    private var lastKeyboardTimestamp: TimeInterval = -1
    private var lastShortcutAction = Date.distantPast
    private var zoomHotKey: EventHotKeyRef?
    private var drawingHotKey: EventHotKeyRef?
    private var pointerHotKey: EventHotKeyRef?
    private var clickHotKey: EventHotKeyRef?
    private var hotKeyHandler: EventHandlerRef?
    private var settingsCancellable: AnyCancellable?

    init(settings: SettingsStore, model: OverlayModel) {
        self.settings = settings
        self.model = model
        settingsCancellable = settings.objectWillChange.sink { [weak self] in
            DispatchQueue.main.async {
                guard let self, self.settings.drawingModeEnabled else { return }
                self.activateDrawingSuppression()
            }
        }
    }

    func start() {
        requestInputMonitoringAccessIfNeeded()
        registerZoomHotKey()
        let refcon = Unmanaged.passUnretained(self).toOpaque()
        keyTap = CGEvent.tapCreate(tap: .cgSessionEventTap, place: .headInsertEventTap, options: .listenOnly, eventsOfInterest: (CGEventMask(1) << CGEventType.keyDown.rawValue) | (CGEventMask(1) << CGEventType.keyUp.rawValue) | (CGEventMask(1) << CGEventType.flagsChanged.rawValue), callback: { _, type, event, refcon in
            guard let refcon else { return Unmanaged.passUnretained(event) }
            let monitor = Unmanaged<InputMonitor>.fromOpaque(refcon).takeUnretainedValue()
            monitor.handle(type: type, event: event)
            return Unmanaged.passUnretained(event)
        }, userInfo: refcon)
        mouseTap = createMouseTap(refcon: refcon)

        if let keyTap {
            keySource = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, keyTap, 0)
            if let keySource { CFRunLoopAddSource(CFRunLoopGetMain(), keySource, .commonModes) }
            CGEvent.tapEnable(tap: keyTap, enable: true)
        }
        if let mouseTap {
            mouseSource = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, mouseTap, 0)
            if let mouseSource { CFRunLoopAddSource(CFRunLoopGetMain(), mouseSource, .commonModes) }
            CGEvent.tapEnable(tap: mouseTap, enable: true)
        }

        // Silent fallback: the app remains usable, and mouse events can still
        // arrive through AppKit's monitor even if a CG tap was denied.
        var fallbackMask: NSEvent.EventTypeMask = [.keyDown, .flagsChanged]
        if mouseTap == nil { fallbackMask.formUnion([.leftMouseDown, .leftMouseDragged, .leftMouseUp, .rightMouseDown, .otherMouseDown, .mouseMoved]) }
        if !fallbackMask.isEmpty {
            globalFallback.append(NSEvent.addGlobalMonitorForEvents(matching: fallbackMask) { [weak self] event in self?.handle(event: event) } as Any)
            localFallback.append(NSEvent.addLocalMonitorForEvents(matching: fallbackMask) { [weak self] event in
                guard let self else { return event }
                self.handle(event: event)
                return self.shouldSuppressNativeMouseEvent(event.type) ? nil : event
            } as Any)
        }
        cleanupTimer = Timer.scheduledTimer(withTimeInterval: 0.12, repeats: true) { [weak self] _ in self?.model.trim() }
    }

    private func requestInputMonitoringAccessIfNeeded() {
        if !CGPreflightListenEventAccess() { _ = CGRequestListenEventAccess() }
    }

    private func createMouseTap(refcon: UnsafeMutableRawPointer) -> CFMachPort? {
        CGEvent.tapCreate(tap: .cgSessionEventTap, place: .headInsertEventTap, options: .defaultTap, eventsOfInterest: (CGEventMask(1) << CGEventType.leftMouseDown.rawValue) | (CGEventMask(1) << CGEventType.leftMouseDragged.rawValue) | (CGEventMask(1) << CGEventType.leftMouseUp.rawValue) | (CGEventMask(1) << CGEventType.rightMouseDown.rawValue) | (CGEventMask(1) << CGEventType.otherMouseDown.rawValue) | (CGEventMask(1) << CGEventType.mouseMoved.rawValue), callback: { _, type, event, refcon in
            guard let refcon else { return Unmanaged.passUnretained(event) }
            let monitor = Unmanaged<InputMonitor>.fromOpaque(refcon).takeUnretainedValue()
            monitor.handle(type: type, event: event)
            return Unmanaged.passUnretained(event)
        }, userInfo: refcon)
    }

    private func reinstallMouseTap() {
        if let mouseTap { CGEvent.tapEnable(tap: mouseTap, enable: false) }
        if let mouseSource { CFRunLoopRemoveSource(CFRunLoopGetMain(), mouseSource, .commonModes) }
        mouseTap = nil
        mouseSource = nil
        let refcon = Unmanaged.passUnretained(self).toOpaque()
        mouseTap = createMouseTap(refcon: refcon)
        if let mouseTap {
            mouseSource = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, mouseTap, 0)
            if let mouseSource { CFRunLoopAddSource(CFRunLoopGetMain(), mouseSource, .commonModes) }
            CGEvent.tapEnable(tap: mouseTap, enable: true)
        }
        globalFallback.forEach(NSEvent.removeMonitor)
        localFallback.forEach(NSEvent.removeMonitor)
        globalFallback.removeAll()
        localFallback.removeAll()
        var fallbackMask: NSEvent.EventTypeMask = [.keyDown, .flagsChanged]
        if mouseTap == nil { fallbackMask.formUnion([.leftMouseDown, .leftMouseDragged, .leftMouseUp, .rightMouseDown, .otherMouseDown, .mouseMoved]) }
        globalFallback.append(NSEvent.addGlobalMonitorForEvents(matching: fallbackMask) { [weak self] event in self?.handle(event: event) } as Any)
        localFallback.append(NSEvent.addLocalMonitorForEvents(matching: fallbackMask) { [weak self] event in
            guard let self else { return event }
            self.handle(event: event)
            return event
        } as Any)
    }

    func stop() {
        [zoomHotKey, drawingHotKey, pointerHotKey, clickHotKey].compactMap { $0 }.forEach { UnregisterEventHotKey($0) }
        zoomHotKey = nil; drawingHotKey = nil; pointerHotKey = nil; clickHotKey = nil
        if let hotKeyHandler { RemoveEventHandler(hotKeyHandler) }
        hotKeyHandler = nil
        globalFallback.forEach(NSEvent.removeMonitor); localFallback.forEach(NSEvent.removeMonitor)
        globalFallback.removeAll(); localFallback.removeAll()
        if let keyTap { CGEvent.tapEnable(tap: keyTap, enable: false) }
        if let mouseTap { CGEvent.tapEnable(tap: mouseTap, enable: false) }
        if let keySource { CFRunLoopRemoveSource(CFRunLoopGetMain(), keySource, .commonModes) }
        if let mouseSource { CFRunLoopRemoveSource(CFRunLoopGetMain(), mouseSource, .commonModes) }
        keyTap = nil; mouseTap = nil; keySource = nil; mouseSource = nil
        cleanupTimer?.invalidate(); cleanupTimer = nil
    }

    private func registerZoomHotKey() {
        let eventSpec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        let refcon = Unmanaged.passUnretained(self).toOpaque()
        InstallEventHandler(GetApplicationEventTarget(), { _, event, userData in
            guard let event, let userData else { return noErr }
            let monitor = Unmanaged<InputMonitor>.fromOpaque(userData).takeUnretainedValue()
            var hotKeyID = EventHotKeyID()
            GetEventParameter(event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID), nil, MemoryLayout<EventHotKeyID>.size, nil, &hotKeyID)
            switch hotKeyID.id {
            case 1: monitor.toggleZoomShortcut()
            case 2: monitor.toggleDrawingShortcut()
            case 3: monitor.togglePointerShortcut()
            case 4: monitor.toggleClickShortcut()
            default: break
            }
            return noErr
        }, 1, [eventSpec], refcon, &hotKeyHandler)
        let modifiers = UInt32(cmdKey | controlKey | optionKey)
        registerHotKey(keyCode: UInt32(kVK_ANSI_Z), id: 1, modifiers: modifiers, storage: &zoomHotKey)
        registerHotKey(keyCode: UInt32(kVK_ANSI_D), id: 2, modifiers: modifiers, storage: &drawingHotKey)
        registerHotKey(keyCode: UInt32(kVK_ANSI_P), id: 3, modifiers: modifiers, storage: &pointerHotKey)
        registerHotKey(keyCode: UInt32(kVK_ANSI_M), id: 4, modifiers: modifiers, storage: &clickHotKey)
    }

    private func registerHotKey(keyCode: UInt32, id: UInt32, modifiers: UInt32, storage: inout EventHotKeyRef?) {
        let hotKeyID = EventHotKeyID(signature: OSType(0x434B4B59), id: id) // CKKY
        RegisterEventHotKey(keyCode, modifiers, hotKeyID, GetApplicationEventTarget(), 0, &storage)
    }

    private func handle(type: CGEventType, event: CGEvent) {
        guard settings.appEnabled else { return }
        model.cursor = NSEvent.mouseLocation
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            if let keyTap { CGEvent.tapEnable(tap: keyTap, enable: true) }
            if let mouseTap { CGEvent.tapEnable(tap: mouseTap, enable: true) }
            return
        }
        switch type {
        case .leftMouseDown:
            if model.drawingEnabled { model.beginDrawing(at: NSEvent.mouseLocation) }
            else if !model.shouldSuppressNativeMouseEvent() { registerClick(label: "L", color: settings.leftColor, modifierText: modifierText(for: event.flags)) }
        case .leftMouseDragged: if model.drawingEnabled { model.appendDrawingPoint(NSEvent.mouseLocation) }
        case .leftMouseUp: if model.drawingEnabled { model.endDrawing() }
        case .rightMouseDown: if !model.shouldSuppressNativeMouseEvent() { registerClick(label: "R", color: settings.rightColor, modifierText: modifierText(for: event.flags)) }
        case .otherMouseDown: if !model.shouldSuppressNativeMouseEvent() { registerClick(label: "M", color: settings.otherColor, modifierText: modifierText(for: event.flags)) }
        case .keyDown:
            if zoomShortcutMatches(event) {
                toggleZoomShortcut()
                return
            }
            if let nsEvent = NSEvent(cgEvent: event) { handleKey(nsEvent) }
        case .flagsChanged: if let nsEvent = NSEvent(cgEvent: event) { handleModifier(nsEvent) }
        default: break
        }
    }

    private func handle(event: NSEvent) {
        guard settings.appEnabled else { return }
        model.cursor = NSEvent.mouseLocation
        switch event.type {
        case .leftMouseDown:
            if model.drawingEnabled { model.beginDrawing(at: NSEvent.mouseLocation) }
            else if !model.shouldSuppressNativeMouseEvent() { registerClick(label: "L", color: settings.leftColor, modifierText: modifierText(for: event.modifierFlags)) }
        case .leftMouseDragged: if model.drawingEnabled { model.appendDrawingPoint(NSEvent.mouseLocation) }
        case .leftMouseUp: if model.drawingEnabled { model.endDrawing() }
        case .rightMouseDown: if !model.shouldSuppressNativeMouseEvent() { registerClick(label: "R", color: settings.rightColor, modifierText: modifierText(for: event.modifierFlags)) }
        case .otherMouseDown: if !model.shouldSuppressNativeMouseEvent() { registerClick(label: "M", color: settings.otherColor, modifierText: modifierText(for: event.modifierFlags)) }
        case .keyDown: handleKey(event)
        case .flagsChanged: handleModifier(event)
        default: break
        }
    }

    private func shouldSuppressNativeMouseEvent(_ type: CGEventType) -> Bool {
        model.drawingEnabled && (type == .leftMouseDown || type == .leftMouseDragged || type == .leftMouseUp)
    }

    private func shouldSuppressNativeMouseEvent(_ type: NSEvent.EventType) -> Bool {
        model.drawingEnabled && (type == .leftMouseDown || type == .leftMouseDragged || type == .leftMouseUp)
    }

    private func handleKey(_ event: NSEvent) {
        guard settings.appEnabled else { return }
        guard acceptKeyboardEvent(event) else { return }
        if shortcutMatches(event, settings.pointerShortcut) { togglePointerShortcut(); return }
        if shortcutMatches(event, settings.clickShortcut) { toggleClickShortcut(); return }
        if shortcutMatches(event, settings.zoomShortcut) || zoomShortcutMatches(event) {
            toggleZoomShortcut()
            return
        }
        if drawingShortcutMatches(event) { toggleDrawingShortcut(); return }
        if let chord = chord(for: event) { model.key(chord) }
    }

    private func toggleZoomShortcut() {
        performShortcutAction { model.toggleZoom() }
    }

    private func toggleDrawingShortcut() {
        performShortcutAction { model.toggleDrawing() }
        if model.drawingEnabled { activateDrawingSuppression() }
    }

    private func activateDrawingSuppression() {
        requestDrawingAccessibilityIfNeeded()
        for delay in [0.5, 1.5, 3.0] {
            DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [weak self] in
                guard let self, self.model.drawingEnabled, AXIsProcessTrusted() else { return }
                self.reinstallMouseTap()
            }
        }
    }

    private func requestDrawingAccessibilityIfNeeded() {
        guard !AXIsProcessTrusted() else { return }
        let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
        _ = AXIsProcessTrustedWithOptions(options)
    }

    private func togglePointerShortcut() {
        performShortcutAction { settings.pointerEnabled.toggle() }
    }

    private func toggleClickShortcut() {
        performShortcutAction { settings.clickEnabled.toggle() }
    }

    private func performShortcutAction(_ action: () -> Void) {
        let now = Date()
        guard now.timeIntervalSince(lastShortcutAction) > 0.12 else { return }
        lastShortcutAction = now
        action()
    }

    private func zoomShortcutMatches(_ event: CGEvent) -> Bool {
        guard event.getIntegerValueField(.keyboardEventKeycode) == 6 else { return false } // Z
        let flags = event.flags
        return flags.contains(.maskCommand) && flags.contains(.maskControl) && flags.contains(.maskAlternate) && !flags.contains(.maskShift)
    }

    private func zoomShortcutMatches(_ event: NSEvent) -> Bool {
        guard event.keyCode == 6 else { return false } // Z
        let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
        return flags.contains(.command) && flags.contains(.control) && flags.contains(.option) && !flags.contains(.shift)
    }

    private func registerClick(label: String, color: Color, modifierText: String) {
        model.click(label: label, color: color, modifierText: modifierText)
    }

    private func handleModifier(_ event: NSEvent) {
        // Modifier-only events are intentionally not displayed. The modifier
        // is rendered only when a following key or mouse click carries it.
    }

    private func modifierText(for flags: NSEvent.ModifierFlags) -> String {
        let flags = flags.intersection(.deviceIndependentFlagsMask)
        var result = ""
        if flags.contains(.command) { result += "⌘" }
        if flags.contains(.option) { result += "⌥" }
        if flags.contains(.control) { result += "⌃" }
        if flags.contains(.shift) { result += "⇧" }
        return result
    }

    private func modifierText(for flags: CGEventFlags) -> String {
        var result = ""
        if flags.contains(.maskCommand) { result += "⌘" }
        if flags.contains(.maskAlternate) { result += "⌥" }
        if flags.contains(.maskControl) { result += "⌃" }
        if flags.contains(.maskShift) { result += "⇧" }
        return result
    }

    private func chord(for event: NSEvent) -> String? {
        let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
        var result = ""
        if flags.contains(.command) { result += "⌘" }
        if flags.contains(.option) { result += "⌥" }
        if flags.contains(.control) { result += "⌃" }
        if flags.contains(.shift) { result += "⇧" }
        let special: [UInt16: String] = [36: "↩", 48: "tab", 49: "Space", 51: "⌫", 53: "esc", 115: "Home", 119: "End", 116: "PageUp", 121: "PageDown", 117: "⌦", 123: "←", 124: "→", 125: "↓", 126: "↑"]
        let physical: [UInt16: String] = [0:"A",1:"S",2:"D",3:"F",4:"H",5:"G",6:"Z",7:"X",8:"C",9:"V",11:"B",12:"Q",13:"W",14:"E",15:"R",16:"Y",17:"T",18:"1",19:"2",20:"3",21:"4",22:"6",23:"5",24:"=",25:"9",26:"7",27:"-",28:"8",29:"0",30:"]",31:"O",32:"U",33:"[",34:"I",35:"P",37:"L",38:"J",39:"'",40:"K",41:";",42:"\\",43:",",44:"/",45:"N",46:"M",47:".",50:"grave"]
        let key = special[event.keyCode] ?? physical[event.keyCode] ?? event.charactersIgnoringModifiers?.uppercased()
        guard let key, !key.isEmpty else { return nil }
        return result + key
    }

    private func acceptKeyboardEvent(_ event: NSEvent) -> Bool {
        let signature = "\(event.type.rawValue):\(event.keyCode)"
        let timestamp = event.timestamp > 0 ? event.timestamp : ProcessInfo.processInfo.systemUptime
        if signature == lastKeyboardSignature && abs(timestamp - lastKeyboardTimestamp) < 0.01 { return false }
        lastKeyboardSignature = signature
        lastKeyboardTimestamp = timestamp
        return true
    }

    private func shortcutMatches(_ event: NSEvent, _ shortcut: String) -> Bool {
        let normalized = shortcut.uppercased().replacingOccurrences(of: " ", with: "")
        let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
        let wantsCommand = normalized.contains("⌘"), wantsShift = normalized.contains("⇧"), wantsOption = normalized.contains("⌥"), wantsControl = normalized.contains("⌃")
        guard flags.contains(.command) == wantsCommand, flags.contains(.shift) == wantsShift, flags.contains(.option) == wantsOption, flags.contains(.control) == wantsControl else { return false }
        let key = normalized.last.map(String.init) ?? ""
        let keyCodes: [String: UInt16] = ["A": 0, "B": 11, "C": 8, "D": 2, "E": 14, "F": 3, "G": 5, "H": 4, "I": 34, "J": 38, "K": 40, "L": 37, "M": 46, "N": 45, "O": 31, "P": 35, "Q": 12, "R": 15, "S": 1, "T": 17, "U": 32, "V": 9, "W": 13, "X": 7, "Y": 16, "Z": 6]
        return keyCodes[key] == event.keyCode
    }

    private func drawingShortcutMatches(_ event: NSEvent) -> Bool {
        if shortcutMatches(event, settings.annotationShortcut) { return true }
        // Keep the requested default working even if a saved preference was
        // written with unusual spacing or symbol ordering.
        guard event.keyCode == 2 else { return false } // D
        let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
        return flags.contains(.command) && flags.contains(.control) && flags.contains(.option) && !flags.contains(.shift)
    }
}
