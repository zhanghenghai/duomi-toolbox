// CatMode.cs - Windows 猫猫模式工具
// 编译命令: csc /target:winexe /out:CatMode.exe CatMode.cs
// 功能: 创建可爱的猫猫窗口，支持 GIF 动画、拖动、点击返回
using System;
using System.Drawing;
using System.Drawing.Imaging;
using System.IO;
using System.Runtime.InteropServices;
using System.Windows.Forms;

class CatMode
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
    static extern bool ReleaseCapture();
    
    [DllImport("user32.dll")]
    static extern int SendMessage(IntPtr hWnd, int Msg, int wParam, int lParam);
    
    [DllImport("user32.dll")]
    static extern bool ShowWindow(IntPtr hWnd, int nCmdShow);
    
    [DllImport("user32.dll")]
    static extern bool SetForegroundWindow(IntPtr hWnd);
    
    [DllImport("gdi32.dll")]
    static extern IntPtr CreateRoundRectRgn(int nLeftRect, int nTopRect, int nRightRect, int nBottomRect, int nWidthEllipse, int nHeightEllipse);
    
    [DllImport("user32.dll")]
    static extern IntPtr SetParent(IntPtr hWndChild, IntPtr hWndNewParent);
    
    [DllImport("user32.dll")]
    static extern IntPtr FindWindow(string lpClassName, string lpWindowName);
    
    [DllImport("user32.dll")]
    static extern IntPtr FindWindowEx(IntPtr hwndParent, IntPtr hwndChildAfter, string lpszClass, string lpszWindow);
    
    [DllImport("user32.dll")]
    static extern int SendMessageTimeout(IntPtr hWnd, uint Msg, int wParam, int lParam, uint fuFlags, uint uTimeout, IntPtr lpdwResult);
    
    [DllImport("user32.dll")]
    static extern IntPtr SetWindowsHookEx(int idHook, LowLevelKeyboardProc lpfn, IntPtr hMod, uint dwThreadId);
    
    [DllImport("user32.dll")]
    static extern bool UnhookWindowsHookEx(IntPtr hhk);
    
    [DllImport("user32.dll")]
    static extern IntPtr CallNextHookEx(IntPtr hhk, int nCode, IntPtr wParam, IntPtr lParam);
    
    [DllImport("kernel32.dll")]
    static extern IntPtr GetModuleHandle(string lpModuleName);
    
    // 键盘钩子委托
    delegate IntPtr LowLevelKeyboardProc(int nCode, IntPtr wParam, IntPtr lParam);
    
    // 窗口样式常量
    const int GWL_EXSTYLE = -20;
    const int GWL_STYLE = -16;
    const int WS_EX_LAYERED = 0x80000;
    const int WS_EX_TOPMOST = 0x8;
    const int WS_EX_TOOLWINDOW = 0x80;
    const int WS_EX_TRANSPARENT = 0x20; // 点击穿透
    const int WS_CHILD = 0x40000000;
    const int WS_VISIBLE = 0x10000000;
    
    const uint LWA_ALPHA = 0x2;
    const uint LWA_COLORKEY = 0x1;
    
    static readonly IntPtr HWND_TOPMOST = new IntPtr(-1);
    static readonly IntPtr HWND_NOTOPMOST = new IntPtr(-2);
    static readonly IntPtr HWND_BOTTOM = new IntPtr(1);
    const uint SWP_NOMOVE = 0x2;
    const uint SWP_NOSIZE = 0x1;
    const uint SWP_NOACTIVATE = 0x10;
    const uint SWP_SHOWWINDOW = 0x40;
    
    const int WM_NCLBUTTONDOWN = 0xA1;
    const int HT_CAPTION = 0x2;
    
    const int SW_SHOW = 5;
    const int SW_RESTORE = 9;
    
    // 键盘钩子常量
    const int WH_KEYBOARD_LL = 13;
    const int WM_KEYDOWN = 0x0100;
    const int WM_SYSKEYDOWN = 0x0104;
    
    #endregion
    
    #region 配置
    
    // 窗口大小
    const int WINDOW_WIDTH = 220;
    const int WINDOW_HEIGHT = 170;
    const int MARGIN = 16;
    
    // 主窗口句柄（Flutter 主窗口）
    static IntPtr _mainWindowHandle = IntPtr.Zero;
    
    // GIF 资源路径
    static string _gifPath = "";
    
    // 是否置顶显示（默认 true，置顶显示）
    static bool _alwaysOnTop = true;
    
    // 双击检测相关
    static Timer _animationTimer = null;
    static PictureBox _currentPictureBox = null;
    static string _idleGifPath = "";  // 待机动画路径
    static string _petGifPath = "";   // 被抚摸动画路径
    static bool _isPlayingPetAnimation = false;
    
    // 打字动画相关
    static string _typingGifPath = "";  // 打字动画路径
    static bool _isTyping = false;      // 是否正在打字
    static Timer _typingTimer = null;   // 打字超时计时器
    static IntPtr _keyboardHookID = IntPtr.Zero;  // 键盘钩子句柄
    static LowLevelKeyboardProc _keyboardProc = null;  // 键盘钩子回调
    const int TYPING_TIMEOUT = 2000;    // 打字超时时间（毫秒）
    
    // 拖动检测
    static bool _isDragging = false;
    static Point _dragStartPoint = Point.Empty;
    
    #endregion
    
    #region 主入口
    
    [STAThread]
    static void Main(string[] args)
    {
        try
        {
            // 解析命令行参数
            ParseArguments(args);
            
            // 初始化 Windows Forms
            Application.EnableVisualStyles();
            Application.SetCompatibleTextRenderingDefault(false);
            
            // 创建猫猫窗口
            var catForm = CreateCatForm();
            
            // 安装全局键盘钩子
            InstallKeyboardHook();
            
            // 输出就绪信号
            Console.WriteLine("READY");
            
            // 运行消息循环
            Application.Run(catForm);
            
            // 卸载键盘钩子
            UninstallKeyboardHook();
            
            // 窗口关闭后，恢复主窗口
            RestoreMainWindow();
        }
        catch (Exception ex)
        {
            Console.Error.WriteLine("ERROR: " + ex.Message);
            Environment.Exit(1);
        }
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
                case "-m":
                case "--main-window":
                    if (i + 1 < args.Length)
                    {
                        long handle;
                        if (long.TryParse(args[++i], out handle))
                        {
                            _mainWindowHandle = new IntPtr(handle);
                        }
                    }
                    break;
                    
                case "-g":
                case "--gif":
                    if (i + 1 < args.Length)
                    {
                        _gifPath = args[++i];
                    }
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
        Console.WriteLine("CatMode - 猫猫模式工具");
        Console.WriteLine();
        Console.WriteLine("用法: CatMode.exe [选项]");
        Console.WriteLine();
        Console.WriteLine("选项:");
        Console.WriteLine("  -m, --main-window <句柄>  主窗口句柄（用于返回时恢复）");
        Console.WriteLine("  -g, --gif <路径>          GIF 动画文件路径");
        Console.WriteLine("  -h, --help                显示此帮助信息");
    }
    
    #endregion
    
    #region 猫猫窗口创建
    
    /// <summary>
    /// 创建猫猫窗口
    /// </summary>
    static Form CreateCatForm()
    {
        var form = new Form
        {
            FormBorderStyle = FormBorderStyle.None,
            StartPosition = FormStartPosition.Manual,
            Size = new Size(WINDOW_WIDTH, WINDOW_HEIGHT),
            ShowInTaskbar = false,
            TopMost = true,
            BackColor = Color.Lime, // 使用亮绿色作为透明键
            TransparencyKey = Color.Lime // 亮绿色完全透明
        };
        
        // 计算窗口位置（屏幕右下角）
        var screen = Screen.PrimaryScreen.WorkingArea;
        form.Location = new Point(
            screen.Right - WINDOW_WIDTH - MARGIN,
            screen.Bottom - WINDOW_HEIGHT - MARGIN
        );
        
        // 创建 PictureBox 显示 GIF
        var pictureBox = new PictureBox
        {
            Dock = DockStyle.Fill,
            SizeMode = PictureBoxSizeMode.Zoom,
            BackColor = Color.Lime // 与窗口背景一致，会变透明
        };
        
        // 加载 GIF 图片
        LoadGifImage(pictureBox);
        
        form.Controls.Add(pictureBox);
        
        // 设置窗口样式
        form.Load += (s, e) =>
        {
            IntPtr hwnd = form.Handle;
            
            // 获取当前扩展样式
            int exStyle = GetWindowLong(hwnd, GWL_EXSTYLE);
            
            // 添加分层、工具窗口样式
            exStyle |= WS_EX_LAYERED | WS_EX_TOOLWINDOW;
            SetWindowLong(hwnd, GWL_EXSTYLE, exStyle);
            
            // 应用初始窗口模式
            if (_alwaysOnTop)
            {
                // 置顶模式
                SetWindowPos(hwnd, HWND_TOPMOST, 0, 0, 0, 0, 
                    SWP_NOMOVE | SWP_NOSIZE | SWP_NOACTIVATE | SWP_SHOWWINDOW);
            }
            else
            {
                // 桌面显示模式：取消置顶并移到底层
                SetWindowPos(hwnd, HWND_NOTOPMOST, 0, 0, 0, 0, 
                    SWP_NOMOVE | SWP_NOSIZE | SWP_NOACTIVATE);
                SetWindowPos(hwnd, HWND_BOTTOM, 0, 0, 0, 0, 
                    SWP_NOMOVE | SWP_NOSIZE | SWP_NOACTIVATE);
            }
        };
        
        // 鼠标按下事件 - 记录拖动起始点
        pictureBox.MouseDown += (s, e) =>
        {
            if (e.Button == MouseButtons.Left)
            {
                _isDragging = false;
                _dragStartPoint = e.Location;
            }
        };
        
        // 鼠标移动事件 - 检测是否在拖动
        pictureBox.MouseMove += (s, e) =>
        {
            if (e.Button == MouseButtons.Left)
            {
                // 如果鼠标移动超过 5 像素，认为是拖动
                if (Math.Abs(e.Location.X - _dragStartPoint.X) > 5 || 
                    Math.Abs(e.Location.Y - _dragStartPoint.Y) > 5)
                {
                    _isDragging = true;
                    ReleaseCapture();
                    SendMessage(form.Handle, WM_NCLBUTTONDOWN, HT_CAPTION, 0);
                }
            }
        };
        
        // 鼠标抬起事件 - 重置拖动状态
        pictureBox.MouseUp += (s, e) =>
        {
            if (e.Button == MouseButtons.Left)
            {
                _isDragging = false;
            }
        };
        
        // 鼠标单击事件 - 返回主窗口（延迟执行，避免与双击冲突）
        pictureBox.Click += (s, e) =>
        {
            // 如果是拖动操作，不处理点击
            if (_isDragging)
            {
                return;
            }
            
            // 延迟执行退出逻辑，给双击检测留出时间
            Timer exitTimer = new Timer();
            exitTimer.Interval = 300; // 等待 300ms
            exitTimer.Tick += (sender, args) =>
            {
                exitTimer.Stop();
                exitTimer.Dispose();
                
                // 如果不是在播放动画，则退出
                if (!_isPlayingPetAnimation)
                {
                    form.Close();
                }
            };
            exitTimer.Start();
        };
        
        // 鼠标双击事件 - 播放被抚摸动画
        pictureBox.DoubleClick += (s, e) =>
        {
            // 如果是拖动操作，不处理双击
            if (_isDragging)
            {
                return;
            }
            
            // 双击：播放被抚摸动画
            if (!string.IsNullOrEmpty(_petGifPath) && !_isPlayingPetAnimation)
            {
                PlayPetAnimation(pictureBox);
            }
        };
        
        // 创建右键菜单
        var contextMenu = new ContextMenuStrip();
        
        // 添加"退出猫猫模式"菜单项
        var exitMenuItem = new ToolStripMenuItem
        {
            Text = "退出猫猫模式",
            Font = new Font("Microsoft YaHei UI", 9, FontStyle.Regular)
        };
        exitMenuItem.Click += (s, e) =>
        {
            form.Close();
        };
        contextMenu.Items.Add(exitMenuItem);
        
        // 添加分隔线
        contextMenu.Items.Add(new ToolStripSeparator());
        
        // 添加"设置猫猫模式"菜单项
        var settingsMenuItem = new ToolStripMenuItem
        {
            Text = "设置猫猫模式",
            Font = new Font("Microsoft YaHei UI", 9, FontStyle.Regular)
        };
        
        // 先声明两个菜单项变量（避免作用域问题）
        ToolStripMenuItem topMostMenuItem = null;
        ToolStripMenuItem desktopModeMenuItem = null;
        
        // 子菜单：置顶显示（默认）
        topMostMenuItem = new ToolStripMenuItem
        {
            Text = "置顶显示（默认）",
            Font = new Font("Microsoft YaHei UI", 9, FontStyle.Regular),
            CheckOnClick = true,
            Checked = _alwaysOnTop
        };
        topMostMenuItem.CheckedChanged += (s, e) =>
        {
            if (topMostMenuItem.Checked)
            {
                _alwaysOnTop = true;
                desktopModeMenuItem.Checked = false;
                UpdateWindowMode(form);
                MessageBox.Show(
                    "已切换到置顶模式\n猫猫将显示在所有应用窗口上方", 
                    "设置已更新", 
                    MessageBoxButtons.OK, 
                    MessageBoxIcon.Information
                );
            }
        };
        settingsMenuItem.DropDownItems.Add(topMostMenuItem);
        
        // 子菜单：桌面显示
        desktopModeMenuItem = new ToolStripMenuItem
        {
            Text = "桌面显示",
            Font = new Font("Microsoft YaHei UI", 9, FontStyle.Regular),
            CheckOnClick = true,
            Checked = !_alwaysOnTop
        };
        desktopModeMenuItem.CheckedChanged += (s, e) =>
        {
            if (desktopModeMenuItem.Checked)
            {
                _alwaysOnTop = false;
                topMostMenuItem.Checked = false;
                UpdateWindowMode(form);
                MessageBox.Show(
                    "已切换到桌面显示模式\n猫猫将显示在桌面上，位于应用窗口后面", 
                    "设置已更新", 
                    MessageBoxButtons.OK, 
                    MessageBoxIcon.Information
                );
            }
        };
        settingsMenuItem.DropDownItems.Add(desktopModeMenuItem);
        
        // 添加说明
        settingsMenuItem.DropDownItems.Add(new ToolStripSeparator());
        var helpMenuItem = new ToolStripMenuItem
        {
            Text = "💡 置顶：猫猫在所有窗口上方",
            Font = new Font("Microsoft YaHei UI", 8, FontStyle.Italic),
            Enabled = false
        };
        settingsMenuItem.DropDownItems.Add(helpMenuItem);
        
        var helpMenuItem2 = new ToolStripMenuItem
        {
            Text = "💡 桌面显示：在应用窗口后面",
            Font = new Font("Microsoft YaHei UI", 8, FontStyle.Italic),
            Enabled = false
        };
        settingsMenuItem.DropDownItems.Add(helpMenuItem2);
        
        contextMenu.Items.Add(settingsMenuItem);
        
        // 添加分隔线
        contextMenu.Items.Add(new ToolStripSeparator());
        
        // 添加"打字动画"开关菜单项
        var typingAnimationMenuItem = new ToolStripMenuItem
        {
            Text = "启用打字动画",
            Font = new Font("Microsoft YaHei UI", 9, FontStyle.Regular),
            CheckOnClick = true,
            Checked = true  // 默认启用
        };
        typingAnimationMenuItem.CheckedChanged += (s, e) =>
        {
            if (typingAnimationMenuItem.Checked)
            {
                InstallKeyboardHook();
                Console.WriteLine("STATUS: Typing animation enabled");
            }
            else
            {
                UninstallKeyboardHook();
                // 如果当前正在播放打字动画，恢复待机动画
                if (_isTyping && _currentPictureBox != null)
                {
                    _isTyping = false;
                    if (_typingTimer != null)
                    {
                        _typingTimer.Stop();
                        _typingTimer.Dispose();
                        _typingTimer = null;
                    }
                    RestoreIdleAnimation(_currentPictureBox);
                }
                Console.WriteLine("STATUS: Typing animation disabled");
            }
        };
        contextMenu.Items.Add(typingAnimationMenuItem);
        
        // 将右键菜单绑定到 PictureBox
        pictureBox.ContextMenuStrip = contextMenu;
        
        return form;
    }
    
    /// <summary>
    /// 应用桌面模式（嵌入桌面）
    /// </summary>
    static void ApplyDesktopMode(IntPtr hwnd)
    {
        try
        {
            // 获取桌面 WorkerW 窗口
            IntPtr desktopHwnd = GetDesktopWorkerW();
            
            if (desktopHwnd != IntPtr.Zero)
            {
                // 将窗口设为桌面的子窗口
                SetParent(hwnd, desktopHwnd);
                
                // 设置为子窗口样式
                SetWindowLong(hwnd, GWL_STYLE, WS_CHILD | WS_VISIBLE);
                
                int exStyle = GetWindowLong(hwnd, GWL_EXSTYLE);
                exStyle |= WS_EX_LAYERED | WS_EX_TOOLWINDOW;
                SetWindowLong(hwnd, GWL_EXSTYLE, exStyle);
                
                Console.WriteLine("STATUS: Applied Desktop mode on startup");
            }
            else
            {
                Console.Error.WriteLine("WARNING: Failed to get desktop window, using TopMost instead");
                SetWindowPos(hwnd, HWND_TOPMOST, 0, 0, 0, 0, 
                    SWP_NOMOVE | SWP_NOSIZE | SWP_NOACTIVATE | SWP_SHOWWINDOW);
            }
        }
        catch (Exception ex)
        {
            Console.Error.WriteLine("ERROR: Failed to apply desktop mode: " + ex.Message);
        }
    }
    
    /// <summary>
    /// 更新窗口模式（切换置顶/桌面显示）
    /// </summary>
    static void UpdateWindowMode(Form form)
    {
        try
        {
            IntPtr hwnd = form.Handle;
            
            if (_alwaysOnTop)
            {
                // 置顶模式：设置为 TOPMOST
                SetWindowPos(hwnd, HWND_TOPMOST, 0, 0, 0, 0, 
                    SWP_NOMOVE | SWP_NOSIZE | SWP_NOACTIVATE | SWP_SHOWWINDOW);
                
                Console.WriteLine("STATUS: Switched to TopMost mode");
            }
            else
            {
                // 桌面显示模式：取消置顶并移到底层
                // 第一步：取消 TOPMOST 状态
                SetWindowPos(hwnd, HWND_NOTOPMOST, 0, 0, 0, 0, 
                    SWP_NOMOVE | SWP_NOSIZE | SWP_NOACTIVATE);
                
                // 第二步：将窗口移动到 Z-order 最底层
                SetWindowPos(hwnd, HWND_BOTTOM, 0, 0, 0, 0, 
                    SWP_NOMOVE | SWP_NOSIZE | SWP_NOACTIVATE);
                
                Console.WriteLine("STATUS: Switched to Desktop mode (Bottom layer)");
            }
        }
        catch (Exception ex)
        {
            Console.Error.WriteLine("ERROR: Failed to update window mode: " + ex.Message);
        }
    }
    
    /// <summary>
    /// 获取桌面 WorkerW 窗口句柄
    /// </summary>
    static IntPtr GetDesktopWorkerW()
    {
        try
        {
            // 找到 Progman 窗口
            IntPtr progman = FindWindow("Progman", null);
            if (progman == IntPtr.Zero) return IntPtr.Zero;
            
            // 发送消息创建 WorkerW
            SendMessageTimeout(progman, 0x052C, 0, 0, 0x0000, 1000, IntPtr.Zero);
            
            // 查找 WorkerW 窗口
            IntPtr workerW = IntPtr.Zero;
            IntPtr hwnd = FindWindowEx(IntPtr.Zero, IntPtr.Zero, "WorkerW", null);
            
            while (hwnd != IntPtr.Zero)
            {
                IntPtr shellView = FindWindowEx(hwnd, IntPtr.Zero, "SHELLDLL_DefView", null);
                if (shellView != IntPtr.Zero)
                {
                    // 找到包含桌面图标的 WorkerW，返回下一个 WorkerW
                    workerW = FindWindowEx(IntPtr.Zero, hwnd, "WorkerW", null);
                    break;
                }
                hwnd = FindWindowEx(IntPtr.Zero, hwnd, "WorkerW", null);
            }
            
            return workerW != IntPtr.Zero ? workerW : progman;
        }
        catch (Exception ex)
        {
            Console.Error.WriteLine("ERROR: Failed to get desktop WorkerW: " + ex.Message);
            return IntPtr.Zero;
        }
    }
    
    /// <summary>
    /// 加载 GIF 图片
    /// </summary>
    static void LoadGifImage(PictureBox pictureBox)
    {
        try
        {
            // 优先使用命令行指定的 GIF 路径
            if (!string.IsNullOrEmpty(_gifPath) && File.Exists(_gifPath))
            {
                pictureBox.Image = Image.FromFile(_gifPath);
                _idleGifPath = _gifPath;
                Console.WriteLine("STATUS: Loaded GIF from: " + _gifPath);
            }
            else
            {
                // 查找默认 GIF 文件
                string exeDir = Path.GetDirectoryName(Application.ExecutablePath);
                string[] possiblePaths = new string[]
                {
                    Path.Combine(exeDir, "assets", "mao-dj.gif"),
                    Path.Combine(exeDir, "assets", "cat_idle.gif"),
                    Path.Combine(exeDir, "assets", "cat.gif"),
                    Path.Combine(exeDir, "mao-dj.gif"),
                    Path.Combine(exeDir, "cat_idle.gif"),
                    Path.Combine(exeDir, "cat.gif")
                };
                
                bool foundIdle = false;
                foreach (string path in possiblePaths)
                {
                    if (File.Exists(path))
                    {
                        pictureBox.Image = Image.FromFile(path);
                        _idleGifPath = path;
                        foundIdle = true;
                        Console.WriteLine("STATUS: Loaded idle GIF from: " + path);
                        break;
                    }
                }
                
                if (!foundIdle)
                {
                    // 如果没有找到 GIF，使用默认图标
                    Console.WriteLine("WARNING: No GIF file found, using default icon");
                    CreateDefaultCatImage(pictureBox);
                    return;
                }
            }
            
            // 查找被抚摸动画 GIF
            string exeDir2 = Path.GetDirectoryName(Application.ExecutablePath);
            string[] petPaths = new string[]
            {
                Path.Combine(exeDir2, "assets", "mao-bfm.gif"),
                Path.Combine(exeDir2, "mao-bfm.gif")
            };
            
            foreach (string path in petPaths)
            {
                if (File.Exists(path))
                {
                    _petGifPath = path;
                    Console.WriteLine("STATUS: Found pet animation GIF: " + path);
                    break;
                }
            }
            
            if (string.IsNullOrEmpty(_petGifPath))
            {
                Console.WriteLine("WARNING: Pet animation GIF (mao-bfm.gif) not found");
            }
            
            // 查找打字动画 GIF
            string[] typingPaths = new string[]
            {
                Path.Combine(exeDir2, "assets", "mao-dz.gif"),
                Path.Combine(exeDir2, "mao-dz.gif")
            };
            
            foreach (string path in typingPaths)
            {
                if (File.Exists(path))
                {
                    _typingGifPath = path;
                    Console.WriteLine("STATUS: Found typing animation GIF: " + path);
                    break;
                }
            }
            
            if (string.IsNullOrEmpty(_typingGifPath))
            {
                Console.WriteLine("WARNING: Typing animation GIF (mao-dz.gif) not found");
            }
            
            // 保存当前 PictureBox 引用
            _currentPictureBox = pictureBox;
        }
        catch (Exception ex)
        {
            Console.Error.WriteLine("WARNING: Failed to load GIF: " + ex.Message);
            CreateDefaultCatImage(pictureBox);
        }
    }
    
    /// <summary>
    /// 创建默认猫猫图像（当没有 GIF 时）
    /// </summary>
    static void CreateDefaultCatImage(PictureBox pictureBox)
    {
        // 创建一个简单的猫猫图像
        Bitmap bmp = new Bitmap(WINDOW_WIDTH, WINDOW_HEIGHT);
        using (Graphics g = Graphics.FromImage(bmp))
        {
            // 设置抗锯齿
            g.SmoothingMode = System.Drawing.Drawing2D.SmoothingMode.AntiAlias;
            
            // 绘制渐变背景
            using (var brush = new System.Drawing.Drawing2D.LinearGradientBrush(
                new Rectangle(0, 0, WINDOW_WIDTH, WINDOW_HEIGHT),
                Color.FromArgb(255, 182, 193), // 浅粉色
                Color.FromArgb(221, 160, 221), // 浅紫色
                45f))
            {
                g.FillRectangle(brush, 0, 0, WINDOW_WIDTH, WINDOW_HEIGHT);
            }
            
            // 绘制圆角矩形边框
            using (Pen pen = new Pen(Color.White, 3))
            {
                g.DrawRectangle(pen, 5, 5, WINDOW_WIDTH - 10, WINDOW_HEIGHT - 10);
            }
            
            // 绘制猫猫表情
            Font font = new Font("Microsoft YaHei UI", 32, FontStyle.Bold);
            string catFace = "=^・ω・^=";
            SizeF textSize = g.MeasureString(catFace, font);
            float x = (WINDOW_WIDTH - textSize.Width) / 2;
            float y = (WINDOW_HEIGHT - textSize.Height) / 2 - 20;
            
            // 绘制文字阴影
            using (SolidBrush shadowBrush = new SolidBrush(Color.FromArgb(100, 0, 0, 0)))
            {
                g.DrawString(catFace, font, shadowBrush, x + 2, y + 2);
            }
            
            // 绘制文字
            using (SolidBrush textBrush = new SolidBrush(Color.White))
            {
                g.DrawString(catFace, font, textBrush, x, y);
            }
            
            // 绘制猫爪图标
            Font iconFont = new Font("Segoe UI Symbol", 24);
            string pawIcon = "🐾";
            SizeF iconSize = g.MeasureString(pawIcon, iconFont);
            float iconX = (WINDOW_WIDTH - iconSize.Width) / 2;
            float iconY = y + textSize.Height + 10;
            
            using (SolidBrush iconBrush = new SolidBrush(Color.White))
            {
                g.DrawString(pawIcon, iconFont, iconBrush, iconX, iconY);
            }
        }
        
        pictureBox.Image = bmp;
    }
    
    /// <summary>
    /// 播放被抚摸动画
    /// </summary>
    static void PlayPetAnimation(PictureBox pictureBox)
    {
        try
        {
            if (string.IsNullOrEmpty(_petGifPath) || !File.Exists(_petGifPath))
            {
                Console.WriteLine("WARNING: Pet animation not available");
                return;
            }
            
            // 标记正在播放动画
            _isPlayingPetAnimation = true;
            
            // 切换到被抚摸动画
            if (pictureBox.Image != null)
            {
                pictureBox.Image.Dispose();
            }
            pictureBox.Image = Image.FromFile(_petGifPath);
            Console.WriteLine("STATUS: Playing pet animation");
            
            // 停止之前的计时器（如果有）
            if (_animationTimer != null)
            {
                _animationTimer.Stop();
                _animationTimer.Dispose();
            }
            
            // 创建新的计时器，3 秒后恢复待机动画
            _animationTimer = new Timer();
            _animationTimer.Interval = 3000; // 3 秒
            _animationTimer.Tick += (s, e) =>
            {
                _animationTimer.Stop();
                RestoreIdleAnimation(pictureBox);
            };
            _animationTimer.Start();
        }
        catch (Exception ex)
        {
            Console.Error.WriteLine("ERROR: Failed to play pet animation: " + ex.Message);
            _isPlayingPetAnimation = false;
        }
    }
    
    /// <summary>
    /// 恢复待机动画
    /// </summary>
    static void RestoreIdleAnimation(PictureBox pictureBox)
    {
        try
        {
            if (string.IsNullOrEmpty(_idleGifPath) || !File.Exists(_idleGifPath))
            {
                Console.WriteLine("WARNING: Idle animation not available");
                return;
            }
            
            // 切换回待机动画
            if (pictureBox.Image != null)
            {
                pictureBox.Image.Dispose();
            }
            pictureBox.Image = Image.FromFile(_idleGifPath);
            Console.WriteLine("STATUS: Restored idle animation");
            
            // 标记动画播放结束
            _isPlayingPetAnimation = false;
        }
        catch (Exception ex)
        {
            Console.Error.WriteLine("ERROR: Failed to restore idle animation: " + ex.Message);
            _isPlayingPetAnimation = false;
        }
    }
    
    #endregion
    
    #region 键盘钩子和打字动画
    
    /// <summary>
    /// 安装全局键盘钩子
    /// </summary>
    static void InstallKeyboardHook()
    {
        try
        {
            if (_keyboardHookID != IntPtr.Zero)
            {
                // 已经安装过了
                return;
            }
            
            _keyboardProc = KeyboardHookCallback;
            using (var curProcess = System.Diagnostics.Process.GetCurrentProcess())
            using (var curModule = curProcess.MainModule)
            {
                _keyboardHookID = SetWindowsHookEx(WH_KEYBOARD_LL, _keyboardProc, 
                    GetModuleHandle(curModule.ModuleName), 0);
            }
            
            if (_keyboardHookID == IntPtr.Zero)
            {
                Console.Error.WriteLine("WARNING: Failed to install keyboard hook");
            }
            else
            {
                Console.WriteLine("STATUS: Keyboard hook installed");
            }
        }
        catch (Exception ex)
        {
            Console.Error.WriteLine("ERROR: Failed to install keyboard hook: " + ex.Message);
        }
    }
    
    /// <summary>
    /// 卸载全局键盘钩子
    /// </summary>
    static void UninstallKeyboardHook()
    {
        try
        {
            if (_keyboardHookID != IntPtr.Zero)
            {
                UnhookWindowsHookEx(_keyboardHookID);
                _keyboardHookID = IntPtr.Zero;
                Console.WriteLine("STATUS: Keyboard hook uninstalled");
            }
        }
        catch (Exception ex)
        {
            Console.Error.WriteLine("ERROR: Failed to uninstall keyboard hook: " + ex.Message);
        }
    }
    
    /// <summary>
    /// 键盘钩子回调函数
    /// </summary>
    static IntPtr KeyboardHookCallback(int nCode, IntPtr wParam, IntPtr lParam)
    {
        try
        {
            if (nCode >= 0 && (wParam == (IntPtr)WM_KEYDOWN || wParam == (IntPtr)WM_SYSKEYDOWN))
            {
                // 检测到键盘按下事件
                OnKeyPressed();
            }
        }
        catch (Exception ex)
        {
            Console.Error.WriteLine("ERROR: Keyboard hook callback error: " + ex.Message);
        }
        
        return CallNextHookEx(_keyboardHookID, nCode, wParam, lParam);
    }
    
    /// <summary>
    /// 处理键盘按下事件
    /// </summary>
    static void OnKeyPressed()
    {
        try
        {
            if (_currentPictureBox == null || string.IsNullOrEmpty(_typingGifPath))
            {
                return;
            }
            
            // 如果还没有开始打字，切换到打字动画
            if (!_isTyping)
            {
                _isTyping = true;
                
                // 停止被抚摸动画计时器（如果正在播放）
                if (_animationTimer != null)
                {
                    _animationTimer.Stop();
                    _animationTimer.Dispose();
                    _animationTimer = null;
                }
                _isPlayingPetAnimation = false;
                
                // 切换到打字动画
                _currentPictureBox.Invoke((MethodInvoker)delegate
                {
                    if (_currentPictureBox.Image != null)
                    {
                        _currentPictureBox.Image.Dispose();
                    }
                    _currentPictureBox.Image = Image.FromFile(_typingGifPath);
                });
                
                Console.WriteLine("STATUS: Started typing animation");
            }
            
            // 重置打字超时计时器
            if (_typingTimer != null)
            {
                _typingTimer.Stop();
                _typingTimer.Dispose();
            }
            
            _typingTimer = new Timer();
            _typingTimer.Interval = TYPING_TIMEOUT;
            _typingTimer.Tick += (s, e) =>
            {
                _typingTimer.Stop();
                OnTypingStopped();
            };
            _typingTimer.Start();
        }
        catch (Exception ex)
        {
            Console.Error.WriteLine("ERROR: Failed to handle key press: " + ex.Message);
        }
    }
    
    /// <summary>
    /// 处理打字停止事件
    /// </summary>
    static void OnTypingStopped()
    {
        try
        {
            if (!_isTyping || _currentPictureBox == null)
            {
                return;
            }
            
            _isTyping = false;
            
            // 恢复待机动画
            _currentPictureBox.Invoke((MethodInvoker)delegate
            {
                RestoreIdleAnimation(_currentPictureBox);
            });
            
            Console.WriteLine("STATUS: Stopped typing, restored idle animation");
        }
        catch (Exception ex)
        {
            Console.Error.WriteLine("ERROR: Failed to handle typing stopped: " + ex.Message);
        }
    }
    
    #endregion
    
    #region 窗口恢复
    
    /// <summary>
    /// 恢复主窗口
    /// </summary>
    static void RestoreMainWindow()
    {
        if (_mainWindowHandle != IntPtr.Zero)
        {
            try
            {
                // 显示并激活主窗口
                ShowWindow(_mainWindowHandle, SW_RESTORE);
                ShowWindow(_mainWindowHandle, SW_SHOW);
                SetForegroundWindow(_mainWindowHandle);
                Console.WriteLine("STATUS: Main window restored");
            }
            catch (Exception ex)
            {
                Console.Error.WriteLine("WARNING: Failed to restore main window: " + ex.Message);
            }
        }
    }
    
    #endregion
}
