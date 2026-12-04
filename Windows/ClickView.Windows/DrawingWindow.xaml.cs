using System.Windows;
using System.Windows.Input;
using System.Windows.Media;
using System.Windows.Shapes;
using Brush = System.Windows.Media.Brush;

namespace ClickView.Windows;

public partial class DrawingWindow : Window
{
    private readonly Settings settings;
    private Polyline? currentStroke;

    public DrawingWindow(Settings settings)
    {
        this.settings = settings;
        InitializeComponent();
        Loaded += (_, _) =>
        {
            Left = SystemParameters.VirtualScreenLeft;
            Top = SystemParameters.VirtualScreenTop;
            Width = SystemParameters.VirtualScreenWidth;
            Height = SystemParameters.VirtualScreenHeight;
        };
    }

    private void DrawingCanvas_MouseLeftButtonDown(object sender, MouseButtonEventArgs e)
    {
        currentStroke = new Polyline
        {
            Stroke = (Brush)new BrushConverter().ConvertFromString(settings.DrawingStrokeColor)!,
            StrokeThickness = settings.DrawingStrokeSize,
            StrokeLineJoin = PenLineJoin.Round,
            StrokeStartLineCap = PenLineCap.Round,
            StrokeEndLineCap = PenLineCap.Round
        };
        currentStroke.Points.Add(e.GetPosition(DrawingCanvas));
        DrawingCanvas.Children.Add(currentStroke);
        DrawingCanvas.CaptureMouse();
        e.Handled = true;
    }

    private void DrawingCanvas_MouseMove(object sender, System.Windows.Input.MouseEventArgs e)
    {
        if (currentStroke is null || e.LeftButton != MouseButtonState.Pressed) return;
        currentStroke.Points.Add(e.GetPosition(DrawingCanvas));
        e.Handled = true;
    }

    private void DrawingCanvas_MouseLeftButtonUp(object sender, MouseButtonEventArgs e)
    {
        currentStroke = null;
        DrawingCanvas.ReleaseMouseCapture();
        e.Handled = true;
    }
}
