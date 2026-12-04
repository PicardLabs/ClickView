using System.Runtime.InteropServices;
using System.Windows;
using System.Windows.Interop;

namespace ClickView.Windows;

public sealed class InputMonitor : IDisposable
{
    private const int WhKeyboardLl = 13;
    private const int WhMouseLl = 14;
    private const int WmKeyDown = 0x0100;
    private const int WmSysKeyDown = 0x0104;
    private const int WmLButtonDown = 0x0201;
    private const int WmRButtonDown = 0x0204;
    private const int WmMButtonDown = 0x0207;
    private const int WmMouseMove = 0x0200;
    private const int WmLButtonUp = 0x0202;
    private const int WmRButtonUp = 0x0205;
    private const int WmMButtonUp = 0x0208;
    private const int WmMouseWheel = 0x020A;
    private const int WmXButtonDown = 0x020B;
    private const int WmXButtonUp = 0x020C;
    private const int WmHotKey = 0x0312;
    private const uint ModAlt = 0x0001;
    private const uint ModControl = 0x0002;
    private const uint ModShift = 0x0004;
    private const int VkShift = 0x10;
    private const int VkControl = 0x11;
    private const int VkMenu = 0x12;
    private const int VkLWin = 0x5B;
    private const int VkRWin = 0x5C;

    private readonly Settings settings;
    private readonly OverlayWindow overlay;
    private readonly MainWindow preferences;
    private readonly HookProc keyboardProc;
    private readonly HookProc mouseProc;
    private IntPtr keyboardHook;
    private IntPtr mouseHook;
    private HwndSource? windowSource;
    private IntPtr windowHandle;

    public InputMonitor(Settings settings, OverlayWindow overlay, MainWindow preferences)
    {
        this.settings = settings;
        this.overlay = overlay;
        this.preferences = preferences;
        keyboardProc = KeyboardCallback;
        mouseProc = MouseCallback;
    }

    public void Start()
    {
        using var process = System.Diagnostics.Process.GetCurrentProcess();
        using var module = process.MainModule!;
        var moduleHandle = GetModuleHandle(module.ModuleName);
        keyboardHook = SetWindowsHookEx(WhKeyboardLl, keyboardProc, moduleHandle, 0);
        mouseHook = SetWindowsHookEx(WhMouseLl, mouseProc, moduleHandle, 0);

        windowHandle = new WindowInteropHelper(preferences).EnsureHandle();
        windowSource = HwndSource.FromHwnd(windowHandle);
        windowSource?.AddHook(WindowHook);
        var modifiers = ModControl | ModAlt | ModShift;
        RegisterHotKey(windowHandle, 1, modifiers, (uint)'Z');
        RegisterHotKey(windowHandle, 2, modifiers, (uint)'D');
        RegisterHotKey(windowHandle, 3, modifiers, (uint)'P');
        RegisterHotKey(windowHandle, 4, modifiers, (uint)'M');
    }

    private IntPtr KeyboardCallback(int code, IntPtr wParam, IntPtr lParam)
    {
        if (code >= 0 && settings.AppEnabled && (wParam == (IntPtr)WmKeyDown || wParam == (IntPtr)WmSysKeyDown))
        {
            var key = Marshal.ReadInt32(lParam);
            if (IsModifierKey(key)) return CallNextHookEx(keyboardHook, code, wParam, lParam);
            var modifiers = ModifierText();
            if (!IsShortcutKey(key)) overlay.ShowEvent(modifiers + KeyName((uint)key));
        }
        return CallNextHookEx(keyboardHook, code, wParam, lParam);
    }

    private IntPtr MouseCallback(int code, IntPtr wParam, IntPtr lParam)
    {
        if (code >= 0 && settings.AppEnabled)
        {
            if (settings.DrawingMode)
            {
                return CallNextHookEx(mouseHook, code, wParam, lParam);
            }

            if (wParam == (IntPtr)WmMouseMove || wParam == (IntPtr)WmLButtonDown || wParam == (IntPtr)WmRButtonDown || wParam == (IntPtr)WmMButtonDown)
            {
                var mouseData = Marshal.PtrToStructure<MSLLHOOKSTRUCT>(lParam);
                if (settings.ShowPointer) overlay.SetPointerPosition(mouseData.pt.X, mouseData.pt.Y);
            }

            if (settings.DrawingMode) return CallNextHookEx(mouseHook, code, wParam, lParam);
            var label = wParam.ToInt32() switch { WmLButtonDown => "Left Click", WmRButtonDown => "Right Click", WmMButtonDown => "Middle Click", _ => null };
            if (label is not null && settings.ShowClicks)
            {
                var button = label == "Left Click" ? "L" : label == "Right Click" ? "R" : "M";
                overlay.ShowClick(button, ModifierText());
            }
        }
        return CallNextHookEx(mouseHook, code, wParam, lParam);
    }

    private static string ModifierText()
    {
        var result = "";
        if ((GetAsyncKeyState(VkLWin) & 0x8000) != 0 || (GetAsyncKeyState(VkRWin) & 0x8000) != 0) result += "⊞";
        if ((GetAsyncKeyState(VkControl) & 0x8000) != 0) result += "⌃";
        if ((GetAsyncKeyState(VkMenu) & 0x8000) != 0) result += "⌥";
        if ((GetAsyncKeyState(VkShift) & 0x8000) != 0) result += "⇧";
        return result;
    }

    private static bool HasShortcutModifiers() =>
        (GetAsyncKeyState(VkControl) & 0x8000) != 0 &&
        (GetAsyncKeyState(VkMenu) & 0x8000) != 0 &&
        (GetAsyncKeyState(VkShift) & 0x8000) != 0;

    private static bool IsShortcutKey(int key) =>
        (key == 'Z' || key == 'D' || key == 'P' || key == 'M') && HasShortcutModifiers();

    private static bool IsModifierKey(int key) => key is
        VkShift or VkControl or VkMenu or VkLWin or VkRWin or
        0xA0 or 0xA1 or 0xA2 or 0xA3 or 0xA4 or 0xA5;

    private IntPtr WindowHook(IntPtr hwnd, int message, IntPtr wParam, IntPtr lParam, ref bool handled)
    {
        if (message == WmHotKey && settings.AppEnabled)
        {
            HandleShortcut(wParam.ToInt32());
            handled = true;
        }
        return IntPtr.Zero;
    }

    private void HandleShortcut(int id)
    {
        switch (id)
        {
            case 1:
                settings.ZoomEnabled = !settings.ZoomEnabled;
                settings.Save();
                overlay.SetZoomMode(settings.ZoomEnabled);
                preferences.RefreshToggleStates();
                break;
            case 2:
                settings.DrawingMode = !settings.DrawingMode;
                settings.Save();
                App.SetDrawingMode(settings.DrawingMode);
                overlay.ShowEvent(settings.DrawingMode ? "Drawing" : "Drawing Off");
                preferences.RefreshToggleStates();
                break;
            case 3:
                settings.ShowPointer = !settings.ShowPointer;
                settings.Save();
                overlay.SetPointerVisible(settings.ShowPointer);
                overlay.ShowEvent(settings.ShowPointer ? "Pointer On" : "Pointer Off");
                preferences.RefreshToggleStates();
                break;
            case 4:
                settings.ShowClicks = !settings.ShowClicks;
                settings.Save();
                overlay.ShowEvent(settings.ShowClicks ? "Clicks On" : "Clicks Off");
                preferences.RefreshToggleStates();
                break;
        }
    }

    private static string KeyName(uint key) => key switch
    {
        0x08 => "Backspace", 0x09 => "Tab", 0x0D => "Enter", 0x1B => "Esc",
        0x20 => "Space", 0x21 => "PageUp", 0x22 => "PageDown", 0x23 => "End", 0x24 => "Home",
        0x25 => "Left", 0x26 => "Up", 0x27 => "Right", 0x28 => "Down", 0x2E => "Delete",
        >= 0x30 and <= 0x39 => ((char)key).ToString(), >= 0x41 and <= 0x5A => ((char)key).ToString(), _ => $"Key {key}"
    };

    public void Dispose()
    {
        if (windowHandle != IntPtr.Zero)
        {
            for (var id = 1; id <= 4; id++) UnregisterHotKey(windowHandle, id);
        }
        windowSource?.RemoveHook(WindowHook);
        windowSource = null;
        if (keyboardHook != IntPtr.Zero) UnhookWindowsHookEx(keyboardHook);
        if (mouseHook != IntPtr.Zero) UnhookWindowsHookEx(mouseHook);
        keyboardHook = IntPtr.Zero; mouseHook = IntPtr.Zero;
    }

    private delegate IntPtr HookProc(int code, IntPtr wParam, IntPtr lParam);
    [DllImport("user32.dll", SetLastError = true)] private static extern IntPtr SetWindowsHookEx(int idHook, HookProc lpfn, IntPtr hMod, uint threadId);
    [DllImport("user32.dll", SetLastError = true)] private static extern bool UnhookWindowsHookEx(IntPtr hhk);
    [DllImport("user32.dll")] private static extern IntPtr CallNextHookEx(IntPtr hhk, int nCode, IntPtr wParam, IntPtr lParam);
    [DllImport("kernel32.dll", CharSet = CharSet.Unicode)] private static extern IntPtr GetModuleHandle(string? lpModuleName);
    [DllImport("user32.dll")] private static extern short GetAsyncKeyState(int vKey);
    [DllImport("user32.dll", SetLastError = true)] private static extern bool RegisterHotKey(IntPtr hWnd, int id, uint fsModifiers, uint vk);
    [DllImport("user32.dll", SetLastError = true)] private static extern bool UnregisterHotKey(IntPtr hWnd, int id);

    [StructLayout(LayoutKind.Sequential)]
    private struct MSLLHOOKSTRUCT
    {
        public POINT pt;
        public uint mouseData;
        public uint flags;
        public uint time;
        public IntPtr dwExtraInfo;
    }

    [StructLayout(LayoutKind.Sequential)]
    private struct POINT
    {
        public int X;
        public int Y;
    }
}
