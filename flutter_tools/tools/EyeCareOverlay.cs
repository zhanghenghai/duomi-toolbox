// EyeCareOverlay.cs - Windows 护眼模式覆盖层工具
// 编译命令: csc /target:winexe /out:EyeCareOverlay.exe EyeCareOverlay.cs
// 功能: 创建全屏透明覆盖窗口，应用暖色调滤镜，支持点击穿透
using System;
using System.Collections.Generic;
using System.Drawing;
using System.IO;
using System.Runtime.InteropServices;
using System.Threading;
using System.Windows.Forms;

class EyeCareOverlay
{
    #region Win32 API 定义
    
    [DllImport("user32.dll")]
    static extern int SetWindowLong(IntPtr hWnd, int nIndex, int dwNewLong);
    
    [DllImport("user32.dll")]
    static extern int GetWindowLong(IntPtr hWnd, int nIndex);
    
    [DllImport("user32.dll")]
    static extern bool SetLayeredWindowAttributes(IntPtr hwnd, uint crKey, byte bAlpha, uint dwFlags);
    
    [DllImport("user32.dll")]
    static extern bool SetWindowPos(IntPtr hWnd, IntPtr hWndInsertAfter, int X, int Y, int cx, int cy, uint uFlags);
    
    [DllImport("user32.dll")]
    static extern bool EnumDisplayMonitors(IntPtr hdc, IntPtr lprcClip, MonitorEnumProc lpfnEnum, IntPtr dwData);
    
    [DllImport("user32.dll")]
    static extern bool GetMonitorInfo(IntPtr hMonitor, ref MONITORINFO lpmi);
    
    [DllImport("user32.dll")]
    static extern bool DestroyWindow(IntPtr hWnd);
    
    [DllImport("kernel32.dll")]
    static extern bool SetConsoleCtrlHandler(ConsoleCtrlDelegate handler, bool add);
    
    delegate bool ConsoleCtrlDelegate(int ctrlType);
    
    delegate bool MonitorEnumProc(IntPtr hMonitor, IntPtr hdcMonitor, ref RECT lprcMonitor, IntPtr dwData);
    
    // 窗口样式常量
    const int GWL_EXSTYLE = -20;
    const int WS_EX_LAYERED = 0x80000;
    const int WS_EX_TRANSPARENT = 0x20;
    const int WS_EX_TOPMOST = 0x8;
    const int WS_EX_TOOLWINDOW = 0x80;
    const int WS_EX_NOACTIVATE = 0x08000000;
    
    const uint LWA_ALPHA = 0x2;
    const uint LWA_COLORKEY = 0x1;
    
    static readonly IntPtr HWND_TOPMOST = new IntPtr(-1);
    const uint SWP_NOMOVE = 0x2;
    const uint SWP_NOSIZE = 0x1;
    const uint SWP_NOACTIVATE = 0x10;
    const uint SWP_SHOWWINDOW = 0x40;
    
    [StructLayout(LayoutKind.Sequential)]
    struct RECT
    {
        public int Left, Top, Right, Bottom;
    }
    
    [StructLayout(LayoutKind.Sequential)]
    struct MONITORINFO
    {
        public int cbSize;
        public RECT rcMonitor;
        public RECT rcWork;
        public uint dwFlags;
    }
    
    #endregion
    
    #region 颜色预设定义
    
    // 颜色预设: 预设名称 -> RGB 值（基于护眼科学原理）
    static readonly Dictionary<string, Color> ColorPresets = new Dictionary<string, Color>
    {
        // 绿色系 - 可见光谱中间波段，对眼睛调节压力小
        { "green", Color.FromArgb(199, 237, 204) },       // 豆沙绿，经典护眼色
        { "mint", Color.FromArgb(189, 236, 220) },        // 薄荷绿，清新舒适
        
        // 蓝色系 - 柔和不刺眼
        { "skyblue", Color.FromArgb(230, 243, 255) },     // 天蓝色，清爽明亮
        { "fogblue", Color.FromArgb(220, 235, 245) },     // 雾蓝色，柔和宁静
        
        // 暖色系 - 接近自然光，减少蓝光
        { "cream", Color.FromArgb(255, 251, 240) },       // 米白色，温暖柔和
        { "beige", Color.FromArgb(245, 245, 220) },       // 浅米色，自然舒适
        
        // 中性色系 - 低饱和度，适合长时间使用
        { "warmgray", Color.FromArgb(240, 235, 230) },    // 暖灰色，低调护眼
        { "lavender", Color.FromArgb(235, 230, 240) }     // 淡紫灰，优雅舒缓
    };
    
    #endregion
    
    #region 配置和状态
    
    // 当前设置
    static double _opacity = 0.15;          // 不透明度 (0.1 - 0.5)
    static string _colorPreset = "green";   // 颜色预设（默认豆沙绿）
    static bool _watchConfig = false;       // 是否监听配置文件
    static bool _isClosing = false;         // 是否正在关闭（防止重复关闭）
    
    // 配置文件路径
    static readonly string ConfigFilePath = Path.Combine(
        Path.GetTempPath(), 
        "flutter_tools_eye_care.json"
    );
    
    // 覆盖窗口列表
    static List<Form> _overlayForms = new List<Form>();
    
    // 窗口句柄列表（用于强制销毁）
    static List<IntPtr> _windowHandles = new List<IntPtr>();
    
    // 文件监听器
    static FileSystemWatcher _configWatcher;
    
    // 隐藏的主窗口（用于接收 WM_CLOSE 消息）
    static Form _mainForm;
    
    #endregion
    
    #region 主入口
    
    [STAThread]
    static void Main(string[] args)
    {
        try
        {
            // 解析命令行参数
            ParseArguments(args);
            
            // 验证不透明度范围
            if (_opacity < 0.1 || _opacity > 0.5)
            {
                Console.Error.WriteLine("WARNING: Invalid opacity, using default 0.2");
                _opacity = 0.2;
            }
            
            // 验证颜色预设
            if (!ColorPresets.ContainsKey(_colorPreset))
            {
                Console.Error.WriteLine("WARNING: Invalid color preset, using default 'green'");
                _colorPreset = "green";
            }
            
            // 初始化 Windows Forms
            Application.EnableVisualStyles();
            Application.SetCompatibleTextRenderingDefault(false);
            
            // 注册控制台控制事件（处理 taskkill 等信号）
            SetConsoleCtrlHandler(ConsoleCtrlHandler, true);
            
            // 注册应用程序退出事件，确保窗口被正确关闭
            Application.ApplicationExit += OnApplicationExit;
            
            // 注册进程退出事件
            AppDomain.CurrentDomain.ProcessExit += OnProcessExit;
            
            // 创建隐藏的主窗口（用于接收 WM_CLOSE 消息）
            _mainForm = CreateMainForm();
            
            // 创建覆盖窗口
            CreateOverlayWindows();
            
            // 如果启用配置监听，启动文件监听器
            if (_watchConfig)
            {
                StartConfigWatcher();
            }
            
            // 输出就绪信号
            Console.WriteLine("READY");
            
            // 运行消息循环（使用主窗口，这样 taskkill 发送的 WM_CLOSE 会被处理）
            Application.Run(_mainForm);
        }
        catch (Exception ex)
        {
            Console.Error.WriteLine("ERROR: " + ex.Message);
            Environment.Exit(1);
        }
    }
    
    /// <summary>
    /// 创建隐藏的主窗口（用于接收 WM_CLOSE 消息）
    /// </summary>
    static Form CreateMainForm()
    {
        var form = new Form
        {
            FormBorderStyle = FormBorderStyle.None,
            ShowInTaskbar = false,
            WindowState = FormWindowState.Minimized,
            Opacity = 0,
            Size = new Size(1, 1),
            StartPosition = FormStartPosition.Manual,
            Location = new Point(-1000, -1000)
        };
        
        // 当主窗口关闭时，关闭所有覆盖窗口并退出应用
        form.FormClosing += (s, e) =>
        {
            Console.WriteLine("STATUS: Main form closing, cleaning up...");
            ForceCloseAllWindows();
        };
        
        return form;
    }
    
    /// <summary>
    /// 控制台控制事件处理（处理 taskkill、Ctrl+C 等信号）
    /// </summary>
    static bool ConsoleCtrlHandler(int ctrlType)
    {
        // CTRL_C_EVENT = 0, CTRL_BREAK_EVENT = 1, CTRL_CLOSE_EVENT = 2
        // CTRL_LOGOFF_EVENT = 5, CTRL_SHUTDOWN_EVENT = 6
        Console.WriteLine(string.Format("STATUS: Received control signal: {0}", ctrlType));
        ForceCloseAllWindows();
        return false; // 返回 false 让系统继续处理
    }
    
    /// <summary>
    /// 应用程序退出事件处理
    /// </summary>
    static void OnApplicationExit(object sender, EventArgs e)
    {
        ForceCloseAllWindows();
    }
    
    /// <summary>
    /// 进程退出事件处理
    /// </summary>
    static void OnProcessExit(object sender, EventArgs e)
    {
        ForceCloseAllWindows();
    }
    
    /// <summary>
    /// 强制关闭所有覆盖窗口（使用 Win32 API 直接销毁）
    /// </summary>
    static void ForceCloseAllWindows()
    {
        // 防止重复关闭
        if (_isClosing) return;
        _isClosing = true;
        
        Console.WriteLine("STATUS: Force closing all overlay windows...");
        
        // 停止配置监听器
        if (_configWatcher != null)
        {
            try
            {
                _configWatcher.EnableRaisingEvents = false;
                _configWatcher.Dispose();
                _configWatcher = null;
            }
            catch { }
        }
        
        // 使用 Win32 API 直接销毁所有窗口句柄
        foreach (var hwnd in _windowHandles)
        {
            if (hwnd != IntPtr.Zero)
            {
                try
                {
                    DestroyWindow(hwnd);
                }
                catch { }
            }
        }
        _windowHandles.Clear();
        
        // 同时尝试通过 Form 对象关闭
        foreach (var form in _overlayForms)
        {
            if (form != null && !form.IsDisposed)
            {
                try
                {
                    form.Close();
                    form.Dispose();
                }
                catch { }
            }
        }
        _overlayForms.Clear();
        
        Console.WriteLine("STATUS: All overlay windows force closed");
        
        // 退出应用程序
        try
        {
            Application.Exit();
        }
        catch { }
    }
    
    /// <summary>
    /// 关闭所有覆盖窗口（旧方法，保留兼容性）
    /// </summary>
    static void CloseAllOverlayWindows()
    {
        ForceCloseAllWindows();
    }
    
    #endregion
    
    #region 命令行参数解析
    
    /// <summary>
    /// 解析命令行参数
    /// </summary>
    static void ParseArguments(string[] args)
    {
        for (int i = 0; i < args.Length; i++)
        {
            string arg = args[i].ToLower();
            
            switch (arg)
            {
                case "-o":
                case "--opacity":
                    if (i + 1 < args.Length)
                    {
                        double opacity;
                        if (double.TryParse(args[++i], out opacity))
                        {
                            _opacity = opacity;
                        }
                    }
                    break;
                    
                case "-c":
                case "--color":
                    if (i + 1 < args.Length)
                    {
                        _colorPreset = args[++i].ToLower();
                    }
                    break;
                    
                case "-w":
                case "--watch":
                    _watchConfig = true;
                    break;
                    
                case "-h":
                case "--help":
                    ShowHelp();
                    Environment.Exit(0);
                    break;
            }
        }
    }
    
    /// <summary>
    /// 显示帮助信息
    /// </summary>
    static void ShowHelp()
    {
        Console.WriteLine("EyeCareOverlay - Windows 护眼模式覆盖层");
        Console.WriteLine();
        Console.WriteLine("用法: EyeCareOverlay.exe [选项]");
        Console.WriteLine();
        Console.WriteLine("选项:");
        Console.WriteLine("  -o, --opacity <值>    设置不透明度 (0.1-0.5)，默认 0.15");
        Console.WriteLine("  -c, --color <预设>    颜色预设:");
        Console.WriteLine("                        绿色系: green(豆沙绿,默认), mint(薄荷绿)");
        Console.WriteLine("                        蓝色系: skyblue(天蓝), fogblue(雾蓝)");
        Console.WriteLine("                        暖色系: cream(米白), beige(浅米)");
        Console.WriteLine("                        中性色: warmgray(暖灰), lavender(淡紫灰)");
        Console.WriteLine("  -w, --watch           监听配置文件变化，实时更新");
        Console.WriteLine("  -h, --help            显示此帮助信息");
    }
    
    #endregion

    
    #region 覆盖窗口创建
    
    /// <summary>
    /// 创建覆盖窗口（支持多显示器）
    /// </summary>
    static void CreateOverlayWindows()
    {
        // 获取所有显示器信息
        List<Rectangle> monitors = GetAllMonitors();
        
        if (monitors.Count == 0)
        {
            // 如果枚举失败，使用主屏幕
            Console.Error.WriteLine("WARNING: Multi-monitor detection failed, using primary screen");
            monitors.Add(Screen.PrimaryScreen.Bounds);
        }
        
        // 为每个显示器创建覆盖窗口
        foreach (var bounds in monitors)
        {
            var form = CreateOverlayForm(bounds);
            _overlayForms.Add(form);
            form.Show();
        }
        
        Console.WriteLine(string.Format("STATUS: Created {0} overlay window(s)", _overlayForms.Count));
    }
    
    /// <summary>
    /// 获取所有显示器的边界
    /// </summary>
    static List<Rectangle> GetAllMonitors()
    {
        List<Rectangle> monitors = new List<Rectangle>();
        
        try
        {
            EnumDisplayMonitors(IntPtr.Zero, IntPtr.Zero, 
                (IntPtr hMonitor, IntPtr hdcMonitor, ref RECT lprcMonitor, IntPtr dwData) =>
                {
                    MONITORINFO mi = new MONITORINFO();
                    mi.cbSize = Marshal.SizeOf(mi);
                    
                    if (GetMonitorInfo(hMonitor, ref mi))
                    {
                        monitors.Add(new Rectangle(
                            mi.rcMonitor.Left,
                            mi.rcMonitor.Top,
                            mi.rcMonitor.Right - mi.rcMonitor.Left,
                            mi.rcMonitor.Bottom - mi.rcMonitor.Top
                        ));
                    }
                    return true;
                }, 
                IntPtr.Zero
            );
        }
        catch
        {
            // 枚举失败时返回空列表
        }
        
        return monitors;
    }
    
    /// <summary>
    /// 创建单个覆盖窗口
    /// </summary>
    static Form CreateOverlayForm(Rectangle bounds)
    {
        var form = new Form
        {
            FormBorderStyle = FormBorderStyle.None,
            StartPosition = FormStartPosition.Manual,
            Location = bounds.Location,
            Size = bounds.Size,
            ShowInTaskbar = false,
            TopMost = true,
            BackColor = ColorPresets[_colorPreset]
        };
        
        // 设置窗口扩展样式：分层窗口 + 点击穿透 + 置顶 + 工具窗口 + 不激活
        form.Load += (s, e) =>
        {
            IntPtr hwnd = form.Handle;
            
            // 保存窗口句柄用于强制销毁
            _windowHandles.Add(hwnd);
            
            // 获取当前扩展样式
            int exStyle = GetWindowLong(hwnd, GWL_EXSTYLE);
            
            // 添加分层、透明、工具窗口、不激活样式
            exStyle |= WS_EX_LAYERED | WS_EX_TRANSPARENT | WS_EX_TOOLWINDOW | WS_EX_NOACTIVATE;
            SetWindowLong(hwnd, GWL_EXSTYLE, exStyle);
            
            // 设置透明度
            byte alpha = (byte)(_opacity * 255);
            SetLayeredWindowAttributes(hwnd, 0, alpha, LWA_ALPHA);
            
            // 确保窗口置顶
            SetWindowPos(hwnd, HWND_TOPMOST, 0, 0, 0, 0, 
                SWP_NOMOVE | SWP_NOSIZE | SWP_NOACTIVATE | SWP_SHOWWINDOW);
        };
        
        // 监听窗口关闭事件
        form.FormClosing += (s, e) =>
        {
            // 从句柄列表中移除
            if (form.Handle != IntPtr.Zero)
            {
                _windowHandles.Remove(form.Handle);
            }
        };
        
        // 监听显示设置变化
        form.Resize += (s, e) =>
        {
            // 当分辨率变化时，重新调整窗口大小
            RefreshOverlayWindows();
        };
        
        return form;
    }
    
    /// <summary>
    /// 刷新所有覆盖窗口
    /// </summary>
    static void RefreshOverlayWindows()
    {
        // 获取当前颜色
        Color color = ColorPresets.ContainsKey(_colorPreset) 
            ? ColorPresets[_colorPreset] 
            : ColorPresets["warm"];
        
        byte alpha = (byte)(_opacity * 255);
        
        foreach (var form in _overlayForms)
        {
            if (form != null && !form.IsDisposed)
            {
                form.BackColor = color;
                SetLayeredWindowAttributes(form.Handle, 0, alpha, LWA_ALPHA);
            }
        }
    }
    
    #endregion
    
    #region 配置文件监听
    
    /// <summary>
    /// 启动配置文件监听器
    /// </summary>
    static void StartConfigWatcher()
    {
        try
        {
            string directory = Path.GetDirectoryName(ConfigFilePath);
            string filename = Path.GetFileName(ConfigFilePath);
            
            _configWatcher = new FileSystemWatcher(directory, filename)
            {
                NotifyFilter = NotifyFilters.LastWrite | NotifyFilters.CreationTime,
                EnableRaisingEvents = true
            };
            
            _configWatcher.Changed += OnConfigFileChanged;
            _configWatcher.Created += OnConfigFileChanged;
            
            Console.WriteLine(string.Format("STATUS: Watching config file: {0}", ConfigFilePath));
            
            // 立即读取一次配置
            ReadConfigFile();
        }
        catch (Exception ex)
        {
            Console.Error.WriteLine(string.Format("WARNING: Failed to start config watcher: {0}", ex.Message));
        }
    }
    
    /// <summary>
    /// 配置文件变化事件处理
    /// </summary>
    static void OnConfigFileChanged(object sender, FileSystemEventArgs e)
    {
        // 延迟读取，避免文件锁定
        Thread.Sleep(100);
        ReadConfigFile();
    }
    
    /// <summary>
    /// 读取配置文件
    /// </summary>
    static void ReadConfigFile()
    {
        try
        {
            if (!File.Exists(ConfigFilePath))
            {
                return;
            }
            
            string json = File.ReadAllText(ConfigFilePath);
            
            // 简单的 JSON 解析（不依赖外部库）
            // 格式: {"opacity": 0.2, "colorPreset": "warm"}
            
            // 解析 opacity
            int opacityStart = json.IndexOf("\"opacity\"");
            if (opacityStart >= 0)
            {
                int colonPos = json.IndexOf(':', opacityStart);
                int commaPos = json.IndexOf(',', colonPos);
                int bracePos = json.IndexOf('}', colonPos);
                int endPos = commaPos >= 0 ? Math.Min(commaPos, bracePos) : bracePos;
                
                if (colonPos >= 0 && endPos >= 0)
                {
                    string valueStr = json.Substring(colonPos + 1, endPos - colonPos - 1).Trim();
                    double opacity;
                    if (double.TryParse(valueStr, out opacity))
                    {
                        if (opacity >= 0.1 && opacity <= 0.5)
                        {
                            _opacity = opacity;
                        }
                    }
                }
            }
            
            // 解析 colorPreset
            int colorStart = json.IndexOf("\"colorPreset\"");
            if (colorStart >= 0)
            {
                int colonPos = json.IndexOf(':', colorStart);
                int firstQuote = json.IndexOf('"', colonPos);
                int secondQuote = json.IndexOf('"', firstQuote + 1);
                
                if (firstQuote >= 0 && secondQuote >= 0)
                {
                    string preset = json.Substring(firstQuote + 1, secondQuote - firstQuote - 1).ToLower();
                    if (ColorPresets.ContainsKey(preset))
                    {
                        _colorPreset = preset;
                    }
                }
            }
            
            // 刷新窗口
            RefreshOverlayWindows();
            Console.WriteLine(string.Format("STATUS: Config updated - opacity={0}, color={1}", _opacity, _colorPreset));
        }
        catch (Exception ex)
        {
            Console.Error.WriteLine(string.Format("WARNING: Failed to read config: {0}", ex.Message));
        }
    }
    
    #endregion
}
