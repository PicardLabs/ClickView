using System.Windows;
using System.Windows.Controls;
using Forms = System.Windows.Forms;
using DrawingColor = System.Drawing.Color;
using TextBox = System.Windows.Controls.TextBox;
using CheckBox = System.Windows.Controls.CheckBox;

namespace ClickView.Windows;

public partial class MainWindow : Window
{
    private readonly Settings settings;
    private readonly System.Windows.Threading.DispatcherTimer saveTimer = new() { Interval = TimeSpan.FromMilliseconds(250) };
    private bool loading;

    public MainWindow() : this(App.Settings) { }

    public MainWindow(Settings settings)
    {
        this.settings = settings;
        loading = true;
        saveTimer.Tick += (_, _) =>
        {
            saveTimer.Stop();
            settings.Save();
        };
        InitializeComponent();
        LoadSettings();
    }

    private void LoadSettings()
    {
        settings.PointerMagnificationAmount = Math.Clamp(settings.PointerMagnificationAmount, 1, 3);
        settings.ClickMagnification = Math.Clamp(settings.ClickMagnification, 1, 3);
        settings.ZoomMagnification = Math.Clamp(settings.ZoomMagnification, 1, 3);

        AppEnabledCheck.IsChecked = settings.AppEnabled;
        PointerCheck.IsChecked = settings.ShowPointer;
        PointerPageCheck.IsChecked = settings.ShowPointer;
        ClicksCheck.IsChecked = settings.ShowClicks;
        ClicksPageCheck.IsChecked = settings.ShowClicks;
        KeepLastDisplayCheck.IsChecked = settings.KeepLastDisplay;
        DrawingCheck.IsChecked = settings.DrawingMode;
        ZoomCheck.IsChecked = settings.ZoomEnabled;

        DisplayXSlider.Value = settings.DisplayX;
        DisplayYSlider.Value = settings.DisplayY;
        LingerSlider.Value = settings.LingerSeconds;
        DisplayOpacitySlider.Value = settings.DisplayOpacity;
        MouseIconSizeSlider.Value = settings.MouseIconSize;
        ClickIconSizeSlider.Value = settings.MouseIconSize;
        PointerSizeSlider.Value = settings.PointerSize;
        PointerOpacitySlider.Value = settings.PointerOpacity;
        PointerBlurSlider.Value = settings.PointerBlur;
        PointerMagnificationSlider.Value = settings.PointerMagnificationAmount;
        ClickMagnificationSlider.Value = settings.ClickMagnification;
        FontSizeSlider.Value = settings.FontSize;
        ZoomWidthSlider.Value = settings.ZoomWidth;
        ZoomHeightSlider.Value = settings.ZoomHeight;
        ZoomMagnificationSlider.Value = settings.ZoomMagnification;
        DrawingSizeSlider.Value = settings.DrawingStrokeSize;

        PointerColorBox.Text = settings.PointerColor;
        MouseBaseColorBox.Text = settings.MouseBaseColor;
        DrawingColorBox.Text = settings.DrawingStrokeColor;
        PointerShortcutBox.Text = settings.PointerShortcut;
        ClickShortcutBox.Text = settings.ClickShortcut;
        KeyboardPointerShortcutBox.Text = settings.PointerShortcut;
        KeyboardClickShortcutBox.Text = settings.ClickShortcut;
        ZoomShortcutBox.Text = settings.ZoomShortcut;
        DrawingShortcutBox.Text = settings.DrawingShortcut;
        PointerMagnificationCheck.IsChecked = settings.PointerMagnification;
        FontCombo.SelectedValue = settings.KeyFontName;
        if (FontCombo.SelectedIndex < 0) FontCombo.SelectedIndex = 0;
        LingerSlider.IsEnabled = !settings.KeepLastDisplay;
        UpdateValueLabels();
        loading = false;
    }

    public void RefreshToggleStates()
    {
        loading = true;
        AppEnabledCheck.IsChecked = settings.AppEnabled;
        PointerCheck.IsChecked = settings.ShowPointer;
        PointerPageCheck.IsChecked = settings.ShowPointer;
        ClicksCheck.IsChecked = settings.ShowClicks;
        ClicksPageCheck.IsChecked = settings.ShowClicks;
        DrawingCheck.IsChecked = settings.DrawingMode;
        ZoomCheck.IsChecked = settings.ZoomEnabled;
        loading = false;
    }

    private void SettingChanged(object sender, RoutedEventArgs e)
    {
        if (loading) return;
        if (sender is CheckBox check && (check == PointerCheck || check == PointerPageCheck))
        {
            PointerCheck.IsChecked = check.IsChecked;
            PointerPageCheck.IsChecked = check.IsChecked;
        }
        if (sender is CheckBox clickCheck && (clickCheck == ClicksCheck || clickCheck == ClicksPageCheck))
        {
            ClicksCheck.IsChecked = clickCheck.IsChecked;
            ClicksPageCheck.IsChecked = clickCheck.IsChecked;
        }
        settings.AppEnabled = AppEnabledCheck.IsChecked == true;
        settings.ShowPointer = PointerCheck.IsChecked == true || PointerPageCheck.IsChecked == true;
        settings.ShowClicks = ClicksCheck.IsChecked == true && ClicksPageCheck.IsChecked == true;
        settings.KeepLastDisplay = KeepLastDisplayCheck.IsChecked == true;
        if (sender is CheckBox drawingToggle && drawingToggle == DrawingCheck)
            settings.DrawingMode = DrawingCheck.IsChecked == true;
        settings.ZoomEnabled = ZoomCheck.IsChecked == true;
        settings.PointerMagnification = PointerMagnificationCheck.IsChecked == true;
        settings.PointerColor = PointerColorBox.Text;
        settings.MouseBaseColor = MouseBaseColorBox.Text;
        settings.DrawingStrokeColor = DrawingColorBox.Text;
        settings.PointerShortcut = PointerShortcutBox.Text;
        settings.ClickShortcut = ClickShortcutBox.Text;
        settings.ZoomShortcut = ZoomShortcutBox.Text;
        settings.DrawingShortcut = DrawingShortcutBox.Text;
        settings.LingerSeconds = LingerSlider.Value;
        settings.DisplayX = DisplayXSlider.Value;
        settings.DisplayY = DisplayYSlider.Value;
        settings.DisplayOpacity = DisplayOpacitySlider.Value;
        if (ReferenceEquals(sender, MouseIconSizeSlider) || ReferenceEquals(sender, ClickIconSizeSlider))
            settings.MouseIconSize = ReferenceEquals(sender, MouseIconSizeSlider) ? MouseIconSizeSlider.Value : ClickIconSizeSlider.Value;
        settings.PointerSize = PointerSizeSlider.Value;
        settings.PointerOpacity = PointerOpacitySlider.Value;
        settings.PointerBlur = PointerBlurSlider.Value;
        settings.PointerMagnificationAmount = PointerMagnificationSlider.Value;
        settings.ClickMagnification = ClickMagnificationSlider.Value;
        settings.FontSize = FontSizeSlider.Value;
        settings.ZoomWidth = ZoomWidthSlider.Value;
        settings.ZoomHeight = ZoomHeightSlider.Value;
        settings.ZoomMagnification = ZoomMagnificationSlider.Value;
        settings.DrawingStrokeSize = DrawingSizeSlider.Value;
        settings.KeyFontName = (FontCombo.SelectedItem as ComboBoxItem)?.Content?.ToString() ?? settings.KeyFontName;
        if (ReferenceEquals(sender, MouseIconSizeSlider))
        {
            settings.MouseIconSize = MouseIconSizeSlider.Value;
            settings.FontSize = Math.Clamp(settings.MouseIconSize * 0.8, 12, 200);
            FontSizeSlider.Value = settings.FontSize;
            ClickIconSizeSlider.Value = settings.MouseIconSize;
        }
        else if (ReferenceEquals(sender, ClickIconSizeSlider))
        {
            settings.MouseIconSize = ClickIconSizeSlider.Value;
            MouseIconSizeSlider.Value = settings.MouseIconSize;
        }
        saveTimer.Stop();
        saveTimer.Start();
        LingerSlider.IsEnabled = !settings.KeepLastDisplay;
        App.Overlay?.ApplySettings();
        App.Overlay?.SetPointerVisible(settings.ShowPointer);
        if (sender is CheckBox drawingCheck && drawingCheck == DrawingCheck)
            App.SetDrawingMode(settings.DrawingMode);
        App.Overlay?.SetZoomMode(settings.ZoomEnabled);
        UpdateValueLabels();
    }

    private void UpdateValueLabels()
    {
        OverviewMouseIconSizeValue.Text = $"Mouse {settings.MouseIconSize:0} px / Keys {settings.FontSize:0} pt";
        ClickIconSizeValue.Text = $"{settings.MouseIconSize:0} px";
        LingerValue.Text = $"{settings.LingerSeconds:0.0}s";
        DisplayOpacityValue.Text = $"{settings.DisplayOpacity:P0}";
        PointerSizeValue.Text = $"{settings.PointerSize:0} px";
        PointerOpacityValue.Text = $"{settings.PointerOpacity:P0}";
        PointerBlurValue.Text = $"{settings.PointerBlur:0} px";
        PointerMagnificationValue.Text = $"{settings.PointerMagnificationAmount:0.0}x";
        ClickMagnificationValue.Text = $"{settings.ClickMagnification:0.0}x";
        FontSizeValue.Text = $"{settings.FontSize:0} pt";
        ZoomMagnificationValue.Text = $"{settings.ZoomMagnification:0.0}x";
    }

    private void SliderChanged(object sender, RoutedPropertyChangedEventArgs<double> e) => SettingChanged(sender, e);
    private void FontChanged(object sender, SelectionChangedEventArgs e) => SettingChanged(sender, e);

    private void PickPointerColor(object sender, RoutedEventArgs e) => PickColor(PointerColorBox);
    private void PickMouseColor(object sender, RoutedEventArgs e) => PickColor(MouseBaseColorBox);
    private void PickDrawingColor(object sender, RoutedEventArgs e) => PickColor(DrawingColorBox);
    private void QuitClickView(object sender, RoutedEventArgs e) => App.Quit();
    private void MinimizePreferences(object sender, RoutedEventArgs e) => WindowState = WindowState.Minimized;

    private void PickColor(TextBox target)
    {
        using var dialog = new Forms.ColorDialog { AllowFullOpen = true, FullOpen = true };
        try { dialog.Color = DrawingColorTranslator(target.Text); } catch { }
        if (dialog.ShowDialog() == Forms.DialogResult.OK)
        {
            target.Text = $"#{dialog.Color.R:X2}{dialog.Color.G:X2}{dialog.Color.B:X2}";
        }
    }

    private static DrawingColor DrawingColorTranslator(string value) =>
        DrawingColorTranslatorFromHex(value);

    private static DrawingColor DrawingColorTranslatorFromHex(string value)
    {
        var hex = value.TrimStart('#');
        return hex.Length == 6
            ? DrawingColor.FromArgb(Convert.ToInt32(hex.Substring(0, 2), 16), Convert.ToInt32(hex.Substring(2, 2), 16), Convert.ToInt32(hex.Substring(4, 2), 16))
            : DrawingColor.White;
    }
}
