using System.Windows;
using System.Windows.Interop;
using System.Windows.Threading;
using System.Runtime.InteropServices;
using System.Windows.Input;
using System.Windows.Media;
using System.Windows.Controls;
using System.Windows.Shapes;
using System.Windows.Media.Imaging;
using DrawingBitmap = System.Drawing.Bitmap;
using DrawingGraphics = System.Drawing.Graphics;
using Brush = System.Windows.Media.Brush;
using Brushes = System.Windows.Media.Brushes;
using Color = System.Windows.Media.Color;
using FontFamily = System.Windows.Media.FontFamily;
using Point = System.Windows.Point;
using Image = System.Windows.Controls.Image;

namespace ClickView.Windows;

public partial class OverlayWindow : Window
{
    private readonly Settings settings;
    private readonly DispatcherTimer hideTimer = new();
    private readonly DispatcherTimer zoomTimer = new() { Interval = TimeSpan.FromMilliseconds(33) };
    private bool drawing;
    private Polyline? currentStroke;
    private IntPtr windowHandle;
    private HwndSource? windowSource;

    public OverlayWindow(Settings settings)
    {
        InitializeComponent();
        this.settings = settings;
        hideTimer.Interval = TimeSpan.FromSeconds(Math.Max(0.2, settings.LingerSeconds));
        hideTimer.Tick += (_, _) => Display.Visibility = Visibility.Collapsed;
        zoomTimer.Tick += (_, _) => CaptureZoom();
        Loaded += (_, _) => ConfigureWindow();
        SizeChanged += (_, _) => PositionDisplay();
    }

    public void ShowEvent(string text)
    {
        Dispatcher.Invoke(() =>
        {
            MouseClickImage.Visibility = Visibility.Collapsed;
            LeftClickOverlay.Visibility = Visibility.Collapsed;
            MiddleClickOverlay.Visibility = Visibility.Collapsed;
            RightClickOverlay.Visibility = Visibility.Collapsed;
            ModifierPanel.Children.Clear();
            ModifierPanel.Visibility = Visibility.Collapsed;
            DisplayText.Text = text;
            DisplayText.Visibility = Visibility.Visible;
            ApplyVisualSettings();
            Display.Visibility = Visibility.Visible;
            PositionDisplay();
            RestartHideTimer();
        });
    }

    public void ShowClick(string button, string modifiers)
    {
        Dispatcher.Invoke(() =>
        {
            DisplayText.Text = string.Empty;
            ApplyVisualSettings();
            DisplayText.Visibility = Visibility.Collapsed;
            SetModifierPanel(modifiers);
            MouseClickImage.Width = settings.MouseIconSize;
            MouseClickImage.Height = settings.MouseIconSize;
            LeftClickOverlay.Visibility = button == "L" ? Visibility.Visible : Visibility.Collapsed;
            MiddleClickOverlay.Visibility = button == "M" ? Visibility.Visible : Visibility.Collapsed;
            RightClickOverlay.Visibility = button == "R" ? Visibility.Visible : Visibility.Collapsed;
            MouseClickImage.Visibility = Visibility.Visible;
            Display.Visibility = Visibility.Visible;
            PositionDisplay();
            RestartHideTimer();
        });
    }

    public void SetDrawingMode(bool enabled)
    {
        Dispatcher.Invoke(() =>
        {
            drawing = enabled;
            DrawingCanvas.Visibility = enabled ? Visibility.Visible : Visibility.Collapsed;
            DrawingCanvas.IsHitTestVisible = enabled;
            Root.IsHitTestVisible = enabled;
            if (!enabled)
            {
                currentStroke = null;
                DrawingCanvas.Children.Clear();
                ReleaseCapture();
            }
            SetClickThrough(!enabled);
            if (enabled && windowHandle != IntPtr.Zero)
            {
                SetForegroundWindow(windowHandle);
                SetCapture(windowHandle);
            }
        });
    }

    public void BeginDrawingAtScreen(double screenX, double screenY)
    {
        Dispatcher.Invoke(() => BeginStroke(new Point(screenX - Left, screenY - Top)));
    }

    public void AppendDrawingAtScreen(double screenX, double screenY)
    {
        Dispatcher.Invoke(() =>
        {
            if (currentStroke is not null) currentStroke.Points.Add(new Point(screenX - Left, screenY - Top));
        });
    }

    public void EndDrawingStroke()
    {
        Dispatcher.Invoke(() =>
        {
            currentStroke = null;
            DrawingCanvas.ReleaseMouseCapture();
        });
    }

    public void SetZoomMode(bool enabled)
    {
        Dispatcher.Invoke(() =>
        {
            settings.ZoomEnabled = enabled;
            ZoomDisplay.Visibility = enabled ? Visibility.Visible : Visibility.Collapsed;
            UpdateMagnifierTimer();
            if (enabled) CaptureZoom();
            else ZoomImage.Source = null;
        });
    }

    public void SetPointerVisible(bool visible)
    {
        Dispatcher.Invoke(() =>
        {
            PointerEffect.Visibility = visible && !settings.PointerMagnification ? Visibility.Visible : Visibility.Collapsed;
            PointerMagnifiedDisplay.Visibility = visible && settings.PointerMagnification ? Visibility.Visible : Visibility.Collapsed;
            UpdateMagnifierTimer();
        });
    }

    public void SetPointerPosition(double screenX, double screenY)
    {
        Dispatcher.BeginInvoke(() =>
        {
            if (!IsLoaded) return;

            Canvas.SetLeft(PointerEffect, screenX - Left - PointerEffect.ActualWidth / 2);
            Canvas.SetTop(PointerEffect, screenY - Top - PointerEffect.ActualHeight / 2);
        });
    }

    public void ApplySettings()
    {
        Dispatcher.Invoke(() =>
        {
            ApplyVisualSettings();
            PositionDisplay();
            ZoomDisplay.Width = settings.ZoomWidth;
            ZoomDisplay.Height = settings.ZoomHeight;
            UpdateMagnifierTimer();
            if (settings.ZoomEnabled || (settings.ShowPointer && settings.PointerMagnification)) CaptureZoom();
            if (settings.KeepLastDisplay) hideTimer.Stop();
            else if (Display.Visibility == Visibility.Visible) RestartHideTimer();
        });
    }

    private void RestartHideTimer()
    {
        hideTimer.Stop();
        if (!settings.KeepLastDisplay)
        {
            hideTimer.Interval = TimeSpan.FromSeconds(Math.Max(0.2, settings.LingerSeconds));
            hideTimer.Start();
        }
    }

    private void ApplyVisualSettings()
    {
        PointerEffect.Width = settings.PointerSize;
        PointerEffect.Height = settings.PointerSize;
        PointerEffect.Fill = ParseBrush(settings.PointerColor, Brushes.White);
        PointerEffect.Opacity = Math.Clamp(settings.PointerOpacity, 0, 1);
        PointerEffect.Effect = settings.PointerBlur > 0
            ? new System.Windows.Media.Effects.BlurEffect { Radius = settings.PointerBlur }
            : null;
        PointerEffect.RenderTransform = new ScaleTransform(
            settings.PointerMagnification ? settings.PointerMagnificationAmount : 1,
            settings.PointerMagnification ? settings.PointerMagnificationAmount : 1);
        var pointerMagnifierSize = settings.PointerSize;
        PointerMagnifiedDisplay.Width = pointerMagnifierSize;
        PointerMagnifiedDisplay.Height = pointerMagnifierSize;
        PointerMagnifiedDisplay.CornerRadius = new CornerRadius(pointerMagnifierSize / 2);
        PointerMagnifiedDisplay.Clip = new EllipseGeometry(new Rect(0, 0, pointerMagnifierSize, pointerMagnifierSize));
        PointerMagnifiedDisplay.Visibility = settings.ShowPointer && settings.PointerMagnification ? Visibility.Visible : Visibility.Collapsed;
        PointerEffect.Visibility = settings.ShowPointer && !settings.PointerMagnification ? Visibility.Visible : Visibility.Collapsed;

        MouseClickImage.Width = settings.MouseIconSize * settings.ClickMagnification;
        MouseClickImage.Height = settings.MouseIconSize * settings.ClickMagnification;
        var mouseBrush = ParseBrush(settings.MouseBaseColor, (Brush)new BrushConverter().ConvertFromString("#65C0C5")!);
        var mouseColor = ParseColor(settings.MouseBaseColor, Color.FromRgb(0x65, 0xC0, 0xC5));
        var darkerMouseBrush = new SolidColorBrush(Color.FromRgb(
            (byte)(mouseColor.R * 0.5), (byte)(mouseColor.G * 0.5), (byte)(mouseColor.B * 0.5)));
        MouseBodyBase.Fill = mouseBrush;
        LeftMouseBase.Fill = mouseBrush;
        MiddleMouseBase.Fill = mouseBrush;
        RightMouseBase.Fill = mouseBrush;
        LeftClickOverlay.Fill = darkerMouseBrush;
        MiddleClickOverlay.Fill = darkerMouseBrush;
        RightClickOverlay.Fill = darkerMouseBrush;
        Display.Opacity = Math.Clamp(settings.DisplayOpacity, 0, 1);
        DisplayText.FontSize = settings.FontSize;
        DisplayText.FontFamily = new FontFamily(settings.KeyFontName);
    }

    private static Brush ParseBrush(string value, Brush fallback)
    {
        try { return (Brush)new BrushConverter().ConvertFromString(value)!; }
        catch { return fallback; }
    }

    private static Color ParseColor(string value, Color fallback)
    {
        try { return (Color)System.Windows.Media.ColorConverter.ConvertFromString(value)!; }
        catch { return fallback; }
    }

    private void SetModifierPanel(string modifiers)
    {
        ModifierPanel.Children.Clear();
        var names = modifiers.Where(symbol => symbol is '⊞' or '⌃' or '⌥' or '⇧').Select(symbol => symbol.ToString()).ToArray();
        foreach (var name in names)
        {
            var border = new Border
            {
                Background = new SolidColorBrush(Color.FromArgb(46, 255, 255, 255)),
                BorderBrush = new SolidColorBrush(Color.FromArgb(72, 255, 255, 255)),
                BorderThickness = new Thickness(1),
                CornerRadius = new CornerRadius(7),
                Padding = new Thickness(11, 7, 11, 7),
                Margin = new Thickness(0, 0, 5, 0)
            };
            border.Child = new TextBlock
            {
                Text = name,
                Foreground = Brushes.White,
                FontSize = settings.FontSize,
                FontWeight = FontWeights.Bold,
                VerticalAlignment = VerticalAlignment.Center
            };
            ModifierPanel.Children.Add(border);
        }
        ModifierPanel.Visibility = names.Length == 0 ? Visibility.Collapsed : Visibility.Visible;
    }

    private void ConfigureWindow()
    {
        var area = SystemParameters.WorkArea;
        Left = area.Left; Top = area.Top; Width = area.Width; Height = area.Height;
        PositionDisplay();
        windowHandle = new WindowInteropHelper(this).Handle;
        // Keep the overlay out of screen captures so magnifiers cannot capture
        // their own lens and create a recursive feedback image.
        SetWindowDisplayAffinity(windowHandle, WdaExcludeFromCapture);
        windowSource = HwndSource.FromHwnd(windowHandle);
        windowSource?.AddHook(WindowMessageHook);
        var style = GetWindowLongPtr(windowHandle, -20).ToInt64();
        SetWindowLongPtr(windowHandle, -20, new IntPtr(style | 0x80 | 0x8000000 | 0x80000));
        Root.IsHitTestVisible = drawing;
        DrawingCanvas.Width = ActualWidth;
        DrawingCanvas.Height = ActualHeight;
        ApplyVisualSettings();
        ZoomDisplay.Width = settings.ZoomWidth;
        ZoomDisplay.Height = settings.ZoomHeight;
        SetZoomMode(settings.ZoomEnabled);
        SetClickThrough(!drawing);
        SetPointerVisible(settings.ShowPointer);
        if (GetCursorPos(out var cursor)) SetPointerPosition(cursor.X, cursor.Y);
    }

    private void PositionDisplay()
    {
        if (!IsLoaded) return;
        Canvas.SetLeft(Display, Math.Clamp(ActualWidth * settings.DisplayX, 0, Math.Max(0, ActualWidth - Display.ActualWidth)));
        Canvas.SetTop(Display, Math.Clamp(ActualHeight * settings.DisplayY, 0, Math.Max(0, ActualHeight - Display.ActualHeight)));
    }

    private void SetClickThrough(bool clickThrough)
    {
        if (windowHandle == IntPtr.Zero) return;
        var style = GetWindowLongPtr(windowHandle, -20).ToInt64();
        if (clickThrough) style |= 0x20 | 0x8000000;
        else style &= ~(0x20L | 0x8000000L);
        SetWindowLongPtr(windowHandle, -20, new IntPtr(style));
        SetWindowPos(windowHandle, IntPtr.Zero, 0, 0, 0, 0, 0x0001 | 0x0002 | 0x0020 | 0x0040);
    }

    private IntPtr WindowMessageHook(IntPtr hwnd, int message, IntPtr wParam, IntPtr lParam, ref bool handled)
    {
        const int WmNcHitTest = 0x0084;
        const int HtClient = 1;
        const int HtTransparent = -1;
        if (message == WmNcHitTest)
        {
            handled = true;
            return drawing ? (IntPtr)HtClient : (IntPtr)HtTransparent;
        }
        return IntPtr.Zero;
    }

    private void CaptureZoom(POINT? requestedCursor = null)
    {
        if (!IsLoaded || (!settings.ZoomEnabled && !(settings.ShowPointer && settings.PointerMagnification))) return;
        POINT cursor;
        if (requestedCursor.HasValue) cursor = requestedCursor.Value;
        else if (!GetCursorPos(out cursor)) return;
        var zoomWasVisible = ZoomDisplay.Visibility;
        var pointerLensWasVisible = PointerMagnifiedDisplay.Visibility;
        var pointerWasVisible = PointerEffect.Visibility;
        ZoomDisplay.Visibility = Visibility.Collapsed;
        PointerMagnifiedDisplay.Visibility = Visibility.Collapsed;
        PointerEffect.Visibility = Visibility.Collapsed;
        UpdateLayout();

        try
        {
            var dpi = PresentationSource.FromVisual(this)?.CompositionTarget?.TransformToDevice.M11 ?? 1.0;
            if (settings.ZoomEnabled)
            {
                var width = Math.Max(1, (int)(settings.ZoomWidth / Math.Max(1, settings.ZoomMagnification) * dpi));
                var height = Math.Max(1, (int)(settings.ZoomHeight / Math.Max(1, settings.ZoomMagnification) * dpi));
                CaptureRegionToImage(cursor, width, height, ZoomImage);
                var local = PointFromScreen(new Point(cursor.X, cursor.Y));
                ZoomDisplay.UpdateLayout();
                var zoomWidth = ZoomDisplay.ActualWidth > 0 ? ZoomDisplay.ActualWidth : settings.ZoomWidth;
                var zoomHeight = ZoomDisplay.ActualHeight > 0 ? ZoomDisplay.ActualHeight : settings.ZoomHeight;
                var left = local.X + 24;
                var top = local.Y + 24;
                if (left + zoomWidth > ActualWidth)
                    left = local.X - zoomWidth - 24;
                if (top + zoomHeight > ActualHeight)
                    top = local.Y - zoomHeight - 24;
                Canvas.SetLeft(ZoomDisplay, Math.Clamp(left, 0, Math.Max(0, ActualWidth - zoomWidth)));
                Canvas.SetTop(ZoomDisplay, Math.Clamp(top, 0, Math.Max(0, ActualHeight - zoomHeight)));
            }
            if (settings.ShowPointer && settings.PointerMagnification)
            {
                var size = settings.PointerSize;
                var width = Math.Max(1, (int)(size / Math.Max(1, settings.PointerMagnificationAmount) * dpi));
                CaptureRegionToImage(cursor, width, width, PointerMagnifiedImage);
                var local = PointFromScreen(new Point(cursor.X, cursor.Y));
                Canvas.SetLeft(PointerMagnifiedDisplay, Math.Clamp(local.X - size / 2, 0, Math.Max(0, ActualWidth - size)));
                Canvas.SetTop(PointerMagnifiedDisplay, Math.Clamp(local.Y - size / 2, 0, Math.Max(0, ActualHeight - size)));
            }
        }
        finally
        {
            ZoomDisplay.Visibility = settings.ZoomEnabled ? zoomWasVisible : Visibility.Collapsed;
            PointerMagnifiedDisplay.Visibility = settings.ShowPointer && settings.PointerMagnification ? pointerLensWasVisible : Visibility.Collapsed;
            PointerEffect.Visibility = settings.ShowPointer && !settings.PointerMagnification ? pointerWasVisible : Visibility.Collapsed;
        }
    }

    private void CaptureRegionToImage(POINT cursor, int width, int height, Image target)
    {
        var sourceX = cursor.X - width / 2;
        var sourceY = cursor.Y - height / 2;
        var screenLeft = GetSystemMetrics(76);
        var screenTop = GetSystemMetrics(77);
        var screenWidth = GetSystemMetrics(78);
        var screenHeight = GetSystemMetrics(79);
        sourceX = Math.Clamp(sourceX, screenLeft, screenLeft + screenWidth - width);
        sourceY = Math.Clamp(sourceY, screenTop, screenTop + screenHeight - height);

        using var bitmap = new DrawingBitmap(width, height, System.Drawing.Imaging.PixelFormat.Format32bppPArgb);
        using (var graphics = DrawingGraphics.FromImage(bitmap))
            graphics.CopyFromScreen(sourceX, sourceY, 0, 0, new System.Drawing.Size(width, height), System.Drawing.CopyPixelOperation.SourceCopy);

        var handle = bitmap.GetHbitmap();
        try
        {
            var source = Imaging.CreateBitmapSourceFromHBitmap(handle, IntPtr.Zero, Int32Rect.Empty, BitmapSizeOptions.FromEmptyOptions());
            source.Freeze();
            target.Source = source;
        }
        finally { DeleteObject(handle); }

    }

    private void UpdateMagnifierTimer()
    {
        if (settings.ZoomEnabled || (settings.ShowPointer && settings.PointerMagnification)) zoomTimer.Start();
        else zoomTimer.Stop();
    }

    private void DrawingCanvas_MouseLeftButtonDown(object sender, MouseButtonEventArgs e)
    {
        if (!drawing) return;
        BeginStroke(e.GetPosition(DrawingCanvas));
        e.Handled = true;
    }

    private void BeginStroke(Point point)
    {
        currentStroke = new Polyline
        {
            Stroke = (Brush)new BrushConverter().ConvertFromString(settings.DrawingStrokeColor)!,
            StrokeThickness = settings.DrawingStrokeSize,
            StrokeLineJoin = PenLineJoin.Round
        };
        currentStroke.Points.Add(point);
        DrawingCanvas.Children.Add(currentStroke);
        DrawingCanvas.CaptureMouse();
    }

    private void DrawingCanvas_MouseMove(object sender, System.Windows.Input.MouseEventArgs e)
    {
        if (!drawing || currentStroke is null || e.LeftButton != MouseButtonState.Pressed) return;
        currentStroke.Points.Add(e.GetPosition(DrawingCanvas));
        e.Handled = true;
    }

    private void DrawingCanvas_MouseLeftButtonUp(object sender, MouseButtonEventArgs e)
    {
        if (!drawing) return;
        EndDrawingStroke();
        e.Handled = true;
    }

    [DllImport("user32.dll", EntryPoint = "GetWindowLongPtr", SetLastError = true)]
    private static extern IntPtr GetWindowLongPtr(IntPtr hWnd, int nIndex);
    [DllImport("user32.dll", EntryPoint = "SetWindowLongPtr", SetLastError = true)]
    private static extern IntPtr SetWindowLongPtr(IntPtr hWnd, int nIndex, IntPtr dwNewLong);
    [DllImport("user32.dll", SetLastError = true)]
    private static extern bool SetWindowPos(IntPtr hWnd, IntPtr hWndInsertAfter, int x, int y, int cx, int cy, uint flags);
    [DllImport("user32.dll")] private static extern IntPtr SetCapture(IntPtr hWnd);
    [DllImport("user32.dll")] private static extern bool ReleaseCapture();
    [DllImport("user32.dll")] private static extern bool SetForegroundWindow(IntPtr hWnd);
    [DllImport("gdi32.dll")] private static extern bool DeleteObject(IntPtr hObject);
    [DllImport("user32.dll")] private static extern int GetSystemMetrics(int index);
    [DllImport("user32.dll", SetLastError = true)]
    private static extern bool GetCursorPos(out POINT point);
    [DllImport("user32.dll", SetLastError = true)]
    private static extern bool SetWindowDisplayAffinity(IntPtr hWnd, uint affinity);

    private const uint WdaExcludeFromCapture = 0x00000011;

    [StructLayout(LayoutKind.Sequential)]
    private struct POINT
    {
        public int X;
        public int Y;
    }
}
