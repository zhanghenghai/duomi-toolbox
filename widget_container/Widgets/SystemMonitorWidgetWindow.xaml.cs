using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Linq;
using System.Windows;
using System.Windows.Media;
using System.Windows.Threading;
using System.Management;
using System.Net.NetworkInformation;
using System.Windows.Controls;

namespace WidgetContainer.Widgets
{
    /// <summary>
    /// 系统监控样式枚举
    /// </summary>
    public enum SystemMonitorStyle
    {
        FrostedGlass,  // 毛玻璃（默认）
        Tech,          // 科技风格
        Gradient       // 渐变卡片
    }

    /// <summary>
    /// 系统监控小部件 - 支持多种样式
    /// </summary>
    public partial class SystemMonitorWidgetWindow : WidgetWindow
    {
        public override string WidgetType => "system_monitor";
        
        private readonly DispatcherTimer _timer;
        private PerformanceCounter? _cpuCounter;
        private PerformanceCounter? _networkRecvCounter;
        private PerformanceCounter? _networkSentCounter;
        private PerformanceCounter? _diskReadCounter;
        private PerformanceCounter? _diskWriteCounter;
        private long _timerTicks = 0;
        private SystemMonitorStyle _currentStyle = SystemMonitorStyle.FrostedGlass;
        
        // 样式颜色配置
        private static readonly Dictionary<SystemMonitorStyle, StyleColors> _styleColors = new()
        {
            [SystemMonitorStyle.FrostedGlass] = new StyleColors(
                Color.FromArgb(0xB0, 0x20, 0x20, 0x20),  // 背景色
                Colors.White,                             // 文字色
                Color.FromRgb(0x00, 0xBC, 0xD4),         // CPU 进度条色 (Cyan)
                Color.FromRgb(0x4C, 0xAF, 0x50)          // 内存进度条色 (Green)
            ),
            [SystemMonitorStyle.Tech] = new StyleColors(
                Color.FromArgb(0xE0, 0x0A, 0x19, 0x29),  // 深蓝背景
                Colors.White,
                Color.FromRgb(0x00, 0xFF, 0xFF),         // 青色霓虹
                Color.FromRgb(0xFF, 0x00, 0xFF)          // 品红霓虹
            ),
            [SystemMonitorStyle.Gradient] = new StyleColors(
                Color.FromArgb(0xE0, 0x7B, 0x1F, 0xA2),  // 紫色背景
                Colors.White,
                Colors.White,
                Color.FromArgb(0xB0, 0xFF, 0xFF, 0xFF)
            )
        };
        
        public SystemMonitorWidgetWindow()
        {
            InitializeComponent();
            
            // 初始化 CPU 计数器
            try
            {
                _cpuCounter = new PerformanceCounter("Processor", "% Processor Time", "_Total");
                _cpuCounter.NextValue(); // 第一次调用返回 0，需要预热

                // 初始化网络计数器
                InitializeNetworkCounters();

                // 初始化磁盘计数器
                InitializeDiskCounters();
            }
            catch (Exception ex)
            {
                Logger.Error($"初始化计数器失败: {ex.Message}");
            }
            
            // 设置定时器，每 2 秒更新
            _timer = new DispatcherTimer
            {
                Interval = TimeSpan.FromSeconds(2)
            };
            _timer.Tick += OnTimerTick;
            _timer.Start();
            
            // 应用默认样式
            ApplyStyle(_currentStyle);
            
            // 延迟更新（等待 CPU 计数器预热）
            Dispatcher.BeginInvoke(new Action(UpdateStats), DispatcherPriority.Background);
        }
        
        private void OnTimerTick(object? sender, EventArgs e)
        {
            UpdateStats();
        }
        
        private void InitializeNetworkCounters()
        {
            try
            {
                var category = new PerformanceCounterCategory("Network Interface");
                var instances = category.GetInstanceNames();
                
                // 查找当前有流量的网卡
                string? bestInstance = null;
                foreach (var instance in instances)
                {
                    if (string.IsNullOrEmpty(instance) || instance == "MS TCP Loopback interface") continue;
                    
                    try {
                        using var recv = new PerformanceCounter("Network Interface", "Bytes Received/sec", instance);
                        using var sent = new PerformanceCounter("Network Interface", "Bytes Sent/sec", instance);
                        recv.NextValue();
                        sent.NextValue();
                        
                        // 预热后取一次值，或者简单根据名字判断（优先 WLAN 和 以太网）
                        if (instance.Contains("WLAN") || instance.Contains("Wi-Fi") || instance.Contains("以太网") || instance.Contains("Ethernet"))
                        {
                           bestInstance = instance;
                           break; 
                        }
                        
                        if (bestInstance == null) bestInstance = instance;
                    } catch { }
                }

                if (bestInstance != null)
                {
                    _networkRecvCounter = new PerformanceCounter("Network Interface", "Bytes Received/sec", bestInstance);
                    _networkSentCounter = new PerformanceCounter("Network Interface", "Bytes Sent/sec", bestInstance);
                    Logger.Info($"[SystemMonitor] 自动选择网卡: {bestInstance}");
                }
            }
            catch (Exception ex)
            {
                Logger.Error($"[SystemMonitor] 初始化网络计数器失败: {ex.Message}");
            }
        }

        private void InitializeDiskCounters()
        {
            try
            {
                _diskReadCounter = new PerformanceCounter("PhysicalDisk", "Disk Read Bytes/sec", "_Total");
                _diskWriteCounter = new PerformanceCounter("PhysicalDisk", "Disk Write Bytes/sec", "_Total");
                _diskReadCounter.NextValue();
                _diskWriteCounter.NextValue();
                Logger.Info("[SystemMonitor] 磁盘计数器初始化完成");
            }
            catch (Exception ex)
            {
                Logger.Error($"[SystemMonitor] 初始化磁盘计数器失败: {ex.Message}");
            }
        }

        private float GetCpuTemperature() => 0;

        private string FormatSpeed(float bytesPerSec)
        {
            if (bytesPerSec < 1024) return $"{bytesPerSec:F0} B/s";
            if (bytesPerSec < 1024 * 1024) return $"{bytesPerSec / 1024:F1} K/s";
            return $"{bytesPerSec / (1024 * 1024):F1} M/s";
        }

        private void UpdateStats()
        {
            try
            {
                // 获取 CPU 使用率
                var cpuUsage = _cpuCounter?.NextValue() ?? 0;
                CpuText.Text = $"{cpuUsage:F0}%";
                CpuBar.Width = Math.Max(0, (ContentBorder.ActualWidth - 40) * cpuUsage / 100);
                
                // 设置进度条颜色
                var colors = _styleColors[_currentStyle];
                CpuBar.Background = new SolidColorBrush(colors.CpuBarColor);
                
                // 获取内存使用率
                var memInfo = new Microsoft.VisualBasic.Devices.ComputerInfo();
                var totalMemory = memInfo.TotalPhysicalMemory;
                var availableMemory = memInfo.AvailablePhysicalMemory;
                var usedMemory = totalMemory - availableMemory;
                var memoryUsage = (double)usedMemory / totalMemory * 100;
                
                MemoryText.Text = $"{memoryUsage:F0}%";
                MemoryBar.Width = Math.Max(0, (ContentBorder.ActualWidth - 40) * memoryUsage / 100);
                MemoryBar.Background = new SolidColorBrush(colors.MemoryBarColor);

                // 每 5 次更新记录一次日志 (10秒)
                if (_timerTicks % 5 == 0)
                {
                    Logger.Info($"[SystemMonitor] 运行状态 - CPU: {cpuUsage:F0}%, 内存: {memoryUsage:F0}%");
                }

                // 获取网络速率
                var recvSpeed = _networkRecvCounter?.NextValue() ?? 0;
                var sentSpeed = _networkSentCounter?.NextValue() ?? 0;
                
                // 获取磁盘速率
                var diskReadSpeed = _diskReadCounter?.NextValue() ?? 0;
                var diskWriteSpeed = _diskWriteCounter?.NextValue() ?? 0;

                if (_timerTicks % 5 == 0)
                {
                    Logger.Info($"[SystemMonitor] 网络速率 - 下载: {FormatSpeed(recvSpeed)}, 上传: {FormatSpeed(sentSpeed)}");
                    Logger.Info($"[SystemMonitor] 磁盘速率 - 读取: {FormatSpeed(diskReadSpeed)}, 写入: {FormatSpeed(diskWriteSpeed)}");
                }
                _timerTicks++;

                if (DownloadText != null) DownloadText.Text = FormatSpeed(recvSpeed);
                if (UploadText != null) UploadText.Text = FormatSpeed(sentSpeed);
                if (DiskReadText != null) DiskReadText.Text = FormatSpeed(diskReadSpeed);
                if (DiskWriteText != null) DiskWriteText.Text = FormatSpeed(diskWriteSpeed);

                // 网络进度条逻辑：这里以 1MB/s 为 100% 相对比例显示（更适合普通宽带波动显示）
                if (DownloadBar != null) DownloadBar.Width = Math.Max(0, (ContentBorder.ActualWidth - 40) * Math.Min(recvSpeed / (1024 * 1024), 1.0f));
                if (UploadBar != null) UploadBar.Width = Math.Max(0, (ContentBorder.ActualWidth - 40) * Math.Min(sentSpeed / (1024 * 512), 1.0f));

                // 磁盘进度条逻辑：以 50MB/s 为 100%
                if (DiskReadBar != null) DiskReadBar.Width = Math.Max(0, (ContentBorder.ActualWidth - 40) * Math.Min(diskReadSpeed / (1024 * 1024 * 50), 1.0f));
                if (DiskWriteBar != null) DiskWriteBar.Width = Math.Max(0, (ContentBorder.ActualWidth - 40) * Math.Min(diskWriteSpeed / (1024 * 1024 * 50), 1.0f));
            }
            catch (Exception ex)
            {
                Logger.Error($"更新系统状态失败: {ex.Message}");
            }
        }
        
        /// <summary>
        /// 应用指定样式
        /// </summary>
        private void ApplyStyle(SystemMonitorStyle style)
        {
            _currentStyle = style;
            
            if (!_styleColors.TryGetValue(style, out var colors))
            {
                colors = _styleColors[SystemMonitorStyle.FrostedGlass];
            }
            
            // 应用背景色
            ContentBorder.Background = new SolidColorBrush(colors.BackgroundColor);
            
            // 应用文字颜色
            var textBrush = new SolidColorBrush(colors.TextColor);
            CpuLabel.Foreground = textBrush;
            CpuText.Foreground = textBrush;
            MemoryLabel.Foreground = textBrush;
            MemoryText.Foreground = textBrush;

            if (DownloadLabel != null) DownloadLabel.Foreground = textBrush;
            if (DownloadText != null) DownloadText.Foreground = textBrush;
            if (UploadLabel != null) UploadLabel.Foreground = textBrush;
            if (UploadText != null) UploadText.Foreground = textBrush;
            if (DiskReadLabel != null) DiskReadLabel.Foreground = textBrush;
            if (DiskReadText != null) DiskReadText.Foreground = textBrush;
            if (DiskWriteLabel != null) DiskWriteLabel.Foreground = textBrush;
            if (DiskWriteText != null) DiskWriteText.Foreground = textBrush;
            
            // 更新进度条颜色
            CpuBar.Background = new SolidColorBrush(colors.CpuBarColor);
            MemoryBar.Background = new SolidColorBrush(colors.MemoryBarColor);
            if (DownloadBar != null) DownloadBar.Background = new SolidColorBrush(colors.CpuBarColor);
            if (UploadBar != null) UploadBar.Background = new SolidColorBrush(colors.MemoryBarColor);
            if (DiskReadBar != null) DiskReadBar.Background = new SolidColorBrush(Color.FromRgb(0xFF, 0x98, 0x00));
            if (DiskWriteBar != null) DiskWriteBar.Background = new SolidColorBrush(Color.FromRgb(0xF4, 0x43, 0x36));
            
            Logger.Info($"系统监控样式已切换为: {style}");
        }
        
        protected override void OnOpacityChanged(double opacity)
        {
            var colors = _styleColors[_currentStyle];
            var bgColor = colors.BackgroundColor;
            ContentBorder.Background = new SolidColorBrush(Color.FromArgb(
                (byte)(opacity * 255 * 0.69),
                bgColor.R, bgColor.G, bgColor.B));
        }
        
        public override void UpdateConfig(Dictionary<string, object> config)
        {
            Logger.Info($"[SystemMonitor] UpdateConfig 被调用，配置: {string.Join(", ", config.Select(kv => $"{kv.Key}={kv.Value}"))}");
            
            // 处理样式配置
            if (config.TryGetValue("style", out var styleValue))
            {
                try
                {
                    var styleIndex = Convert.ToInt32(styleValue);
                    Logger.Info($"[SystemMonitor] 收到样式配置: {styleIndex}");
                    
                    var enumLength = Enum.GetValues<SystemMonitorStyle>().Length;
                    Logger.Info($"[SystemMonitor] 样式枚举长度: {enumLength}");
                    
                    if (styleIndex >= 0 && styleIndex < enumLength)
                    {
                        Logger.Info($"[SystemMonitor] 准备应用样式: {(SystemMonitorStyle)styleIndex}");
                        ApplyStyle((SystemMonitorStyle)styleIndex);
                        Logger.Info($"[SystemMonitor] ApplyStyle 调用完成");
                    }
                    else
                    {
                        Logger.Warning($"[SystemMonitor] 样式索引超出范围: {styleIndex} (有效范围: 0-{enumLength - 1})");
                    }
                }
                catch (Exception ex)
                {
                    Logger.Error($"[SystemMonitor] 应用样式时出错: {ex.Message}\n{ex.StackTrace}");
                }
            }
            else
            {
                Logger.Info("[SystemMonitor] 配置中没有 style 字段");
            }
        }
        
        public override Dictionary<string, object> GetConfig()
        {
            return new Dictionary<string, object>
            {
                ["style"] = (int)_currentStyle
            };
        }
        
        protected override void OnClosed(EventArgs e)
        {
            _timer.Stop();
            _cpuCounter?.Dispose();
            _networkRecvCounter?.Dispose();
            _networkSentCounter?.Dispose();
            _diskReadCounter?.Dispose();
            _diskWriteCounter?.Dispose();
            base.OnClosed(e);
        }
    }
    
    /// <summary>
    /// 样式颜色配置
    /// </summary>
    internal record StyleColors(
        System.Windows.Media.Color BackgroundColor,
        System.Windows.Media.Color TextColor,
        System.Windows.Media.Color CpuBarColor,
        System.Windows.Media.Color MemoryBarColor
    );
}
