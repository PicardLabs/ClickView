using System.Text.Json;
using System.Text.Json.Serialization;
using System.IO;

namespace ClickView.Windows;

public sealed class Settings
{
    public bool AppEnabled { get; set; } = true;
    public bool ShowPointer { get; set; }
    public bool PointerStartupDefaultApplied { get; set; }
    public bool DisplaySizingMigrationApplied { get; set; }
    public bool DisplaySizingProportionV2Applied { get; set; }
    public bool ShowClicks { get; set; } = true;
    public bool KeepLastDisplay { get; set; }
    [JsonIgnore]
    public bool DrawingMode { get; set; }
    [JsonIgnore]
    public bool ZoomEnabled { get; set; }
    public double DrawingStrokeSize { get; set; } = 4;
    public string DrawingStrokeColor { get; set; } = "#4A4A4A";
    public double LingerSeconds { get; set; } = 0.85;
    public double DisplayOpacity { get; set; } = 0.9;
    public double DisplayX { get; set; } = 0.08;
    public double DisplayY { get; set; } = 0.88;
    public double FontSize { get; set; } = 60;
    public double PointerSize { get; set; } = 44;
    public string PointerColor { get; set; } = "#FFFFFF";
    public double PointerOpacity { get; set; } = 0.82;
    public double PointerBlur { get; set; }
    public bool PointerMagnification { get; set; }
    public double PointerMagnificationAmount { get; set; } = 1.35;
    public double MouseIconSize { get; set; } = 75;
    public double ClickMagnification { get; set; } = 1.0;
    public string MouseBaseColor { get; set; } = "#65C0C5";
    public string PointerShortcut { get; set; } = "Ctrl + Alt + Shift + P";
    public string ClickShortcut { get; set; } = "Ctrl + Alt + Shift + M";
    public string ZoomShortcut { get; set; } = "Ctrl + Alt + Shift + Z";
    public string DrawingShortcut { get; set; } = "Ctrl + Alt + Shift + D";
    public double ZoomWidth { get; set; } = 360;
    public double ZoomHeight { get; set; } = 240;
    public double ZoomMagnification { get; set; } = 2.0;
    public string KeyFontName { get; set; } = "Segoe UI";
    public string FontFamily { get; set; } = "Segoe UI";

    private static string FilePath => Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.ApplicationData), "ClickView", "settings.json");

    public static Settings Load()
    {
        try
        {
            var settings = JsonSerializer.Deserialize<Settings>(File.ReadAllText(FilePath)) ?? new Settings();
            if (!settings.PointerStartupDefaultApplied)
            {
                settings.ShowPointer = false;
                settings.PointerStartupDefaultApplied = true;
                settings.Save();
            }
            if (!settings.DisplaySizingMigrationApplied)
            {
                if (settings.FontSize == 64 && settings.MouseIconSize == 115) settings.FontSize = 92;
                settings.DisplaySizingMigrationApplied = true;
                settings.Save();
            }
            if (!settings.DisplaySizingProportionV2Applied)
            {
                if (settings.FontSize == 92 && settings.MouseIconSize == 115)
                {
                    settings.FontSize = 60;
                    settings.MouseIconSize = 75;
                }
                settings.DisplaySizingProportionV2Applied = true;
                settings.Save();
            }
            return settings;
        }
        catch { return new Settings(); }
    }

    public void Save()
    {
        Directory.CreateDirectory(Path.GetDirectoryName(FilePath)!);
        File.WriteAllText(FilePath, JsonSerializer.Serialize(this, new JsonSerializerOptions { WriteIndented = true }));
    }
}
