# ClickView

ClickView displays mouse clicks, keyboard input, pointer effects, and related visual feedback for demonstrations, tutorials, and recorded workflows.

This repository contains separate platform implementations:

- `macOS/ClickView.xcodeproj` and `macOS/ClickView/` — the macOS application.
- `Windows/ClickView.Windows/` — the Windows WPF/.NET application.
- `macOS/Maya/` — the macOS Maya bridge.
- `macOS/ZBrush/` — the macOS ZBrush bridge and probe scripts.

## Features

### macOS

- Menu bar application with a preferences window and enable/disable controls.
- Global keyboard and mouse monitoring for displaying modifier-aware keystrokes and mouse clicks.
- Combined movable display group for keyboard and mouse feedback.
- Configurable display position, opacity, linger time, or persistent display until the next event.
- Adjustable keyboard font, font size, mouse graphic size, and mouse graphic magnification.
- Distinct left, right, and other mouse-button states with configurable colors.
- Pointer effect with configurable shortcut, size, color, opacity, blur, and cursor magnification.
- Rectangular Zoom View with configurable width, height, magnification, and shortcut.
- Screen Drawing overlay with configurable shortcut, stroke color, and line width.
- Settings saved locally through macOS user preferences.
- Optional macOS-only Maya and ZBrush bridge scripts.

Default macOS shortcuts:

- `⌘ ⌃ ⌥ P` — toggle pointer effect
- `⌘ ⌃ ⌥ M` — toggle mouse-click effects
- `⌘ ⌃ ⌥ Z` — toggle Zoom View
- `⌘ ⌃ ⌥ D` — toggle Screen Drawing

### Windows

- WPF/.NET 8 desktop application with a system-tray menu.
- Transparent, always-on-top, click-through overlay.
- Global low-level keyboard and mouse hooks with modifier-aware event display.
- Shared mouse-click and keystroke display group with configurable position, opacity, linger behavior, font size, and mouse graphic size.
- Pointer effect with configurable size, color, opacity, blur, magnification, and shortcut.
- Mouse-click effect with configurable graphic size, color, magnification, and shortcut.
- Live rectangular Zoom View with configurable size, magnification, and shortcut.
- Screen Drawing mode with configurable stroke color, width, and shortcut.
- Preferences tabs for Overview, Pointer, Mouse Clicks, Keyboard, Zoom View, and Screen Drawing.
- Per-user settings saved under `%APPDATA%\\ClickView\\settings.json`.

Default Windows shortcuts:

- `Ctrl+Alt+Shift+P` — toggle pointer effect
- `Ctrl+Alt+Shift+M` — toggle mouse-click effects
- `Ctrl+Alt+Shift+Z` — toggle Zoom View
- `Ctrl+Alt+Shift+D` — toggle Screen Drawing

## macOS screenshots

<p align="center">
  <img src="docs/screenshots/clickview-overview.png" alt="ClickView overview settings" width="450">
  <img src="docs/screenshots/clickview-pointer.png" alt="ClickView pointer settings" width="450">
</p>
<p align="center">
  <img src="docs/screenshots/clickview-mouse-click.png" alt="ClickView mouse click settings" width="450">
  <img src="docs/screenshots/clickview-keyboard.png" alt="ClickView keyboard settings" width="450">
</p>
<p align="center">
  <img src="docs/screenshots/clickview-zoom-view.png" alt="ClickView zoom view settings" width="450">
  <img src="docs/screenshots/clickview-screen-draw.png" alt="ClickView screen drawing settings" width="450">
</p>

## Windows screenshots

<p align="center">
  <img src="docs/screenshots/windows/clickview-windows-overview.png" alt="ClickView for Windows overview" width="450">
  <img src="docs/screenshots/windows/clickview-windows-pointer.png" alt="ClickView for Windows pointer settings" width="450">
</p>
<p align="center">
  <img src="docs/screenshots/windows/clickview-windows-mouse-clicks.png" alt="ClickView for Windows mouse click settings" width="450">
  <img src="docs/screenshots/windows/clickview-windows-keyboard.png" alt="ClickView for Windows keyboard settings" width="450">
</p>
<p align="center">
  <img src="docs/screenshots/windows/clickview-windows-zoom.png" alt="ClickView for Windows zoom settings" width="450">
  <img src="docs/screenshots/windows/clickview-windows-screen-draw.png" alt="ClickView for Windows screen drawing settings" width="450">
</p>

## Ownership and attribution

Copyright © 2026 Dane Picard. ClickView and the included platform implementations are authored and maintained by Dane Picard.

## AI-assisted development

ClickView was developed with assistance from AI tools for software design, implementation, debugging, documentation, and repository organization. Dane Picard directed the project, reviewed the generated and modified work, and is responsible for the final source code, releases, and distribution decisions.

macOS releases distributed from this repository are signed by Dane Picard. Signing certificates, private keys, provisioning profiles, and other signing secrets are never included in the repository.

## Distribution

ClickView is distributed through GitHub source releases and GitHub Releases. It is not distributed through the Apple App Store.

Release artifacts should be clearly labeled by platform:

- `ClickView-macOS-<version>.zip`
- `ClickView-Windows-<version>.zip`

The macOS release should be signed and notarized before upload when a Gatekeeper-friendly download is desired. Windows release signing is separate and requires a Windows code-signing certificate; no certificate or private key belongs in this repository.

## macOS build

Open `macOS/ClickView.xcodeproj` in Xcode and build the `ClickView` target. The application may require the macOS permissions described by its in-app settings and system prompts, including Accessibility and Screen Recording when those features are enabled.

Accessibility and Input Monitoring are needed for global keyboard and mouse monitoring. Screen Recording is requested when Zoom View is activated.

## Windows build

Open `Windows/ClickView.Windows/ClickView.Windows.csproj` or `Windows/ClickView.Windows/ClickView.Windows.slnx` in Visual Studio with the .NET 8 Windows Desktop workload installed. See [`Windows/ClickView.Windows/README.md`](Windows/ClickView.Windows/README.md) for the Windows feature list and build notes.

## Bridges

The Maya and ZBrush bridge files are macOS-only supplemental integrations. They communicate with ClickView over localhost and do not change the Windows application. Setup instructions are maintained in [`macOS/Maya/`](macOS/Maya/) and [`macOS/ZBrush/`](macOS/ZBrush/).
