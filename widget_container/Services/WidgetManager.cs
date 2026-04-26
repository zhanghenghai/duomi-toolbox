using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using System.Text.Json;
using System.Threading.Tasks;
using System.Windows;
using WidgetContainer.Widgets;

namespace WidgetContainer.Services
{
    /// <summary>
    /// 小部件配置
    /// </summary>
    public class WidgetConfig
    {
        public string Id { get; set; } = "";
        public string Type { get; set; } = "";
        public double X { get; set; } = 100;
        public double Y { get; set; } = 100;
        public double Width { get; set; } = 320;
        public double Height { get; set; } = 200;
        public double Opacity { get; set; } = 0.9;
        public bool AlwaysOnTop { get; set; } = false;  // 默认不置顶
        public Dictionary<string, object> Config { get; set; } = new();
    }
    
    /// <summary>
    /// 小部件信息（用于返回给 Flutter）
    /// </summary>
    public class WidgetInfo
    {
        public string Id { get; set; } = "";
        public string Type { get; set; } = "";
        public double X { get; set; }
        public double Y { get; set; }
        public double Width { get; set; }
        public double Height { get; set; }
        public double Opacity { get; set; }
        public bool AlwaysOnTop { get; set; }
    }
    
    /// <summary>
    /// 小部件管理器 - 管理所有小部件实例
    /// </summary>
    public class WidgetManager
    {
        private readonly Dictionary<string, WidgetWindow> _widgets = new();
        private readonly string _configPath;
        
        public WidgetManager()
        {
            // 配置文件保存在用户 AppData 目录
            var appData = Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData);
            var configDir = Path.Combine(appData, "FlutterTools", "config");
            Directory.CreateDirectory(configDir);
            _configPath = Path.Combine(configDir, "widgets.json");
        }
        
        /// <summary>
        /// 转换配置字典中的 JsonElement 为原始类型
        /// </summary>
        private Dictionary<string, object> ConvertConfig(Dictionary<string, object> config)
        {
            var result = new Dictionary<string, object>();
            foreach (var kvp in config)
            {
                if (kvp.Value is JsonElement element)
                {
                    result[kvp.Key] = ConvertJsonElement(element);
                }
                else
                {
                    result[kvp.Key] = kvp.Value;
                }
            }
            return result;
        }
        
        /// <summary>
        /// 递归转换 JsonElement 为原始类型
        /// </summary>
        private object ConvertJsonElement(JsonElement element)
        {
            return element.ValueKind switch
            {
                JsonValueKind.String => element.GetString() ?? "",
                JsonValueKind.Number => element.TryGetInt32(out var intVal) ? (object)intVal : element.GetDouble(),
                JsonValueKind.True => true,
                JsonValueKind.False => false,
                JsonValueKind.Null => null!,
                JsonValueKind.Array => element.EnumerateArray()
                    .Select(e => ConvertJsonElement(e))
                    .ToList(),
                JsonValueKind.Object => element.EnumerateObject()
                    .ToDictionary(p => p.Name, p => ConvertJsonElement(p.Value)),
                _ => element.GetRawText()
            };
        }
        
        /// <summary>
        /// 添加小部件
        /// </summary>
        public bool AddWidget(WidgetConfig config)
        {
            if (_widgets.ContainsKey(config.Id))
            {
                Logger.Warning($"小部件已存在: {config.Id}");
                return false;
            }
            
            try
            {
                Logger.Info($"[WidgetManager] 添加小部件: {config.Type} ({config.Id})");
                Logger.Info($"[WidgetManager] 配置参数: {string.Join(", ", config.Config.Select(kv => $"{kv.Key}={kv.Value}"))}");
                
                var window = CreateWidgetWindow(config.Type);
                if (window == null)
                {
                    Logger.Error($"不支持的小部件类型: {config.Type}");
                    return false;
                }
                
                window.WidgetId = config.Id;
                window.Left = ShouldForceHorizontalCenter(config.Type)
                    ? GetCenteredX(config.Width)
                    : config.X;
                window.Top = config.Y;
                window.Width = config.Width;
                window.Height = config.Height;
                window.SetOpacity(config.Opacity);
                
                // 转换配置中的 JsonElement 为原始类型
                var convertedConfig = ConvertConfig(config.Config);
                Logger.Info($"[WidgetManager] 转换后的配置: {string.Join(", ", convertedConfig.Select(kv => $"{kv.Key}={kv.Value}"))}");
                window.UpdateConfig(convertedConfig);
                
                window.Show();
                window.SetAlwaysOnTop(config.AlwaysOnTop);
                _widgets[config.Id] = window;
                
                Logger.Info($"添加小部件成功: {config.Type} ({config.Id})");
                SaveWidgets();
                return true;
            }
            catch (Exception ex)
            {
                Logger.Error($"添加小部件失败: {ex.Message}");
                return false;
            }
        }
        
        /// <summary>
        /// 移除小部件
        /// </summary>
        public void RemoveWidget(string id)
        {
            if (_widgets.TryGetValue(id, out var window))
            {
                window.Close();
                _widgets.Remove(id);
                Logger.Info($"移除小部件: {id}");
                SaveWidgets();
            }
        }
        
        /// <summary>
        /// 移动小部件
        /// </summary>
        public void MoveWidget(string id, double x, double y)
        {
            if (_widgets.TryGetValue(id, out var window))
            {
                window.Left = ShouldForceHorizontalCenter(window.WidgetType)
                    ? GetCenteredX(window.Width)
                    : x;
                window.Top = y;
                SaveWidgets();
            }
        }
        
        /// <summary>
        /// 调整小部件大小
        /// </summary>
        public void ResizeWidget(string id, double width, double height)
        {
            if (_widgets.TryGetValue(id, out var window))
            {
                window.Width = width;
                window.Height = height;
                if (ShouldForceHorizontalCenter(window.WidgetType))
                {
                    window.Left = GetCenteredX(width);
                }
                SaveWidgets();
            }
        }
        
        /// <summary>
        /// 更新小部件配置
        /// </summary>
        public void UpdateWidget(string id, double? opacity, bool? alwaysOnTop, Dictionary<string, object>? config)
        {
            if (_widgets.TryGetValue(id, out var window))
            {
                if (opacity.HasValue)
                {
                    window.SetOpacity(opacity.Value);
                }
                if (alwaysOnTop.HasValue)
                {
                    window.SetAlwaysOnTop(alwaysOnTop.Value);
                }
                if (config != null)
                {
                    // 转换配置中的 JsonElement 为原始类型
                    var convertedConfig = ConvertConfig(config);
                    window.UpdateConfig(convertedConfig);
                }
                SaveWidgets();
            }
        }
        
        /// <summary>
        /// 设置小部件位置锁定状态
        /// </summary>
        public void SetWidgetPositionLocked(string id, bool locked)
        {
            if (_widgets.TryGetValue(id, out var window))
            {
                window.SetPositionLocked(locked);
                Logger.Info($"小部件 {id} 位置锁定: {locked}");
            }
        }
        
        /// <summary>
        /// 设置所有小部件的位置锁定状态
        /// </summary>
        public void SetAllWidgetsPositionLocked(bool locked)
        {
            foreach (var window in _widgets.Values)
            {
                window.SetPositionLocked(locked);
            }
            Logger.Info($"所有小部件位置锁定: {locked}");
        }
        
        /// <summary>
        /// 获取所有小部件信息
        /// </summary>
        public List<WidgetInfo> GetAllWidgets()
        {
            return _widgets.Values.Select(w => new WidgetInfo
            {
                Id = w.WidgetId,
                Type = w.WidgetType,
                X = w.Left,
                Y = w.Top,
                Width = w.Width,
                Height = w.Height,
                Opacity = w.WidgetOpacity,
                AlwaysOnTop = w.IsAlwaysOnTop
            }).ToList();
        }
        
        /// <summary>
        /// 关闭所有小部件
        /// </summary>
        public void CloseAllWidgets()
        {
            foreach (var window in _widgets.Values)
            {
                try { window.Close(); } catch { }
            }
            _widgets.Clear();
        }
        
        /// <summary>
        /// 保存小部件配置
        /// </summary>
        public void SaveWidgets()
        {
            try
            {
                var configs = _widgets.Values.Select(w => new WidgetConfig
                {
                    Id = w.WidgetId,
                    Type = w.WidgetType,
                    X = w.Left,
                    Y = w.Top,
                    Width = w.Width,
                    Height = w.Height,
                    Opacity = w.WidgetOpacity,
                    AlwaysOnTop = w.IsAlwaysOnTop,
                    Config = w.GetConfig()
                }).ToList();
                
                var json = JsonSerializer.Serialize(configs, new JsonSerializerOptions { WriteIndented = true });
                File.WriteAllText(_configPath, json);
                Logger.Debug("小部件配置已保存");
            }
            catch (Exception ex)
            {
                Logger.Error($"保存小部件配置失败: {ex.Message}");
            }
        }
        
        /// <summary>
        /// 恢复小部件
        /// </summary>
        public async Task RestoreWidgetsAsync()
        {
            try
            {
                if (!File.Exists(_configPath)) return;
                
                var json = await File.ReadAllTextAsync(_configPath);
                var configs = JsonSerializer.Deserialize<List<WidgetConfig>>(json);
                
                if (configs == null) return;
                
                foreach (var config in configs)
                {
                    AddWidget(config);
                    await Task.Delay(100); // 避免同时创建太多窗口
                }
                
                Logger.Info($"恢复了 {configs.Count} 个小部件");
            }
            catch (Exception ex)
            {
                Logger.Error($"恢复小部件失败: {ex.Message}");
            }
        }
        
        /// <summary>
        /// 创建小部件窗口
        /// </summary>
        private WidgetWindow? CreateWidgetWindow(string type)
        {
            return type switch
            {
                "clock" => new ClockWidgetWindow(),
                "system_monitor" => new SystemMonitorWidgetWindow(),
                "countdown" => new CountdownWidgetWindow(),
                "weather" => new WeatherWidgetWindow(),
                "sticky_note" => new StickyNoteWidgetWindow(),
                "audio_visualizer" => new AudioVisualizerWidgetWindow(),
                "quick_launcher" or "quick_launcher_new" => new QuickLauncherWidgetWindow(),
                "desktop_manager" => new DesktopManagerWidgetWindow(),
                "translate" => new TranslateWidgetWindow(),
                "screen_capture" => new ScreenCaptureWidgetWindow(),
                _ => null
            };
        }

        private static bool ShouldForceHorizontalCenter(string widgetType)
        {
            return string.Equals(widgetType, "desktop_manager", StringComparison.OrdinalIgnoreCase);
        }

        private static double GetCenteredX(double width)
        {
            var workArea = SystemParameters.WorkArea;
            return workArea.Left + ((workArea.Width - width) / 2d);
        }
    }
}
