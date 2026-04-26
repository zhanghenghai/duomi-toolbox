using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using System.Text.Json;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Media;
using System.Windows.Threading;

namespace WidgetContainer.Widgets
{
    /// <summary>
    /// 倒计时小部件 - 支持显示多个倒计时列表
    /// </summary>
    public partial class CountdownWidgetWindow : WidgetWindow
    {
        public override string WidgetType => "countdown";
        
        private readonly DispatcherTimer _timer;
        private List<CountdownItem> _countdowns = new();
        
        public CountdownWidgetWindow()
        {
            InitializeComponent();
            
            // 设置定时器，每秒更新倒计时显示
            _timer = new DispatcherTimer
            {
                Interval = TimeSpan.FromSeconds(1)
            };
            _timer.Tick += (s, e) => UpdateCountdownDisplay();
            _timer.Start();
            
            // 初始加载
            LoadCountdownsFromPreferences();
        }
        
        private void LoadCountdownsFromPreferences()
        {
            // 默认显示空状态，等待 Flutter 端发送数据
            _countdowns.Clear();
            UpdateCountdownDisplay();
        }
        
        private void UpdateCountdownDisplay()
        {
            Dispatcher.Invoke(() =>
            {
                CountdownListPanel.Children.Clear();
                
                if (_countdowns.Count == 0)
                {
                    // 显示空状态
                    EmptyStatePanel.Visibility = Visibility.Visible;
                    CountdownScrollViewer.Visibility = Visibility.Collapsed;
                    // 设置默认高度 (考虑 DPI 缩放，如果没有则保持当前高度或设为默认)
                    return;
                }
                
                // 隐藏空状态，显示列表
                EmptyStatePanel.Visibility = Visibility.Collapsed;
                CountdownScrollViewer.Visibility = Visibility.Visible;
                
                // 为每个倒计时项创建UI
                foreach (var item in _countdowns)
                {
                    var itemPanel = CreateCountdownItemPanel(item);
                    CountdownListPanel.Children.Add(itemPanel);
                }
                
                // 动态调整窗口高度
                AdjustWindowHeight();
            });
        }
        
        /// <summary>
        /// 根据倒计时项目数量动态调整窗口高度
        /// </summary>
        private void AdjustWindowHeight()
        {
            const double baseItemHeight = 68; // 每个倒计时项的基准高度
            const double baseMinHeight = 160; // 基准最小高度
            const double baseMaxHeight = 400; // 基准最大高度
            const double basePadding = 24; // 基准上下内边距
            
            // 计算所需高度（DIPs）
            var targetHeight = (_countdowns.Count * baseItemHeight) + basePadding;
            
            // 限制在最小和最大高度之间
            targetHeight = Math.Max(baseMinHeight, Math.Min(baseMaxHeight, targetHeight));
            
            // 只有当高度变化显著时才更新，避免频繁微调
            if (Math.Abs(Height - targetHeight) > 1.0)
            {
                Height = targetHeight;
                Logger.Info($"动态调整倒计时小部件高度: {_countdowns.Count} 项 → {Height}px");
            }
        }
        
        private Border CreateCountdownItemPanel(CountdownItem item)
        {
            var remaining = item.targetDate - DateTime.Now;
            var days = remaining.Days;
            var hours = remaining.Hours;
            var minutes = remaining.Minutes;
            
            // 创建容器
            var container = new Border
            {
                Background = new SolidColorBrush(Color.FromArgb(26, 255, 255, 255)),
                CornerRadius = new CornerRadius(10),
                Padding = new Thickness(10, 8, 10, 8),
                Margin = new Thickness(0, 0, 0, 8)
            };
            
            var grid = new Grid();
            grid.RowDefinitions.Add(new RowDefinition { Height = GridLength.Auto });
            grid.RowDefinitions.Add(new RowDefinition { Height = GridLength.Auto });
            
            // 事件名称
            var nameText = new TextBlock
            {
                Text = item.name,
                Foreground = Brushes.White,
                FontSize = 13,
                FontWeight = FontWeights.SemiBold,
                HorizontalAlignment = HorizontalAlignment.Center,
                TextTrimming = TextTrimming.CharacterEllipsis,
                Margin = new Thickness(0, 0, 0, 6)
            };
            Grid.SetRow(nameText, 0);
            grid.Children.Add(nameText);
            
            // 倒计时数字行
            var timePanel = new StackPanel
            {
                Orientation = Orientation.Horizontal,
                HorizontalAlignment = HorizontalAlignment.Center
            };
            
            timePanel.Children.Add(CreateTimeUnit(days.ToString(), "天"));
            timePanel.Children.Add(CreateSeparator());
            timePanel.Children.Add(CreateTimeUnit(hours.ToString("D2"), "时"));
            timePanel.Children.Add(CreateSeparator());
            timePanel.Children.Add(CreateTimeUnit(minutes.ToString("D2"), "分"));
            
            Grid.SetRow(timePanel, 1);
            grid.Children.Add(timePanel);
            
            container.Child = grid;
            return container;
        }
        
        private StackPanel CreateTimeUnit(string value, string label)
        {
            var panel = new StackPanel
            {
                HorizontalAlignment = HorizontalAlignment.Center,
                Margin = new Thickness(2, 0, 2, 0)
            };
            
            var valueText = new TextBlock
            {
                Text = value,
                Foreground = Brushes.White,
                FontSize = 16,
                FontWeight = FontWeights.Bold,
                FontFamily = new FontFamily("Consolas"),
                HorizontalAlignment = HorizontalAlignment.Center
            };
            
            var labelText = new TextBlock
            {
                Text = label,
                Foreground = new SolidColorBrush(Color.FromArgb(178, 255, 255, 255)),
                FontSize = 9,
                HorizontalAlignment = HorizontalAlignment.Center
            };
            
            panel.Children.Add(valueText);
            panel.Children.Add(labelText);
            return panel;
        }
        
        private TextBlock CreateSeparator()
        {
            return new TextBlock
            {
                Text = ":",
                Foreground = new SolidColorBrush(Color.FromArgb(128, 255, 255, 255)),
                FontSize = 14,
                FontWeight = FontWeights.Bold,
                Margin = new Thickness(0, 0, 0, 0),
                VerticalAlignment = VerticalAlignment.Center
            };
        }
        
        protected override void OnOpacityChanged(double opacity)
        {
            // 更新背景透明度
            if (ContentBorder.Background is SolidColorBrush brush)
            {
                var color = brush.Color;
                ContentBorder.Background = new SolidColorBrush(Color.FromArgb(
                    (byte)(opacity * 255 * 0.69),
                    color.R, color.G, color.B));
            }
        }
        
        public override void UpdateConfig(Dictionary<string, object> config)
        {
            try
            {
                // 从配置中读取倒计时列表
                if (config.TryGetValue("countdownItems", out var itemsObj))
                {
                    // 解析 JSON 数据
                    var json = JsonSerializer.Serialize(itemsObj);
                    var items = JsonSerializer.Deserialize<List<CountdownItem>>(json);
                    
                    if (items != null)
                    {
                        _countdowns = items
                            .Where(c => c.targetDate > DateTime.Now) // 过滤已过期的
                            .OrderBy(c => c.targetDate) // 按日期排序
                            .Take(5) // 最多显示5个
                            .ToList();
                        
                        Logger.Info($"收到倒计时数据: {_countdowns.Count} 个项目");
                    }
                    else
                    {
                        _countdowns.Clear();
                    }
                    
                    UpdateCountdownDisplay();
                }
            }
            catch (Exception ex)
            {
                Logger.Error($"更新倒计时配置失败: {ex.Message}");
            }
        }
        
        public override Dictionary<string, object> GetConfig()
        {
            return new Dictionary<string, object>();
        }
        
        protected override void OnClosed(EventArgs e)
        {
            _timer.Stop();
            base.OnClosed(e);
        }
    }
    
    /// <summary>
    /// 倒计时项数据模型
    /// </summary>
    public class CountdownItem
    {
        public string name { get; set; } = "";
        public DateTime targetDate { get; set; }
    }
}
