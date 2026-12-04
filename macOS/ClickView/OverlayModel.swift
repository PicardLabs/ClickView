import SwiftUI
import AppKit
import CoreGraphics
import Combine

struct ClickEffect: Identifiable { let id = UUID(); let label: String; let color: Color; let size: CGFloat; let opacity: Double; let modifierText: String; let created = Date() }
struct KeyEffect: Identifiable { let id = UUID(); let text: String; let created = Date() }
struct DrawingStroke: Identifiable { let id = UUID(); var points: [CGPoint] }

final class OverlayModel: ObservableObject {
    @Published var cursor = CGPoint.zero
    @Published var clicks: [ClickEffect] = []
    @Published var keys: [KeyEffect] = []
    @Published var displayRevision = 0
    @Published var zoomEnabled = false
    @Published var zoomImage: NSImage?
    @Published var pointerImage: NSImage?
    @Published var drawingEnabled = false
    @Published var drawingStrokes: [DrawingStroke] = []
    let settings: SettingsStore
    private var bridgeMouseSuppressionUntil = Date.distantPast
    private var lastCombinedClick: (label: String, date: Date)?
    private var captureTimer: Timer?
    private var overlayWindowIDs: [CGWindowID] = []
    private var settingsCancellable: AnyCancellable?
    init(settings: SettingsStore) {
        self.settings = settings
        settingsCancellable = settings.objectWillChange.sink { [weak self] in
            DispatchQueue.main.async {
                guard let self else { return }
                self.updateCaptureTimer()
                self.drawingEnabled = self.settings.drawingModeEnabled
                if !self.drawingEnabled { self.drawingStrokes.removeAll() }
            }
        }
    }
    func setOverlayWindowIDs(_ ids: [CGWindowID]) { overlayWindowIDs = ids }
    func toggleZoom() {
        guard settings.appEnabled else { return }
        zoomEnabled.toggle()
        if zoomEnabled {
            if !CGPreflightScreenCaptureAccess() {
                _ = CGRequestScreenCaptureAccess()
            }
        } else {
            zoomImage = nil
        }
        updateCaptureTimer()
    }
    func toggleDrawing() {
        guard settings.appEnabled else { return }
        if drawingEnabled {
            drawingEnabled = false
            settings.drawingModeEnabled = false
            drawingStrokes.removeAll()
        } else {
            drawingEnabled = true
            settings.drawingModeEnabled = true
        }
    }
    func beginDrawing(at point: CGPoint) {
        guard drawingEnabled else { return }
        drawingStrokes.append(DrawingStroke(points: [point]))
    }
    func appendDrawingPoint(_ point: CGPoint) {
        guard drawingEnabled, !drawingStrokes.isEmpty else { return }
        drawingStrokes[drawingStrokes.count - 1].points.append(point)
        drawingStrokes = drawingStrokes
    }
    func endDrawing() { }
    private func updateCaptureTimer() {
        let needsCapture = settings.appEnabled && (zoomEnabled || (settings.pointerEnabled && settings.pointerMagnification))
        if needsCapture {
            if !CGPreflightScreenCaptureAccess() { _ = CGRequestScreenCaptureAccess() }
            if captureTimer == nil {
                refreshCaptureImages()
                captureTimer = Timer.scheduledTimer(withTimeInterval: 1.0 / 30.0, repeats: true) { [weak self] _ in
                    guard let self else { return }
                    // Keep zoom tracking independent of which application is active
                    // and independent of whether its event tap delivers mouseMoved.
                    self.cursor = NSEvent.mouseLocation
                    self.refreshCaptureImages()
                }
            }
        } else {
            captureTimer?.invalidate()
            captureTimer = nil
            zoomImage = nil
            pointerImage = nil
        }
    }
    private func refreshCaptureImages() {
        guard settings.appEnabled, let screen = NSScreen.screens.first(where: { $0.frame.contains(cursor) }), let screenNumber = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber else { return }
        let displayID = CGDirectDisplayID(screenNumber.uint32Value)
        let displayBounds = CGDisplayBounds(displayID)
        let nsFrame = screen.frame
        let pointX = displayBounds.minX + cursor.x - nsFrame.minX
        let pointY = displayBounds.minY + nsFrame.maxY - cursor.y
        let index = NSScreen.screens.firstIndex(of: screen) ?? 0
        let excludedWindow = index < overlayWindowIDs.count ? overlayWindowIDs[index] : kCGNullWindowID
        let listOption: CGWindowListOption = excludedWindow == kCGNullWindowID ? .optionOnScreenOnly : .optionOnScreenBelowWindow
        func capture(width: Double, height: Double, magnification: Double) -> NSImage? {
            let sourceWidth = max(1, width / magnification)
            let sourceHeight = max(1, height / magnification)
            let captureRect = CGRect(x: pointX - sourceWidth / 2, y: pointY - sourceHeight / 2, width: sourceWidth, height: sourceHeight)
            let clamped = CGRect(x: max(displayBounds.minX, min(captureRect.minX, displayBounds.maxX - captureRect.width)), y: max(displayBounds.minY, min(captureRect.minY, displayBounds.maxY - captureRect.height)), width: captureRect.width, height: captureRect.height)
            guard let image = CGWindowListCreateImage(clamped, listOption, excludedWindow, [.bestResolution, .boundsIgnoreFraming]) else { return nil }
            return NSImage(cgImage: image, size: NSSize(width: width, height: height))
        }
        if zoomEnabled { zoomImage = capture(width: settings.zoomWidth, height: settings.zoomHeight, magnification: settings.zoomMagnification) }
        if settings.pointerEnabled && settings.pointerMagnification {
            let lensSize = max(120, settings.pointerSize * 3)
            pointerImage = capture(width: lensSize, height: lensSize, magnification: settings.pointerMagnificationAmount)
        }
    }
    func noteBridgeMouseEvent() { bridgeMouseSuppressionUntil = Date().addingTimeInterval(0.25) }
    func shouldSuppressNativeMouseEvent() -> Bool { Date() < bridgeMouseSuppressionUntil }
    func click(label: String, color: Color, modifierText: String = "") {
        DispatchQueue.main.async { [weak self] in
            guard let self, self.settings.appEnabled, self.settings.clickEnabled else { return }
            if modifierText.isEmpty,
               let lastCombinedClick = self.lastCombinedClick,
               lastCombinedClick.label == label,
               Date().timeIntervalSince(lastCombinedClick.date) < 0.4 {
                return
            }
            if !modifierText.isEmpty {
                self.clicks.removeAll { effect in
                    effect.label == label && Date().timeIntervalSince(effect.created) < 0.6
                }
                let modifierCharacters = CharacterSet(charactersIn: "⌘⌃⇧⌥")
                self.keys.removeAll { key in
                    Date().timeIntervalSince(key.created) < 0.6 &&
                    !key.text.isEmpty &&
                    key.text.unicodeScalars.allSatisfy { modifierCharacters.contains($0) }
                }
                self.lastCombinedClick = (label, Date())
            }
            let effect = ClickEffect(label: label, color: color, size: self.settings.clickSize * self.settings.clickMagnification, opacity: self.settings.clickOpacity, modifierText: modifierText)
            if self.settings.keepLastDisplay {
                self.keys = []
                self.clicks = [effect]
            } else {
                self.clicks.append(effect)
            }
            self.displayRevision += 1
            self.trim()
        }
    }
    func key(_ text: String) {
        DispatchQueue.main.async { [weak self] in
            guard let self, self.settings.appEnabled, !text.isEmpty else { return }
            let effect = KeyEffect(text: text)
            if self.settings.keepLastDisplay {
                self.clicks = []
                self.keys = [effect]
            } else {
                self.keys.append(effect)
            }
            self.displayRevision += 1
            self.trim()
        }
    }
    func trim() {
        guard !settings.keepLastDisplay else { return }
        let cutoff = Date().addingTimeInterval(-max(0.1, settings.linger))
        clicks.removeAll { $0.created < cutoff }
        keys.removeAll { $0.created < cutoff }
    }
}

final class OverlayController {
    private var windows: [NSPanel] = []
    private let model: OverlayModel
    private var drawingCancellable: AnyCancellable?
    init(model: OverlayModel) {
        self.model = model
        drawingCancellable = model.$drawingEnabled.sink { [weak self] enabled in
            DispatchQueue.main.async { self?.windows.forEach { $0.ignoresMouseEvents = !enabled } }
        }
        rebuild()
        NotificationCenter.default.addObserver(self, selector: #selector(rebuildNote), name: NSApplication.didChangeScreenParametersNotification, object: nil)
    }
    @objc private func rebuildNote() { rebuild() }
    func rebuild() {
        windows.forEach { $0.close() }; windows = NSScreen.screens.map { screen in
            let panel = NSPanel(contentRect: screen.frame, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
            panel.level = .screenSaver; panel.isOpaque = false; panel.backgroundColor = .clear; panel.ignoresMouseEvents = !model.drawingEnabled; panel.hasShadow = false; panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
            panel.contentView = NSHostingView(rootView: OverlayView(screen: screen).environmentObject(model).environmentObject(model.settings))
            panel.orderFrontRegardless(); return panel
        }
        model.setOverlayWindowIDs(windows.map { CGWindowID($0.windowNumber) })
    }
    func close() { windows.forEach { $0.close() }; windows.removeAll() }
}

struct OverlayView: View {
    @EnvironmentObject private var model: OverlayModel
    @EnvironmentObject private var settings: SettingsStore
    let screen: NSScreen
    @State private var groupSize = CGSize.zero
    @State private var drawingStrokeActive = false
    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .topLeading) {
                if settings.appEnabled && (!model.clicks.isEmpty || !model.keys.isEmpty) {
                    DisplayGroup(model: model)
                        .id(model.displayRevision)
                        .background(GeometryReader { groupGeo in Color.clear.preference(key: DisplayGroupSizeKey.self, value: groupGeo.size) })
                        .position(x: groupX(in: geo.size), y: groupY(in: geo.size))
                }
                if settings.appEnabled && settings.pointerEnabled { Circle().fill(settings.pointerColor.opacity(settings.pointerOpacity)).frame(width: settings.pointerSize, height: settings.pointerSize).blur(radius: settings.pointerBlur).scaleEffect(settings.pointerMagnification ? settings.pointerMagnificationAmount : 1).position(x: model.cursor.x - geo.frame(in: .global).minX, y: geo.size.height - model.cursor.y + geo.frame(in: .global).minY) }
                if settings.appEnabled && settings.pointerEnabled && settings.pointerMagnification, let image = model.pointerImage {
                    PointerMagnifiedOverlay(image: image, size: max(120, settings.pointerSize * 3), color: settings.pointerColor)
                        .position(cursorLocal(in: geo))
                }
                if settings.appEnabled && model.zoomEnabled, let image = model.zoomImage {
                    ZoomOverlay(image: image, width: settings.zoomWidth, height: settings.zoomHeight)
                        .position(zoomCenter(in: geo.size))
                }
                if settings.appEnabled && !model.drawingStrokes.isEmpty {
                    DrawingOverlay(screen: screen)
                }
                if settings.appEnabled && model.drawingEnabled {
                    Color.clear
                        .contentShape(Rectangle())
                        .gesture(DragGesture(minimumDistance: 0)
                            .onChanged { value in
                                let point = CGPoint(x: value.location.x + screen.frame.minX, y: screen.frame.maxY - value.location.y)
                                if !drawingStrokeActive {
                                    drawingStrokeActive = true
                                    model.beginDrawing(at: point)
                                } else {
                                    model.appendDrawingPoint(point)
                                }
                            }
                            .onEnded { _ in
                                drawingStrokeActive = false
                                model.endDrawing()
                            })
                }
            }.onPreferenceChange(DisplayGroupSizeKey.self) { groupSize = $0 }.animation(.easeOut(duration: 0.18), value: model.clicks.count)
        }.allowsHitTesting(model.drawingEnabled)
    }
    private func groupX(in size: CGSize) -> CGFloat {
        let anchor = size.width * settings.displayX
        return min(max(anchor + groupSize.width / 2, groupSize.width / 2), size.width - groupSize.width / 2)
    }
    private func groupY(in size: CGSize) -> CGFloat {
        let anchor = size.height * settings.displayY
        return min(max(anchor - groupSize.height / 2, groupSize.height / 2), size.height - groupSize.height / 2)
    }
    private func zoomCenter(in size: CGSize) -> CGPoint {
        let screen = NSScreen.screens.first(where: { $0.frame.contains(model.cursor) }) ?? NSScreen.main
        let frame = screen?.frame ?? .zero
        let cursorX = model.cursor.x - frame.minX
        let cursorY = size.height - (model.cursor.y - frame.minY)
        let halfWidth = settings.zoomWidth / 2
        let halfHeight = settings.zoomHeight / 2
        let sourceHalfWidth = settings.zoomWidth / (settings.zoomMagnification * 2)
        let sourceHalfHeight = settings.zoomHeight / (settings.zoomMagnification * 2)
        let gap: CGFloat = 18
        let clampX: (CGFloat) -> CGFloat = { min(max($0, halfWidth), size.width - halfWidth) }
        let clampY: (CGFloat) -> CGFloat = { min(max($0, halfHeight), size.height - halfHeight) }
        let candidates = [
            CGPoint(x: clampX(cursorX), y: cursorY - halfHeight - sourceHalfHeight - gap),
            CGPoint(x: clampX(cursorX), y: cursorY + halfHeight + sourceHalfHeight + gap),
            CGPoint(x: cursorX + halfWidth + sourceHalfWidth + gap, y: clampY(cursorY)),
            CGPoint(x: cursorX - halfWidth - sourceHalfWidth - gap, y: clampY(cursorY))
        ]
        for candidate in candidates where candidate.x >= halfWidth && candidate.x <= size.width - halfWidth && candidate.y >= halfHeight && candidate.y <= size.height - halfHeight {
            return candidate
        }
        return CGPoint(x: clampX(cursorX), y: clampY(cursorY))
    }
    private func cursorLocal(in geo: GeometryProxy) -> CGPoint {
        let frame = geo.frame(in: .global)
        return CGPoint(x: model.cursor.x - frame.minX, y: geo.size.height - (model.cursor.y - frame.minY))
    }
}

private struct DrawingOverlay: View {
    @EnvironmentObject private var model: OverlayModel
    @EnvironmentObject private var settings: SettingsStore
    let screen: NSScreen
    var body: some View {
        Canvas { context, size in
            for stroke in model.drawingStrokes {
                guard let first = stroke.points.first else { continue }
                var path = Path()
                path.move(to: local(first, in: screen, size: size))
                for point in stroke.points.dropFirst() { path.addLine(to: local(point, in: screen, size: size)) }
                context.stroke(path, with: .color(settings.annotationColor), style: StrokeStyle(lineWidth: settings.annotationLineWidth, lineCap: .round, lineJoin: .round))
            }
        }
        .allowsHitTesting(false)
    }
    private func local(_ point: CGPoint, in screen: NSScreen, size: CGSize) -> CGPoint {
        CGPoint(x: point.x - screen.frame.minX, y: size.height - (point.y - screen.frame.minY))
    }
}

private struct ZoomOverlay: View {
    let image: NSImage
    let width: Double
    let height: Double
    var body: some View {
        Image(nsImage: image)
            .resizable()
            .scaledToFill()
            .frame(width: width, height: height)
            .clipped()
            .background(.black)
            .overlay(RoundedRectangle(cornerRadius: 8).stroke(.white.opacity(0.85), lineWidth: 2))
            .clipShape(RoundedRectangle(cornerRadius: 8))
            .shadow(color: .black.opacity(0.55), radius: 18, y: 8)
    }
}

private struct PointerMagnifiedOverlay: View {
    let image: NSImage
    let size: Double
    let color: Color
    var body: some View {
        Image(nsImage: image)
            .resizable()
            .scaledToFill()
            .frame(width: size, height: size)
            .clipped()
            .background(.black)
            .clipShape(Circle())
            .overlay(Circle().stroke(color.opacity(0.9), lineWidth: 2))
            .overlay {
                Rectangle().fill(color.opacity(0.7)).frame(width: 1, height: size * 0.14)
                Rectangle().fill(color.opacity(0.7)).frame(width: size * 0.14, height: 1)
            }
            .shadow(color: .black.opacity(0.5), radius: 12)
    }
}

private struct DisplayGroupSizeKey: PreferenceKey {
    static var defaultValue = CGSize.zero
    static func reduce(value: inout CGSize, nextValue: () -> CGSize) { value = nextValue() }
}

struct DisplayGroup: View {
    let model: OverlayModel
    @EnvironmentObject private var settings: SettingsStore
    var body: some View {
        let displayOpacity = settings.clickOpacity
        VStack(spacing: 10) {
            if !model.clicks.isEmpty {
                MouseClickPanel(effect: model.clicks.last!, baseColor: settings.mouseBaseColor).fixedSize().opacity(displayOpacity)
            }
            if !model.keys.isEmpty {
                HStack(spacing: 6) { ForEach(model.keys.suffix(4)) { key in Text(key.text).font(.custom(settings.keyFontName, size: settings.keyFontSize).weight(.semibold)).foregroundStyle(.white).padding(.horizontal, 11).padding(.vertical, 7).background(.white.opacity(0.16), in: RoundedRectangle(cornerRadius: 7)) } }.opacity(displayOpacity)
            }
        }.padding(14).background(.black.opacity(0.78 * displayOpacity), in: RoundedRectangle(cornerRadius: 16, style: .continuous)).overlay(RoundedRectangle(cornerRadius: 16).stroke(.white.opacity(0.18 * displayOpacity), lineWidth: 1)).shadow(color: .black.opacity(0.35 * displayOpacity), radius: 18, y: 8)
    }
}

private struct MouseClickPanel: View {
    let effect: ClickEffect
    let baseColor: Color
    var body: some View {
        HStack(spacing: 12) {
            if !effect.modifierText.isEmpty {
                ModifierGraphic(text: effect.modifierText)
            }
            MouseClickGraphic(effect: effect, baseColor: baseColor)
        }.fixedSize()
    }
}

private struct ModifierGraphic: View {
    let text: String
    var body: some View {
        HStack(spacing: 5) {
            ForEach(Array(text), id: \.self) { symbol in
                Text(String(symbol))
                    .font(.system(size: 46, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                    .frame(minWidth: 72, minHeight: 78)
                    .background(.white.opacity(0.18), in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 9, style: .continuous).stroke(.white.opacity(0.28), lineWidth: 1))
            }
        }
    }
}

private struct MouseClickGraphic: View {
    let effect: ClickEffect
    let baseColor: Color
    var body: some View {
        if let image = MouseSVGImage(activeLabel: effect.label, baseColor: baseColor).image {
            Image(nsImage: image).resizable().aspectRatio(contentMode: .fit).frame(width: effect.size, height: effect.size)
        } else {
            Image(systemName: "computermouse").resizable().aspectRatio(contentMode: .fit).foregroundStyle(effect.color).frame(width: effect.size, height: effect.size)
        }
    }
}

private struct MouseSVGImage {
    let image: NSImage?
    init(activeLabel: String, baseColor: Color) {
        guard let url = Bundle.main.url(forResource: "mouse_icon_03", withExtension: "svg"), var source = try? String(contentsOf: url) else { image = nil; return }
        source = source.replacingOccurrences(of: "opacity: .5", with: "opacity: 1").replacingOccurrences(of: "#65c0c5", with: Self.hex(baseColor)).replacingOccurrences(of: "#004748", with: Self.hex(Self.darker(baseColor)))
        let layers = ["L": "Left_x5F_button_x5F_clicked", "M": "Middle_x5F_button_x5F_clicked", "R": "Right_x5F_button_x5F_clicked"]
        for (label, id) in layers {
            let marker = "<g id=\"\(id)\" class=\"st4\">"
            source = source.replacingOccurrences(of: marker, with: "<g id=\"\(id)\" style=\"opacity:\(label == activeLabel ? "1" : "0")\">")
        }
        image = NSImage(data: Data(source.utf8))
    }
    private static func hex(_ color: Color) -> String {
        let nsColor = NSColor(color).usingColorSpace(.deviceRGB) ?? NSColor.white
        return String(format: "#%02X%02X%02X", Int(nsColor.redComponent * 255), Int(nsColor.greenComponent * 255), Int(nsColor.blueComponent * 255))
    }
    private static func darker(_ color: Color) -> Color {
        let nsColor = NSColor(color).usingColorSpace(.deviceRGB) ?? NSColor.white
        return Color(red: nsColor.redComponent * 0.5, green: nsColor.greenComponent * 0.5, blue: nsColor.blueComponent * 0.5)
    }
}
