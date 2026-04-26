using System;
using System.Collections.Generic;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Media;
using System.Windows.Shapes;
using System.Windows.Threading;

namespace WidgetContainer.Widgets
{
    /// <summary>
    /// 时钟小部件 - 支持7种样式
    /// 0: 数字时钟, 1: 模拟时钟, 2: 翻页时钟, 3: 极简时钟, 4: 世界时钟, 5: 艺术时钟, 6: 日历时钟
    /// </summary>
    public partial class ClockWidgetWindow : WidgetWindow
    {
        public override string WidgetType => "clock";
        
        private readonly DispatcherTimer _timer;
        private bool _showSeconds = true;
        private bool _show24Hour = true;
        private int _styleIndex = 0; // 当前样式索引
        
        // 世界时钟城市配置
        private readonly (string Name, int Offset)[] _worldCities = new[]
        {
            ("北京", 8),
            ("东京", 9),
            ("纽约", -5),
            ("伦敦", 0)
        };
        
        public ClockWidgetWindow()
        {
            InitializeComponent();
            
            // 初始化世界时钟面板
            InitializeWorldClockPanel();
            
            // 设置定时器，每秒更新
            _timer = new DispatcherTimer
            {
                Interval = TimeSpan.FromSeconds(1)
            };
            _timer.Tick += OnTimerTick;
            _timer.Start();
            
            // 立即更新一次
            UpdateTime();
        }
        
        /// <summary>
        /// 初始化世界时钟面板
        /// </summary>
        private void InitializeWorldClockPanel()
        {
            WorldClockStack.Children.Clear();
            foreach (var city in _worldCities)
            {
                var row = new Grid { Margin = new Thickness(0, 6, 0, 6) };
                row.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });
                row.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });
                
                var cityName = new TextBlock
                {
                    Text = city.Name,
                    Foreground = new SolidColorBrush(Color.FromArgb(204, 255, 255, 255)),
                    FontSize = 13,
                    VerticalAlignment = VerticalAlignment.Center
                };
                Grid.SetColumn(cityName, 0);
                
                var timeText = new TextBlock
                {
                    Tag = city.Offset, // 存储时区偏移
                    Foreground = Brushes.White,
                    FontSize = 18,
                    FontWeight = FontWeights.Bold,
                    FontFamily = new FontFamily("Consolas"),
                    VerticalAlignment = VerticalAlignment.Center
                };
                Grid.SetColumn(timeText, 1);
                
                row.Children.Add(cityName);
                row.Children.Add(timeText);
                WorldClockStack.Children.Add(row);
            }
        }

        private void OnTimerTick(object? sender, EventArgs e)
        {
            UpdateTime();
        }
        
        /// <summary>
        /// 更新时间显示 - 根据当前样式
        /// </summary>
        private void UpdateTime()
        {
            var now = DateTime.Now;
            var dayOfWeek = GetDayOfWeekChinese(now.DayOfWeek);
            
            switch (_styleIndex)
            {
                case 0: // 数字时钟
                    UpdateDigitalClock(now, dayOfWeek);
                    break;
                case 1: // 模拟时钟
                    DrawAnalogClock(now);
                    break;
                case 2: // 翻页时钟
                    UpdateFlipClock(now);
                    break;
                case 3: // 极简时钟
                    UpdateMinimalClock(now);
                    break;
                case 4: // 世界时钟
                    UpdateWorldClock(now);
                    break;
                case 5: // 艺术时钟
                    DrawArtisticClock(now);
                    break;
                case 6: // 日历时钟
                    UpdateCalendarClock(now, dayOfWeek);
                    break;
            }
        }
        
        /// <summary>
        /// 获取中文星期
        /// </summary>
        private string GetDayOfWeekChinese(DayOfWeek day)
        {
            return day switch
            {
                DayOfWeek.Sunday => "星期日",
                DayOfWeek.Monday => "星期一",
                DayOfWeek.Tuesday => "星期二",
                DayOfWeek.Wednesday => "星期三",
                DayOfWeek.Thursday => "星期四",
                DayOfWeek.Friday => "星期五",
                DayOfWeek.Saturday => "星期六",
                _ => ""
            };
        }
        
        #region 数字时钟 (Style 0)
        private void UpdateDigitalClock(DateTime now, string dayOfWeek)
        {
            if (_showSeconds)
            {
                DigitalTimeText.Text = _show24Hour 
                    ? now.ToString("HH:mm:ss") 
                    : now.ToString("hh:mm:ss tt");
            }
            else
            {
                DigitalTimeText.Text = _show24Hour 
                    ? now.ToString("HH:mm") 
                    : now.ToString("hh:mm tt");
            }
            DigitalDateText.Text = $"{now:yyyy年M月d日} {dayOfWeek}";
        }
        #endregion
        
        #region 模拟时钟 (Style 1)
        private void DrawAnalogClock(DateTime now)
        {
            AnalogCanvas.Children.Clear();
            
            var width = AnalogCanvas.ActualWidth;
            var height = AnalogCanvas.ActualHeight;
            if (width <= 0 || height <= 0) return;
            
            var centerX = width / 2;
            var centerY = height / 2;
            var radius = Math.Min(width, height) / 2 * 0.85;
            
            // 绘制刻度
            for (int i = 0; i < 12; i++)
            {
                var angle = (i * 30 - 90) * Math.PI / 180;
                var startR = radius * 0.8;
                var endR = radius * 0.95;
                
                var line = new Line
                {
                    X1 = centerX + startR * Math.Cos(angle),
                    Y1 = centerY + startR * Math.Sin(angle),
                    X2 = centerX + endR * Math.Cos(angle),
                    Y2 = centerY + endR * Math.Sin(angle),
                    Stroke = new SolidColorBrush(Color.FromArgb(128, 255, 255, 255)),
                    StrokeThickness = 1.5
                };
                AnalogCanvas.Children.Add(line);
            }
            
            // 时针
            var hourAngle = ((now.Hour % 12) + now.Minute / 60.0) * 30 - 90;
            DrawHand(centerX, centerY, radius * 0.5, hourAngle, Brushes.White, 4);
            
            // 分针
            var minuteAngle = (now.Minute + now.Second / 60.0) * 6 - 90;
            DrawHand(centerX, centerY, radius * 0.7, minuteAngle, Brushes.White, 3);
            
            // 秒针
            var secondAngle = now.Second * 6.0 - 90;
            DrawHand(centerX, centerY, radius * 0.8, secondAngle, Brushes.Red, 1.5);
            
            // 中心点
            var centerDot = new Ellipse
            {
                Width = 8,
                Height = 8,
                Fill = Brushes.Red
            };
            Canvas.SetLeft(centerDot, centerX - 4);
            Canvas.SetTop(centerDot, centerY - 4);
            AnalogCanvas.Children.Add(centerDot);
        }
        
        private void DrawHand(double cx, double cy, double length, double angleDeg, System.Windows.Media.Brush color, double thickness)
        {
            var angle = angleDeg * Math.PI / 180;
            var line = new Line
            {
                X1 = cx,
                Y1 = cy,
                X2 = cx + length * Math.Cos(angle),
                Y2 = cy + length * Math.Sin(angle),
                Stroke = color,
                StrokeThickness = thickness,
                StrokeStartLineCap = PenLineCap.Round,
                StrokeEndLineCap = PenLineCap.Round
            };
            AnalogCanvas.Children.Add(line);
        }
        #endregion

        #region 翻页时钟 (Style 2)
        private void UpdateFlipClock(DateTime now)
        {
            FlipHourText.Text = now.Hour.ToString("D2");
            FlipMinuteText.Text = now.Minute.ToString("D2");
            FlipSecondText.Text = now.Second.ToString("D2");
        }
        #endregion
        
        #region 极简时钟 (Style 3)
        private void UpdateMinimalClock(DateTime now)
        {
            MinimalTimeText.Text = now.ToString("HH:mm");
        }
        #endregion
        
        #region 世界时钟 (Style 4)
        private void UpdateWorldClock(DateTime now)
        {
            var utcNow = now.ToUniversalTime();
            foreach (var child in WorldClockStack.Children)
            {
                if (child is Grid row)
                {
                    foreach (var item in row.Children)
                    {
                        if (item is TextBlock tb && tb.Tag is int offset)
                        {
                            var localTime = utcNow.AddHours(offset);
                            tb.Text = localTime.ToString("HH:mm");
                        }
                    }
                }
            }
        }
        #endregion
        
        #region 艺术时钟 (Style 5)
        private void DrawArtisticClock(DateTime now)
        {
            ArtisticCanvas.Children.Clear();
            
            var width = ArtisticCanvas.ActualWidth;
            var height = ArtisticCanvas.ActualHeight;
            if (width <= 0 || height <= 0) return;
            
            var centerX = width / 2;
            var centerY = height / 2;
            var size = Math.Min(width, height) * 0.6;
            var radius = size / 2;
            var strokeWidth = Math.Max(size * 0.06, 4);
            
            // 背景圆环
            var bgCircle = new Ellipse
            {
                Width = size,
                Height = size,
                Stroke = new SolidColorBrush(Color.FromArgb(51, 255, 255, 255)),
                StrokeThickness = strokeWidth,
                Fill = Brushes.Transparent
            };
            Canvas.SetLeft(bgCircle, centerX - radius);
            Canvas.SetTop(bgCircle, centerY - radius);
            ArtisticCanvas.Children.Add(bgCircle);
            
            // 进度圆弧 (秒针进度)
            var progress = now.Second / 60.0;
            var arcPath = CreateArcPath(centerX, centerY, radius - strokeWidth / 2, progress, strokeWidth, Brushes.White);
            ArtisticCanvas.Children.Add(arcPath);
            
            // 中间时间文字
            var timeText = new TextBlock
            {
                Text = now.ToString("HH:mm"),
                Foreground = Brushes.White,
                FontSize = size * 0.24,
                FontWeight = FontWeights.Bold,
                FontFamily = new FontFamily("Segoe UI")
            };
            timeText.Measure(new Size(double.PositiveInfinity, double.PositiveInfinity));
            Canvas.SetLeft(timeText, centerX - timeText.DesiredSize.Width / 2);
            Canvas.SetTop(timeText, centerY - timeText.DesiredSize.Height / 2);
            ArtisticCanvas.Children.Add(timeText);
        }
        
        /// <summary>
        /// 创建圆弧路径
        /// </summary>
        private Path CreateArcPath(double cx, double cy, double radius, double progress, double strokeWidth, System.Windows.Media.Brush stroke)
        {
            var startAngle = -90.0; // 从顶部开始
            var sweepAngle = progress * 360;
            
            var startRad = startAngle * Math.PI / 180;
            var endRad = (startAngle + sweepAngle) * Math.PI / 180;
            
            var startX = cx + radius * Math.Cos(startRad);
            var startY = cy + radius * Math.Sin(startRad);
            var endX = cx + radius * Math.Cos(endRad);
            var endY = cy + radius * Math.Sin(endRad);
            
            var isLargeArc = sweepAngle > 180;
            
            var pathFigure = new PathFigure
            {
                StartPoint = new Point(startX, startY),
                IsClosed = false
            };
            
            pathFigure.Segments.Add(new ArcSegment
            {
                Point = new Point(endX, endY),
                Size = new Size(radius, radius),
                IsLargeArc = isLargeArc,
                SweepDirection = SweepDirection.Clockwise
            });
            
            var pathGeometry = new PathGeometry();
            pathGeometry.Figures.Add(pathFigure);
            
            return new Path
            {
                Data = pathGeometry,
                Stroke = stroke,
                StrokeThickness = strokeWidth,
                StrokeStartLineCap = PenLineCap.Round,
                StrokeEndLineCap = PenLineCap.Round
            };
        }
        #endregion
        
        #region 日历时钟 (Style 6)
        private void UpdateCalendarClock(DateTime now, string dayOfWeek)
        {
            CalendarMonth.Text = $"{now.Month:D2}月";
            CalendarDay.Text = now.Day.ToString();
            CalendarWeekday.Text = dayOfWeek;
            CalendarTime.Text = now.ToString("HH:mm");
            CalendarSecond.Text = $":{now.Second:D2}";
        }
        #endregion

        /// <summary>
        /// 切换时钟样式
        /// </summary>
        private void SwitchStyle(int styleIndex)
        {
            _styleIndex = Math.Clamp(styleIndex, 0, 6);
            
            // 隐藏所有面板
            DigitalClockPanel.Visibility = Visibility.Collapsed;
            AnalogClockPanel.Visibility = Visibility.Collapsed;
            FlipClockPanel.Visibility = Visibility.Collapsed;
            MinimalClockPanel.Visibility = Visibility.Collapsed;
            WorldClockPanel.Visibility = Visibility.Collapsed;
            ArtisticClockPanel.Visibility = Visibility.Collapsed;
            CalendarClockPanel.Visibility = Visibility.Collapsed;
            
            // 显示当前样式面板
            switch (_styleIndex)
            {
                case 0:
                    DigitalClockPanel.Visibility = Visibility.Visible;
                    break;
                case 1:
                    AnalogClockPanel.Visibility = Visibility.Visible;
                    break;
                case 2:
                    FlipClockPanel.Visibility = Visibility.Visible;
                    break;
                case 3:
                    MinimalClockPanel.Visibility = Visibility.Visible;
                    break;
                case 4:
                    WorldClockPanel.Visibility = Visibility.Visible;
                    break;
                case 5:
                    ArtisticClockPanel.Visibility = Visibility.Visible;
                    break;
                case 6:
                    CalendarClockPanel.Visibility = Visibility.Visible;
                    break;
            }
            
            // 更新背景渐变色
            UpdateStyleGradient();
            
            // 立即更新时间显示
            UpdateTime();
        }
        
        /// <summary>
        /// 根据样式更新背景
        /// Style 0 使用毛玻璃半透明效果，其他样式使用纯色背景
        /// </summary>
        private void UpdateStyleGradient()
        {
            Color bgColor;
            
            switch (_styleIndex)
            {
                case 0: // 数字时钟 - 毛玻璃半透明深灰
                    bgColor = Color.FromArgb(176, 32, 32, 32); // #B0202020
                    break;
                case 1: // 模拟时钟 - 深灰渐变
                    bgColor = Color.FromArgb(224, 44, 62, 80);
                    break;
                case 2: // 翻页时钟 - 黑色
                    bgColor = Color.FromArgb(224, 26, 26, 26);
                    break;
                case 3: // 极简时钟 - 浅灰（毛玻璃白）
                    bgColor = Color.FromArgb(200, 245, 245, 245);
                    break;
                case 4: // 世界时钟 - 靛蓝
                    bgColor = Color.FromArgb(224, 48, 63, 159);
                    break;
                case 5: // 艺术时钟 - 粉色
                    bgColor = Color.FromArgb(224, 236, 64, 122);
                    break;
                case 6: // 日历时钟 - 青色
                    bgColor = Color.FromArgb(224, 0, 121, 107);
                    break;
                default:
                    bgColor = Color.FromArgb(176, 32, 32, 32);
                    break;
            }
            
            BackgroundBrush.Color = bgColor;
        }
        
        protected override void OnOpacityChanged(double opacity)
        {
            // 更新背景透明度
            var color = BackgroundBrush.Color;
            BackgroundBrush.Color = Color.FromArgb(
                (byte)(opacity * 255 * 0.69), // 基础透明度约 0.69
                color.R, color.G, color.B);
        }
        
        public override void UpdateConfig(Dictionary<string, object> config)
        {
            if (config.TryGetValue("showSeconds", out var showSeconds))
            {
                _showSeconds = Convert.ToBoolean(showSeconds);
            }
            if (config.TryGetValue("show24Hour", out var show24Hour))
            {
                _show24Hour = Convert.ToBoolean(show24Hour);
            }
            // 处理时钟样式
            if (config.TryGetValue("clockStyle", out var clockStyle))
            {
                SwitchStyle(Convert.ToInt32(clockStyle));
            }
            else if (config.TryGetValue("style", out var style))
            {
                SwitchStyle(Convert.ToInt32(style));
            }
            UpdateTime();
        }
        
        public override Dictionary<string, object> GetConfig()
        {
            return new Dictionary<string, object>
            {
                ["showSeconds"] = _showSeconds,
                ["show24Hour"] = _show24Hour,
                ["clockStyle"] = _styleIndex
            };
        }
        
        protected override void OnClosed(EventArgs e)
        {
            _timer.Stop();
            base.OnClosed(e);
        }
    }
}
