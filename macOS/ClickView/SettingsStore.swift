import SwiftUI

final class SettingsStore: ObservableObject {
    static let shared = SettingsStore()
    @Published var appEnabled = true
    @Published var pointerEnabled = false { didSet { save() } }
    @Published var clickEnabled = true { didSet { save() } }
    @Published var linger: Double = 0.85 { didSet { save() } }
    @Published var keepLastDisplay = false { didSet { save() } }
    @Published var pointerSize: Double = 44 { didSet { save() } }
    @Published var pointerOpacity: Double = 0.82 { didSet { save() } }
    @Published var pointerColor = Color.white { didSet { saveColor(pointerColor, key: "pointerColor") } }
    @Published var pointerBlur: Double = 0 { didSet { save() } }
    @Published var pointerMagnification = false { didSet { save() } }
    @Published var pointerMagnificationAmount: Double = 1.35 { didSet { save() } }
    @Published var clickSize: Double = 115 { didSet { save() } }
    @Published var clickOpacity: Double = 0.9 { didSet { save() } }
    @Published var clickMagnification: Double = 1.0 { didSet { save() } }
    @Published var displayX: Double = 0.08 { didSet { save() } }
    @Published var displayY: Double = 0.88 { didSet { save() } }
    @Published var mouseIconSize: Double = 115 { didSet { save() } }
    @Published var keyFontSize: Double = 64 { didSet { save() } }
    @Published var keyFontName = "Helvetica Neue" { didSet { save() } }
    @Published var mouseBaseColor = Color(red: 0.396, green: 0.753, blue: 0.773) { didSet { saveColor(mouseBaseColor, key: "mouseBaseColor") } }
    @Published var leftColor = Color(red: 0.16, green: 0.65, blue: 1.0) { didSet { saveColor(leftColor, key: "leftColor") } }
    @Published var rightColor = Color(red: 1.0, green: 0.32, blue: 0.42) { didSet { saveColor(rightColor, key: "rightColor") } }
    @Published var otherColor = Color(red: 0.98, green: 0.72, blue: 0.2) { didSet { saveColor(otherColor, key: "otherColor") } }
    @Published var pointerShortcut = "⌘ ⌃ ⌥ P" { didSet { save() } }
    @Published var clickShortcut = "⌘ ⌃ ⌥ M" { didSet { save() } }
    @Published var zoomWidth: Double = 360 { didSet { save() } }
    @Published var zoomHeight: Double = 240 { didSet { save() } }
    @Published var zoomMagnification: Double = 2.0 { didSet { save() } }
    @Published var zoomShortcut = "⌘ ⌃ ⌥ Z" { didSet { save() } }
    @Published var annotationShortcut = "⌘ ⌃ ⌥ D" { didSet { save() } }
    @Published var drawingModeEnabled = false
    @Published var annotationLineWidth: Double = 4 { didSet { save() } }
    @Published var annotationColor = Color(red: 0.22, green: 0.22, blue: 0.22) { didSet { saveColor(annotationColor, key: "annotationColor") } }

    private let d = UserDefaults.standard
    init() {
        pointerEnabled = d.object(forKey: "pointerEnabled") as? Bool ?? pointerEnabled
        clickEnabled = d.object(forKey: "clickEnabled") as? Bool ?? clickEnabled
        linger = d.object(forKey: "linger") as? Double ?? linger
        keepLastDisplay = d.object(forKey: "keepLastDisplay") as? Bool ?? keepLastDisplay
        pointerSize = d.object(forKey: "pointerSize") as? Double ?? pointerSize
        pointerOpacity = d.object(forKey: "pointerOpacity") as? Double ?? pointerOpacity
        pointerColor = loadColor("pointerColor") ?? pointerColor
        pointerBlur = d.object(forKey: "pointerBlur") as? Double ?? pointerBlur
        pointerMagnification = d.object(forKey: "pointerMagnification") as? Bool ?? pointerMagnification
        pointerMagnificationAmount = d.object(forKey: "pointerMagnificationAmount") as? Double ?? pointerMagnificationAmount
        clickSize = d.object(forKey: "clickSize") as? Double ?? clickSize
        clickOpacity = d.object(forKey: "clickOpacity") as? Double ?? clickOpacity
        clickMagnification = d.object(forKey: "clickMagnification") as? Double ?? clickMagnification
        displayX = d.object(forKey: "displayX") as? Double ?? displayX
        displayY = d.object(forKey: "displayY") as? Double ?? displayY
        mouseIconSize = d.object(forKey: "mouseIconSize") as? Double ?? mouseIconSize
        keyFontSize = d.object(forKey: "keyFontSize") as? Double ?? keyFontSize
        keyFontName = d.string(forKey: "keyFontName") ?? keyFontName
        pointerShortcut = d.string(forKey: "pointerShortcut") ?? pointerShortcut
        clickShortcut = d.string(forKey: "clickShortcut") ?? clickShortcut
        zoomWidth = d.object(forKey: "zoomWidth") as? Double ?? zoomWidth
        zoomHeight = d.object(forKey: "zoomHeight") as? Double ?? zoomHeight
        zoomMagnification = d.object(forKey: "zoomMagnification") as? Double ?? zoomMagnification
        zoomShortcut = d.string(forKey: "zoomShortcut") ?? zoomShortcut
        annotationShortcut = d.string(forKey: "annotationShortcut") ?? annotationShortcut
        annotationLineWidth = d.object(forKey: "annotationLineWidth") as? Double ?? annotationLineWidth
        if clickShortcut == "⌘ ⇧ C" { clickShortcut = "⌘ ⇧ M" }
        if clickShortcut == "⌘ ⇧ M" { clickShortcut = "⌘ ⌃ ⌥ M" }
        if pointerShortcut == "⌘ ⇧ P" { pointerShortcut = "⌘ ⌃ ⌥ P" }
        if zoomShortcut == "⌘ ⇧ Z" { zoomShortcut = "⌘ ⌃ ⌥ Z" }
        let compactDrawingShortcut = annotationShortcut.replacingOccurrences(of: " ", with: "")
        if compactDrawingShortcut == "⌘⇧D" || compactDrawingShortcut == "⌘⌃⌥D" || compactDrawingShortcut == "⌘⌥R" { annotationShortcut = "⌘ ⌃ ⌥ D" }
        leftColor = loadColor("leftColor") ?? leftColor
        rightColor = loadColor("rightColor") ?? rightColor
        otherColor = loadColor("otherColor") ?? otherColor
        mouseBaseColor = loadColor("mouseBaseColor") ?? mouseBaseColor
        annotationColor = loadColor("annotationColor") ?? annotationColor
        applyUpdatedStartupDefaultsIfNeeded()
        applyFontStartupDefaultIfNeeded()
        applyPointerStartupDefaultsIfNeeded()
        if clickSize == 86 { clickSize = 115 }
    }
    private func applyUpdatedStartupDefaultsIfNeeded() {
        guard !d.bool(forKey: "clickkeyStartupDefaultsV2Applied") else { return }
        if mouseIconSize == 92 { mouseIconSize = 115 }
        if displayX == 0.5 { displayX = 0.08 }
        if displayY == 0.28 { displayY = 0.88 }
        if keyFontSize == 24 { keyFontSize = 64 }
        d.set(true, forKey: "clickkeyStartupDefaultsV2Applied")
    }
    private func applyFontStartupDefaultIfNeeded() {
        guard !d.bool(forKey: "clickkeyStartupFontV3Applied") else { return }
        if keyFontName == "SF Pro Rounded" { keyFontName = "Helvetica Neue" }
        d.set(true, forKey: "clickkeyStartupFontV3Applied")
    }
    private func applyPointerStartupDefaultsIfNeeded() {
        guard !d.bool(forKey: "clickkeyPointerStartupDefaultsV4Applied") else { return }
        pointerEnabled = false
        pointerMagnification = false
        pointerBlur = 0
        d.set(true, forKey: "clickkeyPointerStartupDefaultsV4Applied")
    }
    private func save() {
        ["pointerEnabled": pointerEnabled, "clickEnabled": clickEnabled, "linger": linger, "keepLastDisplay": keepLastDisplay, "pointerSize": pointerSize, "pointerOpacity": pointerOpacity, "pointerBlur": pointerBlur, "pointerMagnification": pointerMagnification, "pointerMagnificationAmount": pointerMagnificationAmount, "clickSize": clickSize, "clickOpacity": clickOpacity, "clickMagnification": clickMagnification, "displayX": displayX, "displayY": displayY, "mouseIconSize": mouseIconSize, "keyFontSize": keyFontSize, "keyFontName": keyFontName, "pointerShortcut": pointerShortcut, "clickShortcut": clickShortcut, "zoomWidth": zoomWidth, "zoomHeight": zoomHeight, "zoomMagnification": zoomMagnification, "zoomShortcut": zoomShortcut, "annotationShortcut": annotationShortcut, "annotationLineWidth": annotationLineWidth].forEach { d.set($0.value, forKey: $0.key) }
    }
    private func saveColor(_ color: Color, key: String) { if let data = try? NSKeyedArchiver.archivedData(withRootObject: NSColor(color), requiringSecureCoding: false) { d.set(data, forKey: key) } }
    private func loadColor(_ key: String) -> Color? { guard let data = d.data(forKey: key), let c = try? NSKeyedUnarchiver.unarchivedObject(ofClass: NSColor.self, from: data) else { return nil }; return Color(c) }
}
