import SwiftUI

private enum PreferencePage: Hashable { case overview, pointer, clicks, keyboard, zoom, drawing }

struct ContentView: View {
    @EnvironmentObject private var s: SettingsStore
    @State private var selection: PreferencePage? = .overview
    var body: some View {
        NavigationSplitView {
            List(selection: $selection) {
                Label("Overview", systemImage: "cursorarrow.motionlines").tag(PreferencePage.overview)
                Label("Pointer", systemImage: "cursorarrow").tag(PreferencePage.pointer)
                Label("Mouse Clicks", systemImage: "computermouse").tag(PreferencePage.clicks)
                Label("Keyboard", systemImage: "keyboard").tag(PreferencePage.keyboard)
                Label("Zoom View", systemImage: "viewfinder.rectangular").tag(PreferencePage.zoom)
                Label("Screen Drawing", systemImage: "pencil.line").tag(PreferencePage.drawing)
            }.listStyle(.sidebar).navigationTitle("ClickView")
        } detail: {
            switch selection ?? .overview {
            case .overview: OverviewPage()
            case .pointer: PointerPage()
            case .clicks: ClicksPage()
            case .keyboard: KeyboardPage()
            case .zoom: ZoomPage()
            case .drawing: DrawingPage()
            }
        }
        .navigationSplitViewColumnWidth(min: 190, ideal: 215, max: 260)
        .frame(minWidth: 760, minHeight: 620)
    }
}

private struct OverviewPage: View {
    @EnvironmentObject private var s: SettingsStore
    var body: some View { Form {
        Section("Display group position") {
            Text("Drag the preview to place the combined mouse and keyboard display anywhere on the screen.").foregroundStyle(.secondary)
            PositionPreview(x: $s.displayX, y: $s.displayY)
            Text("Horizontal \(Int(s.displayX * 100))% · Vertical \(Int(s.displayY * 100))%").font(.caption).foregroundStyle(.secondary)
            LabeledContent("Mouse icon size") { Slider(value: $s.clickSize, in: 40...220); Text("\(Int(s.clickSize)) px") }
        }
        Section("Quick controls") {
            Toggle("Show pointer effect", isOn: $s.pointerEnabled)
            Toggle("Show click effects", isOn: $s.clickEnabled)
            Toggle("Linger until next event", isOn: $s.keepLastDisplay)
            LabeledContent("Display linger") { Slider(value: $s.linger, in: 0.2...4).disabled(s.keepLastDisplay); Text(s.keepLastDisplay ? "Until next event" : String(format: "%.1fs", s.linger)) }
            LabeledContent("Display window opacity") { Slider(value: $s.clickOpacity, in: 0...1); Text("\(Int(s.clickOpacity * 100))%") }
        }
    }.formStyle(.grouped).padding(.top, 8) }
}

private struct PositionPreview: View {
    @Binding var x: Double
    @Binding var y: Double
    var body: some View { GeometryReader { geo in
        ZStack {
            RoundedRectangle(cornerRadius: 10).fill(.quaternary).overlay(RoundedRectangle(cornerRadius: 10).stroke(.secondary.opacity(0.35)))
            VStack(spacing: 2) { Text("Display group").font(.caption2); Text("drag me").font(.caption2).foregroundStyle(.secondary) }.padding(10).background(.background, in: RoundedRectangle(cornerRadius: 8)).shadow(radius: 3).position(x: geo.size.width * x, y: geo.size.height * y)
        }.contentShape(Rectangle()).gesture(DragGesture().onChanged { value in
            x = min(0.92, max(0.08, value.location.x / geo.size.width)); y = min(0.88, max(0.12, value.location.y / geo.size.height))
        })
    }.frame(height: 180) }
}

private struct PointerPage: View {
    @EnvironmentObject private var s: SettingsStore
    var body: some View { Form {
        Section("Pointer effect") { Toggle("Show pointer effect", isOn: $s.pointerEnabled); TextField("Toggle shortcut", text: $s.pointerShortcut); Text("Default: ⌘ ⌃ ⌥ P").font(.caption).foregroundStyle(.secondary) }
        Section("Appearance") {
            LabeledContent("Size") { Slider(value: $s.pointerSize, in: 12...200); Text("\(Int(s.pointerSize)) px") }
            ColorPicker("Pointer color", selection: $s.pointerColor)
            LabeledContent("Opacity") { Slider(value: $s.pointerOpacity, in: 0...1); Text("\(Int(s.pointerOpacity * 100))%") }
            LabeledContent("Blur") { Slider(value: $s.pointerBlur, in: 0...24); Text("\(Int(s.pointerBlur)) px") }
            Toggle("Magnify around cursor", isOn: $s.pointerMagnification)
            Text("Magnification is active only when Show pointer effect is enabled.").font(.caption).foregroundStyle(.secondary)
            LabeledContent("Magnification") { Slider(value: $s.pointerMagnificationAmount, in: 1...3); Text(String(format: "%.1fx", s.pointerMagnificationAmount)) }
        }
    }.formStyle(.grouped).padding(.top, 8) }
}

private struct ClicksPage: View {
    @EnvironmentObject private var s: SettingsStore
    var body: some View { Form {
        Section("Mouse clicks") { Toggle("Show click effects", isOn: $s.clickEnabled); TextField("Toggle shortcut", text: $s.clickShortcut); Text("Default: ⌘ ⌃ ⌥ M").font(.caption).foregroundStyle(.secondary) }
        Section("Display graphic") {
            Text("The mouse graphic appears inside the same movable group as the keystrokes.").foregroundStyle(.secondary)
            Toggle("Linger until next event", isOn: $s.keepLastDisplay)
            Text("The current keystroke or mouse display stays visible until a new event replaces it.").font(.caption).foregroundStyle(.secondary)
            LabeledContent("Mouse icon size") { Slider(value: $s.clickSize, in: 40...220); Text("\(Int(s.clickSize)) px") }
            LabeledContent("Magnification") { Slider(value: $s.clickMagnification, in: 0.6...2.5); Text(String(format: "%.1fx", s.clickMagnification)) }
        }
        Section("Mouse icon colors") {
            ColorPicker("Unpressed buttons", selection: $s.mouseBaseColor)
            Text("The pressed button is automatically rendered 50% darker. The bundled mouse SVG is recolored at runtime.").font(.caption).foregroundStyle(.secondary)
        }
    }.formStyle(.grouped).padding(.top, 8) }
}

private struct KeyboardPage: View {
    @EnvironmentObject private var s: SettingsStore
    var body: some View { Form {
        Section("Keyboard display") {
            Text("Modifier keys and the key pressed with them are shown as one chord, for example ⌘⇧M or ⌃⌥Delete.").foregroundStyle(.secondary)
            Text("Keystrokes appear in the same movable display group as mouse clicks.")
            LabeledContent("Font size") { Slider(value: $s.keyFontSize, in: 12...64); Text("\(Int(s.keyFontSize)) pt") }
            Picker("Font", selection: $s.keyFontName) { ForEach(["SF Pro Rounded", "Avenir Next", "Menlo", "Helvetica Neue", "Georgia"], id: \.self) { Text($0).font(.custom($0, size: 14)).tag($0) } }
        }
        Section("Shortcuts") {
            TextField("Pointer toggle", text: $s.pointerShortcut)
            TextField("Click toggle", text: $s.clickShortcut)
            Text("Default shortcuts: pointer ⌘ ⌃ ⌥ P and clicks ⌘ ⌃ ⌥ M.").font(.caption).foregroundStyle(.secondary)
        }
    }.formStyle(.grouped).padding(.top, 8) }
}

private struct ZoomPage: View {
    @EnvironmentObject private var s: SettingsStore
    var body: some View { Form {
        Section("Zoom view") {
            Text("Toggle the rectangular zoom view with the shortcut. It magnifies the screen area beneath the mouse pointer.").foregroundStyle(.secondary)
            TextField("Toggle shortcut", text: $s.zoomShortcut)
            Text("Default: ⌘ ⌃ ⌥ Z").font(.caption).foregroundStyle(.secondary)
        }
        Section("Size and magnification") {
            LabeledContent("Width") { Slider(value: $s.zoomWidth, in: 180...720); Text("\(Int(s.zoomWidth)) px") }
            LabeledContent("Height") { Slider(value: $s.zoomHeight, in: 120...520); Text("\(Int(s.zoomHeight)) px") }
            LabeledContent("Magnification") { Slider(value: $s.zoomMagnification, in: 1.25...6); Text(String(format: "%.2fx", s.zoomMagnification)) }
        }
        Section("Permission") {
            Text("Screen Recording permission is requested only when Zoom View is activated. Capture stops and the captured image is cleared when Zoom View is turned off. Input Monitoring permission is still required for the global shortcut and mouse tracking.").font(.caption).foregroundStyle(.secondary)
        }
    }.formStyle(.grouped).padding(.top, 8) }
}

private struct DrawingPage: View {
    @EnvironmentObject private var s: SettingsStore
    var body: some View { Form {
        Section("Screen drawing overlay") {
            Toggle("Drawing mode", isOn: $s.drawingModeEnabled)
            TextField("Drawing shortcut", text: $s.annotationShortcut)
            Text("Default: ⌘ ⌃ ⌥ D").font(.caption).foregroundStyle(.secondary)
            Text("Press the shortcut to begin drawing. Drag with the left mouse button to draw over the screen. Press the same shortcut again to erase the drawing and exit drawing mode.").font(.caption).foregroundStyle(.secondary)
        }
        Section("Appearance") {
            ColorPicker("Stroke color", selection: $s.annotationColor)
            LabeledContent("Stroke size") {
                Slider(value: $s.annotationLineWidth, in: 1...16)
                Text("\(Int(s.annotationLineWidth)) px")
            }
        }
    }.formStyle(.grouped).padding(.top, 8) }
}
