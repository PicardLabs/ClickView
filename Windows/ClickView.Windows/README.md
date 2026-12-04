# ClickView for Windows

This is the Windows rewrite of ClickView. It is a separate WPF/.NET project and does not modify the macOS Xcode project.

## Current milestone

- Transparent, always-on-top, click-through overlay
- Global low-level keyboard and mouse hooks
- Modifier-aware keyboard and mouse event display
- Shared mouse-click and keystroke display group
- Scalable vector mouse graphic with configurable colors and click states
- Preferences window with Overview, Pointer, Mouse Clicks, Keyboard, Zoom View, and Screen Drawing tabs
- System-tray menu with enable/disable, minimize/restore preferences, and quit commands
- Live rectangular screen magnifier and circular pointer magnifier
- Screen drawing mode with an input-blocking drawing overlay
- Global shortcuts:
  - `Ctrl+Alt+Shift+Z` — toggle Zoom View
  - `Ctrl+Alt+Shift+D` — toggle Screen Drawing
  - `Ctrl+Alt+Shift+P` — pointer toggle
  - `Ctrl+Alt+Shift+M` — click toggle
- Per-user JSON settings under `%APPDATA%\ClickView\settings.json`

## Build

Open `ClickView.Windows.csproj` or `ClickView.Windows.slnx` in Visual Studio 2026 with the .NET 8 Windows Desktop workload installed.

The project targets `net8.0-windows`, uses WPF and Windows Forms for the desktop UI and tray integration, and is configured as a Windows executable.

Build from the command line with:

```powershell
dotnet build ClickView.Windows.csproj --configuration Debug
```
