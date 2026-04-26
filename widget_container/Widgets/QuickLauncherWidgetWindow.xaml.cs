using System.Collections.Generic;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Input;
using System.Windows.Media;

namespace WidgetContainer.Widgets
{
    /// <summary>
    /// 快捷启动按钮配置
    /// </summary>
    public class LauncherButton
    {
        public string Icon { get; set; } = "📁";
        public string Label { get; set; } = "按钮";
        public string Action { get; set; } = ""; // 导航路由或命令
    }
    
    /// <summary>
    /// 快捷启动小部件
    /// 提供常用 Windows 系统工具的快速访问入口
    /// 默认包含：设置、计算器、终端、任务管理器、控制面板、资源管理器
    /// </summary>
    public partial class QuickLauncherWidgetWindow : WidgetWindow
    {
        public override string WidgetType => "quick_launcher";
        
        private List<LauncherButton> _buttons = new();
        
        // 默认按钮配置
        private static readonly List<LauncherButton> DefaultButtons = new()
        {
            new LauncherButton { Icon = "⚙️", Label = "设置", Action = "ms-settings:" },
            new LauncherButton { Icon = "🔢", Label = "计算器", Action = "calc.exe" },
            new LauncherButton { Icon = "💻", Label = "终端", Action = "wt.exe" },
            new LauncherButton { Icon = "📊", Label = "任务管理器", Action = "taskmgr.exe" },
            new LauncherButton { Icon = "🎛️", Label = "控制面板", Action = "control" },
            new LauncherButton { Icon = "📁", Label = "资源管理器", Action = "explorer.exe" }
        };
        
        public QuickLauncherWidgetWindow()
        {
            InitializeComponent();
            _buttons = new List<LauncherButton>(DefaultButtons);
            RenderButtons();
        }
        
        /// <summary>
        /// 渲染按钮
        /// </summary>
        private void RenderButtons()
        {
            ButtonsContainer.Children.Clear();
            
            foreach (var btn in _buttons)
            {
                var button = CreateButton(btn);
                ButtonsContainer.Children.Add(button);
            }
        }
        
        /// <summary>
        /// 创建单个按钮
        /// </summary>
        private Border CreateButton(LauncherButton config)
        {
            var border = new Border
            {
                Margin = new Thickness(2),
                CornerRadius = new CornerRadius(6),
                Background = new SolidColorBrush(Color.FromArgb(40, 255, 255, 255)),
                Cursor = Cursors.Hand,
                IsHitTestVisible = true // 确保可以接收鼠标事件
            };
            
            var stack = new StackPanel
            {
                HorizontalAlignment = HorizontalAlignment.Center,
                VerticalAlignment = VerticalAlignment.Center,
                IsHitTestVisible = false // 让点击穿透到 border
            };
            
            var icon = new TextBlock
            {
                Text = config.Icon,
                FontSize = 16,
                HorizontalAlignment = HorizontalAlignment.Center,
                IsHitTestVisible = false // 让点击穿透到 border
            };
            
            var label = new TextBlock
            {
                Text = config.Label,
                Foreground = new SolidColorBrush(Colors.White),
                FontSize = 9,
                FontFamily = new FontFamily("Microsoft YaHei UI"),
                HorizontalAlignment = HorizontalAlignment.Center,
                Margin = new Thickness(0, 2, 0, 0),
                IsHitTestVisible = false // 让点击穿透到 border
            };
            
            stack.Children.Add(icon);
            stack.Children.Add(label);
            border.Child = stack;
            
            // 悬停效果
            border.MouseEnter += (s, e) =>
            {
                border.Background = new SolidColorBrush(Color.FromArgb(80, 255, 255, 255));
                Logger.Info($"鼠标进入按钮: {config.Label}");
            };
            
            border.MouseLeave += (s, e) =>
            {
                border.Background = new SolidColorBrush(Color.FromArgb(40, 255, 255, 255));
            };
            
            // 点击事件 - 使用 PreviewMouseLeftButtonDown 优先级更高
            border.PreviewMouseLeftButtonDown += (s, e) =>
            {
                e.Handled = true; // 阻止事件冒泡
                Logger.Info($"按钮被点击: {config.Label} -> {config.Action}");
                
                // 直接启动应用
                LaunchWindowsApp(config.Action);
            };
            
            return border;
        }
        
        /// <summary>
        /// 发送导航命令或启动系统应用
        /// </summary>
        private void SendNavigationCommand(string action)
        {
            try
            {
                // 如果是 Windows 应用或命令，直接启动
                if (action.EndsWith(".exe") || action.StartsWith("ms-") || action == "control")
                {
                    LaunchWindowsApp(action);
                }
                else
                {
                    // 否则通过 IPC 发送导航命令
                    // TODO: 实现 IPC 回调机制
                    // IpcServer.Instance?.SendNavigationCommand(action);
                    Logger.Info($"导航命令: {action}");
                }
            }
            catch (Exception ex)
            {
                Logger.Error($"发送导航命令失败: {ex.Message}");
            }
        }
        
        /// <summary>
        /// 启动 Windows 系统应用
        /// </summary>
        private void LaunchWindowsApp(string action)
        {
            try
            {
                System.Diagnostics.Process process = new();
                process.StartInfo.UseShellExecute = true; // 统一设置为 true，确保所有应用都能正常启动
                
                if (action == "control")
                {
                    // 控制面板
                    process.StartInfo.FileName = "control.exe";
                }
                else if (action.StartsWith("ms-settings:"))
                {
                    // Windows 设置
                    process.StartInfo.FileName = action;
                }
                else if (action == "wt.exe")
                {
                    // Windows Terminal 或 CMD
                    try
                    {
                        process.StartInfo.FileName = "wt.exe";
                        process.Start();
                        Logger.Info("已启动 Windows Terminal");
                        return;
                    }
                    catch
                    {
                        // 如果没有 Windows Terminal，启动 CMD
                        process.StartInfo.FileName = "cmd.exe";
                        Logger.Info("Windows Terminal 不可用，启动 CMD");
                    }
                }
                else
                {
                    // 其他应用（calc.exe, taskmgr.exe, explorer.exe 等）
                    process.StartInfo.FileName = action;
                }
                
                process.Start();
                Logger.Info($"已启动应用: {action}");
            }
            catch (Exception ex)
            {
                Logger.Error($"启动应用失败 ({action}): {ex.Message}");
            }
        }
        
        protected override void OnOpacityChanged(double opacity)
        {
            var color = ((SolidColorBrush)ContentBorder.Background).Color;
            ContentBorder.Background = new SolidColorBrush(Color.FromArgb(
                (byte)(opacity * 255 * 0.88),
                color.R, color.G, color.B));
        }
        
        public override void UpdateConfig(Dictionary<string, object> config)
        {
            if (config.TryGetValue("buttons", out var buttonsObj))
            {
                try
                {
                    // 解析按钮配置
                    if (buttonsObj is System.Text.Json.JsonElement jsonElement)
                    {
                        _buttons.Clear();
                        foreach (var item in jsonElement.EnumerateArray())
                        {
                            _buttons.Add(new LauncherButton
                            {
                                Icon = item.GetProperty("icon").GetString() ?? "📁",
                                Label = item.GetProperty("label").GetString() ?? "按钮",
                                Action = item.GetProperty("action").GetString() ?? ""
                            });
                        }
                        RenderButtons();
                    }
                }
                catch (Exception ex)
                {
                    Logger.Error($"解析按钮配置失败: {ex.Message}");
                }
            }
        }
        
        public override Dictionary<string, object> GetConfig()
        {
            var buttonConfigs = new List<Dictionary<string, string>>();
            foreach (var btn in _buttons)
            {
                buttonConfigs.Add(new Dictionary<string, string>
                {
                    ["icon"] = btn.Icon,
                    ["label"] = btn.Label,
                    ["action"] = btn.Action
                });
            }
            
            return new Dictionary<string, object>
            {
                ["buttons"] = buttonConfigs
            };
        }
    }
}
