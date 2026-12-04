using System.Windows;
using Forms = System.Windows.Forms;
using DrawingSystemIcons = System.Drawing.SystemIcons;

namespace ClickView.Windows;

public partial class App : System.Windows.Application
{
    internal static Settings Settings { get; } = Settings.Load();
    internal static OverlayWindow? Overlay { get; private set; }
    internal static InputMonitor? Input { get; private set; }
    internal static MainWindow? Preferences { get; private set; }
    internal static DrawingWindow? Drawing { get; private set; }
    internal static Forms.NotifyIcon? TrayIcon { get; private set; }
    private static Forms.ToolStripMenuItem? toggleMenuItem;
    private static Forms.ToolStripMenuItem? preferencesMenuItem;
    private static bool shuttingDown;

    protected override void OnStartup(StartupEventArgs e)
    {
        base.OnStartup(e);
        Preferences = new MainWindow(Settings);
        MainWindow = Preferences;
        Preferences.Show();
        CreateTrayIcon();
        Overlay = new OverlayWindow(Settings);
        Overlay.Show();
        Settings.DrawingMode = false;
        Input = new InputMonitor(Settings, Overlay, Preferences);
        Input.Start();
    }

    protected override void OnExit(ExitEventArgs e)
    {
        Input?.Dispose();
        Drawing?.Close();
        Overlay?.Close();
        Preferences?.Close();
        if (TrayIcon is not null)
        {
            TrayIcon.Visible = false;
            TrayIcon.ContextMenuStrip?.Dispose();
            TrayIcon.Dispose();
            TrayIcon = null;
        }
        base.OnExit(e);
    }

    internal static void Quit()
    {
        if (shuttingDown) return;
        shuttingDown = true;
        Current.Shutdown(0);
    }

    internal static void SetDrawingMode(bool enabled)
    {
        Settings.DrawingMode = enabled;
        if (enabled)
        {
            Drawing ??= new DrawingWindow(Settings);
            Drawing.Show();
            Drawing.Activate();
        }
        else
        {
            Drawing?.Close();
            Drawing = null;
        }
    }

    private static void CreateTrayIcon()
    {
        var menu = new Forms.ContextMenuStrip();
        preferencesMenuItem = new Forms.ToolStripMenuItem("Open Preferences");
        preferencesMenuItem.Click += (_, _) =>
        {
            if (Preferences?.WindowState == WindowState.Minimized)
            {
                Preferences.Show();
                Preferences.WindowState = WindowState.Normal;
                Preferences.Activate();
            }
            else
            {
                Preferences!.WindowState = WindowState.Minimized;
            }
            UpdateTrayMenu();
        };
        menu.Items.Add(preferencesMenuItem);
        toggleMenuItem = new Forms.ToolStripMenuItem();
        toggleMenuItem.Click += (_, _) =>
        {
            Settings.AppEnabled = !Settings.AppEnabled;
            Settings.Save();
            UpdateTrayMenu();
        };
        menu.Items.Add(toggleMenuItem);
        menu.Items.Add(new Forms.ToolStripSeparator());
        menu.Items.Add("Quit ClickView", null, (_, _) => Quit());

        TrayIcon = new Forms.NotifyIcon
        {
            Icon = DrawingSystemIcons.Application,
            Text = "ClickView",
            ContextMenuStrip = menu,
            Visible = true
        };
        TrayIcon.DoubleClick += (_, _) =>
        {
            Preferences?.Show();
            Preferences!.WindowState = WindowState.Normal;
            Preferences?.Activate();
        };
        Preferences!.StateChanged += (_, _) => UpdateTrayMenu();
        UpdateTrayMenu();
    }

    private static void UpdateTrayMenu()
    {
        if (toggleMenuItem is not null) toggleMenuItem.Text = Settings.AppEnabled ? "Disable ClickView" : "Enable ClickView";
        if (preferencesMenuItem is not null)
            preferencesMenuItem.Text = Preferences?.WindowState == WindowState.Minimized ? "Restore Preferences" : "Minimize Preferences";
    }
}
