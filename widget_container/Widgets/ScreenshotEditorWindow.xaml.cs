using System;
using System.Collections.Generic;
using System.IO;
using System.Runtime.InteropServices;
using System.Text;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Input;
using System.Windows.Media;
using System.Windows.Media.Imaging;
using System.Windows.Shapes;
using Brushes = System.Windows.Media.Brushes;
using Color = System.Windows.Media.Color;
using Point = System.Windows.Point;
using Rectangle = System.Windows.Shapes.Rectangle;
using Shape = System.Windows.Shapes.Shape;

namespace WidgetContainer.Widgets
{
    public partial class ScreenshotEditorWindow : Window
    {
        #region Win32 用于让“另存为”对话框置顶

        private const int WH_CBT = 5;
        private const int HCBT_CREATEWND = 3;
        private static readonly IntPtr HWND_TOPMOST = new IntPtr(-1);
        private const uint SWP_NOMOVE = 0x0002;
        private const uint SWP_NOSIZE = 0x0001;

        [DllImport("user32.dll", CharSet = CharSet.Unicode)]
        private static extern int GetWindowText(IntPtr hWnd, StringBuilder lpString, int nMaxCount);

        [DllImport("user32.dll")]
        private static extern bool SetWindowPos(IntPtr hWnd, IntPtr hWndInsertAfter, int X, int Y, int cx, int cy, uint uFlags);

        [DllImport("user32.dll")]
        private static extern IntPtr SetWindowsHookEx(int idHook, CbtHookProc lpfn, IntPtr hMod, uint dwThreadId);

        [DllImport("user32.dll")]
        private static extern bool UnhookWindowsHookEx(IntPtr hhk);

        [DllImport("user32.dll")]
        private static extern IntPtr CallNextHookEx(IntPtr hhk, int nCode, IntPtr wParam, IntPtr lParam);

        [DllImport("kernel32.dll")]
        private static extern uint GetCurrentThreadId();

        private delegate IntPtr CbtHookProc(int nCode, IntPtr wParam, IntPtr lParam);

        [StructLayout(LayoutKind.Sequential)]
        private struct CBT_CREATEWNDSTRUCT
        {
            public IntPtr lpcs;
            public IntPtr hwndInsertAfter;
        }

        private static IntPtr _cbtHookHandle = IntPtr.Zero;
        private static CbtHookProc? _cbtHookProc;
        private static bool _saveDialogHookActive;

        private static IntPtr CbtHook(int nCode, IntPtr wParam, IntPtr lParam)
        {
            if (_saveDialogHookActive && nCode == HCBT_CREATEWND && wParam != IntPtr.Zero)
            {
                var sb = new StringBuilder(256);
                if (GetWindowText(wParam, sb, sb.Capacity) > 0)
                {
                    var title = sb.ToString();
                    if (title.Contains("另存为", StringComparison.Ordinal) || title.Contains("Save As", StringComparison.OrdinalIgnoreCase))
                    {
                        SetWindowPos(wParam, HWND_TOPMOST, 0, 0, 0, 0, SWP_NOMOVE | SWP_NOSIZE);
                    }
                }
            }
            return CallNextHookEx(_cbtHookHandle, nCode, wParam, lParam);
        }

        private static void InstallSaveDialogTopmostHook()
        {
            if (_cbtHookHandle != IntPtr.Zero) return;
            _cbtHookProc = CbtHook;
            _saveDialogHookActive = true;
            _cbtHookHandle = SetWindowsHookEx(WH_CBT, _cbtHookProc, IntPtr.Zero, GetCurrentThreadId());
        }

        private static void UninstallSaveDialogTopmostHook()
        {
            _saveDialogHookActive = false;
            if (_cbtHookHandle != IntPtr.Zero)
            {
                UnhookWindowsHookEx(_cbtHookHandle);
                _cbtHookHandle = IntPtr.Zero;
            }
        }

        #endregion
        private enum ToolType { Pen, Arrow, Rectangle, Text }
        
        private byte[] _imageBytes;
        private int _imagePixelWidth;
        private int _imagePixelHeight;
        private ToolType _currentTool = ToolType.Pen;
        private Color _currentColor = Colors.Red;
        private const double DefaultStrokeThickness = 3;
        
        private Point _startPoint;
        private bool _isDrawing = false;
        private UIElement? _currentShape;
        
        // 用于撤销的列表
        private readonly List<UIElement> _undoStack = new();
        
        public byte[]? EditedImageBytes { get; private set; }
        
        public ScreenshotEditorWindow(byte[] imageBytes)
        {
            InitializeComponent();
            
            _imageBytes = imageBytes;
            
            // 加载图片
            LoadImage();
            
            // 设置默认颜色按钮样式
            UpdateColorButtonStyles();
            
            // 确保窗口显示在最前面
            this.Loaded += (s, e) =>
            {
                this.Activate();
                this.Focus();
            };
        }
        
        private void LoadImage()
        {
            try
            {
                using var ms = new MemoryStream(_imageBytes);
                var bitmap = new BitmapImage();
                bitmap.BeginInit();
                bitmap.StreamSource = ms;
                bitmap.CacheOption = BitmapCacheOption.OnLoad;
                bitmap.EndInit();
                bitmap.Freeze();
                
                BackgroundImage.Source = bitmap;
                
                _imagePixelWidth = bitmap.PixelWidth;
                _imagePixelHeight = bitmap.PixelHeight;
                
                // 画布与图片严格一致，避免多余空白
                DrawingCanvas.Width = _imagePixelWidth;
                DrawingCanvas.Height = _imagePixelHeight;
                BackgroundImage.Width = _imagePixelWidth;
                BackgroundImage.Height = _imagePixelHeight;
                
                StatusText.Text = $"图片大小: {bitmap.PixelWidth} × {bitmap.PixelHeight}";
            }
            catch (Exception ex)
            {
                MessageBox.Show($"加载图片失败: {ex.Message}", "错误", MessageBoxButton.OK, MessageBoxImage.Error);
            }
        }
        
        private void Tool_Checked(object sender, RoutedEventArgs e)
        {
            if (PenTool != null)
                _currentTool = PenTool.IsChecked == true ? ToolType.Pen : 
                               ArrowTool.IsChecked == true ? ToolType.Arrow :
                               RectTool.IsChecked == true ? ToolType.Rectangle : ToolType.Text;
        }
        
        private void ColorBtn_Click(object sender, RoutedEventArgs e)
        {
            if (sender is Button btn && btn.Tag is string colorName)
            {
                _currentColor = colorName switch
                {
                    "Red" => Colors.Red,
                    "Blue" => Colors.Blue,
                    "Green" => Colors.Green,
                    "Yellow" => Colors.Yellow,
                    "White" => Colors.White,
                    "Black" => Colors.Black,
                    _ => Colors.Red
                };
                UpdateColorButtonStyles();
            }
        }
        
        private void UpdateColorButtonStyles()
        {
            // 简单的高亮当前颜色
            RedBtn.BorderBrush = _currentColor == Colors.Red ? Brushes.White : null;
            BlueBtn.BorderBrush = _currentColor == Colors.Blue ? Brushes.White : null;
            GreenBtn.BorderBrush = _currentColor == Colors.Green ? Brushes.White : null;
            YellowBtn.BorderBrush = _currentColor == Colors.Yellow ? Brushes.White : null;
            WhiteBtn.BorderBrush = _currentColor == Colors.White ? Brushes.Gray : null;
            BlackBtn.BorderBrush = _currentColor == Colors.Black ? Brushes.White : null;
        }
        
        private void Canvas_MouseLeftButtonDown(object sender, MouseButtonEventArgs e)
        {
            _startPoint = e.GetPosition(DrawingCanvas);
            _isDrawing = true;
            
            if (_currentTool == ToolType.Text)
            {
                ShowTextInput(_startPoint);
                _isDrawing = false;
                return;
            }
            
            // 创建预览图形
            if (_currentTool == ToolType.Pen)
            {
                // 画笔创建线条
                var polyline = new Polyline
                {
                    Stroke = new SolidColorBrush(_currentColor),
                    StrokeThickness = StrokeSlider.Value,
                    StrokeLineJoin = PenLineJoin.Round,
                    StrokeStartLineCap = PenLineCap.Round,
                    StrokeEndLineCap = PenLineCap.Round
                };
                polyline.Points.Add(_startPoint);
                DrawingCanvas.Children.Add(polyline);
                _currentShape = polyline;
            }
            else if (_currentTool == ToolType.Arrow || _currentTool == ToolType.Rectangle)
            {
                var shape = _currentTool == ToolType.Arrow ? (UIElement)new Line() : new Rectangle();
                
                if (shape is Line line)
                {
                    line.X1 = _startPoint.X;
                    line.Y1 = _startPoint.Y;
                    line.X2 = _startPoint.X;
                    line.Y2 = _startPoint.Y;
                    line.Stroke = new SolidColorBrush(_currentColor);
                    line.StrokeThickness = StrokeSlider.Value;
                }
                else if (shape is Rectangle rect)
                {
                    Canvas.SetLeft(rect, _startPoint.X);
                    Canvas.SetTop(rect, _startPoint.Y);
                    rect.Width = 0;
                    rect.Height = 0;
                    rect.Stroke = new SolidColorBrush(_currentColor);
                    rect.StrokeThickness = StrokeSlider.Value;
                }
                
                DrawingCanvas.Children.Add(shape);
                _currentShape = shape;
            }
            
            DrawingCanvas.CaptureMouse();
        }
        
        private void Canvas_MouseMove(object sender, MouseEventArgs e)
        {
            if (!_isDrawing || _currentShape == null) return;
            
            var currentPoint = e.GetPosition(DrawingCanvas);
            
            if (_currentTool == ToolType.Pen && _currentShape is Polyline polyline)
            {
                polyline.Points.Add(currentPoint);
            }
            else if (_currentTool == ToolType.Arrow && _currentShape is Line line)
            {
                line.X2 = currentPoint.X;
                line.Y2 = currentPoint.Y;
            }
            else if (_currentTool == ToolType.Rectangle && _currentShape is Rectangle rect)
            {
                var x = Math.Min(_startPoint.X, currentPoint.X);
                var y = Math.Min(_startPoint.Y, currentPoint.Y);
                var width = Math.Abs(currentPoint.X - _startPoint.X);
                var height = Math.Abs(currentPoint.Y - _startPoint.Y);
                
                Canvas.SetLeft(rect, x);
                Canvas.SetTop(rect, y);
                rect.Width = width;
                rect.Height = height;
            }
        }
        
        private void Canvas_MouseLeftButtonUp(object sender, MouseButtonEventArgs e)
        {
            if (!_isDrawing) return;
            
            _isDrawing = false;
            DrawingCanvas.ReleaseMouseCapture();
            
            // 处理箭头
            if (_currentTool == ToolType.Arrow && _currentShape is Line arrowLine)
            {
                AddArrowHead(arrowLine);
            }
            
            if (_currentShape != null)
            {
                _undoStack.Add(_currentShape);
            }
            _currentShape = null;
        }
        
        private void AddArrowHead(Line line)
        {
            const double arrowSize = 15;
            var dx = line.X2 - line.X1;
            var dy = line.Y2 - line.Y1;
            var length = Math.Sqrt(dx * dx + dy * dy);
            if (length < 5) return;
            
            var angle = Math.Atan2(dy, dx);
            var arrowAngle = Math.PI / 6; // 30度
            
            var x1 = line.X2 - arrowSize * Math.Cos(angle + arrowAngle);
            var y1 = line.Y2 - arrowSize * Math.Sin(angle + arrowAngle);
            var x2 = line.X2 - arrowSize * Math.Cos(angle - arrowAngle);
            var y2 = line.Y2 - arrowSize * Math.Sin(angle - arrowAngle);
            
            var arrow1 = new Line
            {
                X1 = line.X2,
                Y1 = line.Y2,
                X2 = x1,
                Y2 = y1,
                Stroke = line.Stroke,
                StrokeThickness = line.StrokeThickness
            };
            
            var arrow2 = new Line
            {
                X1 = line.X2,
                Y1 = line.Y2,
                X2 = x2,
                Y2 = y2,
                Stroke = line.Stroke,
                StrokeThickness = line.StrokeThickness
            };
            
            DrawingCanvas.Children.Add(arrow1);
            DrawingCanvas.Children.Add(arrow2);
            
            _undoStack.Add(arrow1);
            _undoStack.Add(arrow2);
        }
        
        private void ShowTextInput(Point position)
        {
            // 先停止当前的绘图操作
            _isDrawing = false;
            DrawingCanvas.ReleaseMouseCapture();
            
            var textBox = new TextBox
            {
                FontSize = 18,
                FontWeight = FontWeights.Bold,
                Foreground = new SolidColorBrush(_currentColor),
                Background = Brushes.Transparent,
                BorderThickness = new Thickness(1),
                BorderBrush = new SolidColorBrush(_currentColor),
                MinWidth = 100,
                AcceptsReturn = false,
                Padding = new Thickness(2)
            };
            
            Canvas.SetLeft(textBox, position.X);
            Canvas.SetTop(textBox, position.Y);
            DrawingCanvas.Children.Add(textBox);
            
            // 延迟聚焦，确保 TextBox 已经添加到视觉树
            Dispatcher.BeginInvoke(new Action(() =>
            {
                textBox.Focus();
            }), System.Windows.Threading.DispatcherPriority.Input);
            
            // 处理失去焦点事件
            textBox.LostFocus += (s, e) =>
            {
                Dispatcher.BeginInvoke(new Action(() =>
                {
                    if (string.IsNullOrWhiteSpace(textBox.Text))
                    {
                        DrawingCanvas.Children.Remove(textBox);
                    }
                    else
                    {
                        _undoStack.Add(textBox);
                        // 将 TextBox 转换为固定文本
                        ConvertTextBoxToText(textBox, position);
                    }
                }), System.Windows.Threading.DispatcherPriority.Render);
            };
            
            textBox.KeyDown += (s, e) =>
            {
                if (e.Key == Key.Enter)
                {
                    Keyboard.ClearFocus();
                    e.Handled = true;
                }
                else if (e.Key == Key.Escape)
                {
                    textBox.Text = "";
                    Keyboard.ClearFocus();
                    e.Handled = true;
                }
            };
        }
        
        /// <summary>
        /// 将 TextBox 转换为不可编辑的 TextBlock
        /// </summary>
        private void ConvertTextBoxToText(TextBox textBox, Point position)
        {
            var text = textBox.Text;
            var color = textBox.Foreground;
            
            // 移除 TextBox
            DrawingCanvas.Children.Remove(textBox);
            _undoStack.Remove(textBox);
            
            // 创建 TextBlock
            var textBlock = new TextBlock
            {
                Text = text,
                FontSize = 18,
                FontWeight = FontWeights.Bold,
                Foreground = color,
                Background = Brushes.Transparent
            };
            
            Canvas.SetLeft(textBlock, position.X);
            Canvas.SetTop(textBlock, position.Y);
            DrawingCanvas.Children.Add(textBlock);
            _undoStack.Add(textBlock);
        }
        
        private void UndoBtn_Click(object sender, RoutedEventArgs e)
        {
            if (_undoStack.Count > 0)
            {
                var last = _undoStack[_undoStack.Count - 1];
                DrawingCanvas.Children.Remove(last);
                _undoStack.RemoveAt(_undoStack.Count - 1);
                StatusText.Text = $"撤销成功，剩余 {_undoStack.Count} 个操作";
            }
            else
            {
                StatusText.Text = "没有可撤销的操作";
            }
        }
        
        private void ClearBtn_Click(object sender, RoutedEventArgs e)
        {
            if (MessageBox.Show("确定要清空所有标注吗？", "确认", MessageBoxButton.YesNo, MessageBoxImage.Question) == MessageBoxResult.Yes)
            {
                // 保留图片，移除所有标注
                var toRemove = new List<UIElement>();
                foreach (UIElement child in DrawingCanvas.Children)
                {
                    if (child != BackgroundImage)
                    {
                        toRemove.Add(child);
                    }
                }
                
                foreach (var child in toRemove)
                {
                    DrawingCanvas.Children.Remove(child);
                }
                
                _undoStack.Clear();
                StatusText.Text = "已清空所有标注";
            }
        }
        
        private void SaveBtn_Click(object sender, RoutedEventArgs e)
        {
            try
            {
                if (BackgroundImage.Source is not BitmapSource bitmapSource)
                {
                    MessageBox.Show("无法获取图片", "错误", MessageBoxButton.OK, MessageBoxImage.Error);
                    return;
                }

                int width = _imagePixelWidth;
                int height = _imagePixelHeight;
                if (width <= 0 || height <= 0)
                {
                    width = bitmapSource.PixelWidth;
                    height = bitmapSource.PixelHeight;
                }

                // 使用 DrawingVisual 直接按像素尺寸绘制，避免 Canvas 布局产生空白
                var dv = new DrawingVisual();
                using (var dc = dv.RenderOpen())
                {
                    // 1. 先画背景图（完整尺寸，无空白）
                    dc.DrawImage(bitmapSource, new Rect(0, 0, width, height));

                    // 2. 再画所有标注（仅复制在截图范围内的）
                    foreach (UIElement child in DrawingCanvas.Children)
                    {
                        if (child == BackgroundImage) continue;

                        if (child is Line line)
                        {
                            var brush = line.Stroke ?? Brushes.Black;
                            var pen = new Pen(brush, line.StrokeThickness);
                            dc.DrawLine(pen, new Point(line.X1, line.Y1), new Point(line.X2, line.Y2));
                        }
                        else if (child is Polyline polyline && polyline.Points.Count >= 2)
                        {
                            var stream = new System.Windows.Media.StreamGeometry();
                            using (var ctx = stream.Open())
                            {
                                ctx.BeginFigure(polyline.Points[0], false, false);
                                for (int i = 1; i < polyline.Points.Count; i++)
                                    ctx.LineTo(polyline.Points[i], true, false);
                            }
                            stream.Freeze();
                            var plPen = new Pen(polyline.Stroke ?? Brushes.Black, polyline.StrokeThickness);
                            dc.DrawGeometry(null, plPen, stream);
                        }
                        else if (child is Rectangle rect)
                        {
                            double left = double.IsNaN(Canvas.GetLeft(child)) ? 0 : Canvas.GetLeft(child);
                            double top = double.IsNaN(Canvas.GetTop(child)) ? 0 : Canvas.GetTop(child);
                            var rectPen = new Pen(rect.Stroke ?? Brushes.Black, rect.StrokeThickness);
                            dc.DrawRectangle(rect.Fill, rectPen, new Rect(left, top, rect.Width, rect.Height));
                        }
                        else if (child is TextBlock textBlock)
                        {
                            double left = double.IsNaN(Canvas.GetLeft(child)) ? 0 : Canvas.GetLeft(child);
                            double top = double.IsNaN(Canvas.GetTop(child)) ? 0 : Canvas.GetTop(child);
                            var ft = new FormattedText(
                                textBlock.Text ?? "",
                                System.Globalization.CultureInfo.CurrentCulture,
                                FlowDirection.LeftToRight,
                                new Typeface(textBlock.FontFamily, textBlock.FontStyle, textBlock.FontWeight, textBlock.FontStretch),
                                textBlock.FontSize,
                                textBlock.Foreground ?? Brushes.Black,
                                null,
                                VisualTreeHelper.GetDpi(this).PixelsPerDip);
                            dc.DrawText(ft, new Point(left, top));
                        }
                    }
                }

                var renderBitmap = new RenderTargetBitmap(width, height, 96, 96, PixelFormats.Pbgra32);
                renderBitmap.Render(dv);

                var encoder = new PngBitmapEncoder();
                encoder.Frames.Add(BitmapFrame.Create(renderBitmap));

                using var ms = new MemoryStream();
                encoder.Save(ms);
                EditedImageBytes = ms.ToArray();

                var dialog = new Microsoft.Win32.SaveFileDialog
                {
                    Filter = "PNG 图片|*.png|JPEG 图片|*.jpg",
                    FileName = $"截图_{DateTime.Now:yyyyMMdd_HHmmss}.png"
                };

                // 让“另存为”盖住桌面部件：编辑器临时置顶 + 钩子把系统对话框设为 TOPMOST
                bool wasTopmost = Topmost;
                try
                {
                    Topmost = true;
                    Activate();
                    InstallSaveDialogTopmostHook();
                    if (dialog.ShowDialog(this) == true)
                    {
                        File.WriteAllBytes(dialog.FileName, EditedImageBytes);
                        StatusText.Text = $"已保存到: {dialog.FileName}";

                        MessageBox.Show($"图片已保存到:\n{dialog.FileName}", "保存成功", MessageBoxButton.OK, MessageBoxImage.Information);
                        DialogResult = true;
                        Close();
                    }
                }
                finally
                {
                    UninstallSaveDialogTopmostHook();
                    Topmost = wasTopmost;
                }
            }
            catch (Exception ex)
            {
                MessageBox.Show($"保存失败: {ex.Message}\n\n{ex.StackTrace}", "错误", MessageBoxButton.OK, MessageBoxImage.Error);
            }
        }
        
        /// <summary>
        /// 克隆 Shape 元素
        /// </summary>
        private Shape CloneShape(Shape source)
        {
            Shape? target = null;
            
            if (source is Line line)
            {
                target = new Line
                {
                    X1 = line.X1,
                    Y1 = line.Y1,
                    X2 = line.X2,
                    Y2 = line.Y2,
                    Stroke = line.Stroke,
                    StrokeThickness = line.StrokeThickness
                };
            }
            else if (source is Rectangle rect)
            {
                target = new Rectangle
                {
                    Width = rect.Width,
                    Height = rect.Height,
                    Stroke = rect.Stroke,
                    StrokeThickness = rect.StrokeThickness,
                    Fill = rect.Fill
                };
            }
            else if (source is Polyline polyline)
            {
                target = new Polyline
                {
                    Points = new PointCollection(polyline.Points),
                    Stroke = polyline.Stroke,
                    StrokeThickness = polyline.StrokeThickness,
                    StrokeLineJoin = polyline.StrokeLineJoin,
                    StrokeStartLineCap = polyline.StrokeStartLineCap,
                    StrokeEndLineCap = polyline.StrokeEndLineCap
                };
            }
            else if (source is Ellipse ellipse)
            {
                target = new Ellipse
                {
                    Width = ellipse.Width,
                    Height = ellipse.Height,
                    Stroke = ellipse.Stroke,
                    StrokeThickness = ellipse.StrokeThickness,
                    Fill = ellipse.Fill
                };
            }
            
            return target!;
        }
        
        private void CancelBtn_Click(object sender, RoutedEventArgs e)
        {
            if (MessageBox.Show("确定要放弃所有修改吗？", "确认", MessageBoxButton.YesNo, MessageBoxImage.Question) == MessageBoxResult.Yes)
            {
                DialogResult = false;
                Close();
            }
        }
    }
}
