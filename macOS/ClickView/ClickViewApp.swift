import SwiftUI
import AppKit

@main
struct ClickViewApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @StateObject private var settings = SettingsStore.shared

    var body: some Scene {
        WindowGroup("ClickView", id: "main") {
            ContentView()
                .environmentObject(settings)
                .frame(minWidth: 760, minHeight: 620)
        }
        .windowResizability(.contentSize)
        MenuBarExtra {
            MenuBarMenu()
                .environmentObject(settings)
        } label: {
            Image(systemName: "cursorarrow.click.2")
        }
        .menuBarExtraStyle(.menu)
    }
}

private struct MenuBarMenu: View {
    @EnvironmentObject private var settings: SettingsStore
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        Button("Preferences…") {
            openWindow(id: "main")
            NSApp.activate(ignoringOtherApps: true)
        }
        Button(settings.appEnabled ? "Disable ClickView" : "Enable ClickView") {
            settings.appEnabled.toggle()
        }
        Divider()
        Button("Quit ClickView") { NSApplication.shared.terminate(nil) }
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    static weak var shared: AppDelegate?
    private var monitor: InputMonitor?
    private var overlay: OverlayController?
    private var bridge: BridgeServer?
    private var settings: SettingsStore?
    private var preferencesWindow: NSWindow?

    override init() {
        super.init()
        Self.shared = self
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        let store = SettingsStore.shared
        settings = store
        let model = OverlayModel(settings: store)
        overlay = OverlayController(model: model)
        bridge = BridgeServer(model: model)
        bridge?.start()
        monitor = InputMonitor(settings: store, model: model)
        monitor?.start()
    }

    func applicationWillTerminate(_ notification: Notification) {
        monitor?.stop()
        overlay?.close()
        bridge?.stop()
    }

    @MainActor
    func showPreferences() {
        let store = settings ?? SettingsStore.shared

        if let window = preferencesWindow {
            if window.isMiniaturized { window.deminiaturize(nil) }
            NSApp.activate(ignoringOtherApps: true)
            window.makeKeyAndOrderFront(nil)
            window.orderFrontRegardless()
            return
        }

        let content = ContentView()
            .environmentObject(store)
            .frame(width: 720, height: 540)
        let window = NSWindow(contentViewController: NSHostingController(rootView: content))
        window.title = "ClickView Preferences"
        window.styleMask = [.titled, .closable, .miniaturizable, .resizable]
        window.isReleasedWhenClosed = false
        window.level = .floating
        window.collectionBehavior = [.moveToActiveSpace, .fullScreenAuxiliary]
        window.setContentSize(NSSize(width: 720, height: 540))
        window.center()
        preferencesWindow = window
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
        window.orderFrontRegardless()
    }
}
