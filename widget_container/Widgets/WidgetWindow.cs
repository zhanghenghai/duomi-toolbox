using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Runtime.InteropServices;
using System.Windows;
using System.Windows.Input;
using System.Windows.Interop;
using System.Windows.Media;
using System.Windows.Threading;

namespace WidgetContainer.Widgets
{
    /// <summary>
    /// 小部件窗口基类 - 所有小部件继承此类
    /// </summary>
    public abstract class WidgetWindow : Window
    {
        #region Win32 API

        [DllImport("user32.dll")]
        private static extern int SetWindowLong(IntPtr hWnd, int nIndex, int dwNewLong);

        [DllImport("user32.dll")]
        private static extern int GetWindowLong(IntPtr hWnd, int nIndex);

        [DllImport("user32.dll")]
        private static extern bool SetWindowPos(IntPtr hWnd, IntPtr hWndInsertAfter, int X, int Y, int cx, int cy, uint uFlags);

        [DllImport("user32.dll")]
        private static extern IntPtr FindWindow(string? lpClassName, string? lpWindowName);

        [DllImport("user32.dll")]
        private static extern IntPtr FindWindowEx(IntPtr hwndParent, IntPtr hwndChildAfter, string? lpszClass, string? lpszWindow);

        [DllImport("user32.dll")]
        private static extern IntPtr SetParent(IntPtr hWndChild, IntPtr hWndNewParent);

        [DllImport("user32.dll")]
        private static extern IntPtr SendMessageTimeout(IntPtr hWnd, uint msg, IntPtr wParam, IntPtr lParam, uint fuFlags, uint uTimeout, out IntPtr lpdwResult);

        [DllImport("user32.dll")]
        private static extern IntPtr GetWindow(IntPtr hWnd, uint uCmd);

        [DllImport("user32.dll")]
        private static extern bool ReleaseCapture();

        [DllImport("user32.dll")]
        private static extern IntPtr SendMessage(IntPtr hWnd, uint msg, IntPtr wParam, IntPtr lParam);

        [DllImport("user32.dll")]
        private static extern bool ShowWindow(IntPtr hWnd, int nCmdShow);

        [DllImport("user32.dll")]
        private static extern bool IsWindowVisible(IntPtr hWnd);

        [DllImport("user32.dll")]
        private static extern bool IsIconic(IntPtr hWnd);

        [DllImport("user32.dll")]
        private static extern IntPtr GetForegroundWindow();

        [DllImport("user32.dll")]
        private static extern uint GetWindowThreadProcessId(IntPtr hWnd, out uint processId);

        private const int SW_SHOWNOACTIVATE = 4;
        private const int SW_SHOW = 5;

        private const int GWL_EXSTYLE = -20;
        private const int WS_EX_TOOLWINDOW = 0x00000080;

        private const uint WM_NCLBUTTONDOWN = 0x00A1;
        private const int HTCAPTION = 2;

        private static readonly IntPtr HWND_TOPMOST = new(-1);
        private static readonly IntPtr HWND_NOTOPMOST = new(-2);
        private static readonly IntPtr HWND_TOP = new(0);
        private static readonly IntPtr HWND_BOTTOM = new(1);

        private const uint SWP_NOSIZE = 0x0001;
        private const uint SWP_NOMOVE = 0x0002;
        private const uint SWP_NOACTIVATE = 0x0010;
        private const uint SWP_NOOWNERZORDER = 0x0200;
        private const uint SWP_SHOWWINDOW = 0x0040;

        private const uint GW_HWNDPREV = 3;

        #endregion

        public static event Action<string, double, double, double, double>? WidgetBoundsChanged;

        private static readonly List<WidgetWindow> RegisteredWidgets = new();
        private static DispatcherTimer? _zOrderMonitorTimer;
        private static IntPtr _lastForegroundWindow = IntPtr.Zero;
        private static bool _isApplyingBottomOrder;

        public string WidgetId { get; set; } = "";

        public abstract string WidgetType { get; }

        public double WidgetOpacity { get; private set; } = 0.9;

        public bool IsAlwaysOnTop { get; private set; } = false;

        public bool IsPositionLocked { get; private set; } = false;

        protected IntPtr Hwnd { get; private set; }

        private IntPtr _desktopWorkerW = IntPtr.Zero;

        protected WidgetWindow()
        {
            WindowStyle = WindowStyle.None;
            AllowsTransparency = true;
            Background = Brushes.Transparent;
            ShowInTaskbar = false;
            Topmost = false;
            ResizeMode = ResizeMode.NoResize;

            Loaded += OnWindowLoaded;
            LocationChanged += (_, _) => NotifyBoundsChanged();
            SizeChanged += (_, _) => NotifyBoundsChanged();
        }

        private void NotifyBoundsChanged()
        {
            if (!string.IsNullOrEmpty(WidgetId))
            {
                WidgetBoundsChanged?.Invoke(WidgetId, Left, Top, Width, Height);
            }
        }

        private void OnWindowLoaded(object sender, RoutedEventArgs e)
        {
            Hwnd = new WindowInteropHelper(this).Handle;

            var exStyle = GetWindowLong(Hwnd, GWL_EXSTYLE);
            SetWindowLong(Hwnd, GWL_EXSTYLE, exStyle | WS_EX_TOOLWINDOW);

            SetDesktopLevel();
            RegisterWidgetWindow(this);

            Logger.Debug($"小部件窗口加载: {WidgetType} ({WidgetId})");
        }

        /// <summary>
        /// 设置窗口到桌面层级
        /// </summary>
        protected void SetDesktopLevel()
        {
            try
            {
                SetAlwaysOnTop(IsAlwaysOnTop);
            }
            catch (Exception ex)
            {
                Logger.Error($"设置窗口层级失败: {ex.Message}");
                Topmost = false;
            }
        }

        public void SetAlwaysOnTop(bool alwaysOnTop)
        {
            IsAlwaysOnTop = alwaysOnTop;

            if (Hwnd == IntPtr.Zero)
            {
                Logger.Info($"Hwnd 为空，跳过小部件 {WidgetId} 的置顶设置");
                return;
            }

            if (alwaysOnTop)
            {
                Topmost = true;
                SetWindowPos(Hwnd, HWND_TOPMOST, 0, 0, 0, 0,
                    SWP_NOMOVE | SWP_NOSIZE | SWP_NOACTIVATE);

                Logger.Info($"小部件 {WidgetId} 已设置为置顶模式");
            }
            else
            {
                SendToBottom();
                Logger.Info($"小部件 {WidgetId} 已设置为不置顶（底层模式）");
            }

            UpdateZOrderMonitorState();
        }

        public void SetPositionLocked(bool locked)
        {
            IsPositionLocked = locked;
            Logger.Debug($"小部件 {WidgetId} 位置锁定: {locked}");
        }

        private void SendToBottom()
        {
            if (Hwnd == IntPtr.Zero || IsAlwaysOnTop)
            {
                return;
            }

            Topmost = false;
            SetWindowPos(Hwnd, HWND_NOTOPMOST, 0, 0, 0, 0,
                SWP_NOMOVE | SWP_NOSIZE | SWP_NOACTIVATE);
            SetWindowPos(Hwnd, HWND_BOTTOM, 0, 0, 0, 0,
                SWP_NOMOVE | SWP_NOSIZE | SWP_NOACTIVATE);
        }

        private bool RestoreIfHiddenByShowDesktop()
        {
            if (Hwnd == IntPtr.Zero || IsAlwaysOnTop)
            {
                return false;
            }

            var hiddenBySystem = WindowState == WindowState.Minimized ||
                                 IsIconic(Hwnd) ||
                                 !IsWindowVisible(Hwnd);
            if (!hiddenBySystem)
            {
                return false;
            }

            try
            {
                if (WindowState == WindowState.Minimized)
                {
                    WindowState = WindowState.Normal;
                }

                Show();
                ShowWindow(Hwnd, SW_SHOWNOACTIVATE);
                SetWindowPos(Hwnd, HWND_TOP, 0, 0, 0, 0,
                    SWP_NOMOVE | SWP_NOSIZE | SWP_NOACTIVATE | SWP_SHOWWINDOW);
                Logger.Debug($"小部件 {WidgetId} 被显示桌面隐藏，已恢复显示");
                return true;
            }
            catch (Exception ex)
            {
                Logger.Error($"恢复小部件 {WidgetId} 显示失败: {ex.Message}");
                return false;
            }
        }

        private static void RegisterWidgetWindow(WidgetWindow window)
        {
            if (!RegisteredWidgets.Contains(window))
            {
                RegisteredWidgets.Add(window);
            }

            UpdateZOrderMonitorState();
        }

        private static void UnregisterWidgetWindow(WidgetWindow window)
        {
            RegisteredWidgets.Remove(window);
            UpdateZOrderMonitorState();
        }

        private static void UpdateZOrderMonitorState()
        {
            var hasBottomWidgets = RegisteredWidgets.Exists(window =>
                window.Hwnd != IntPtr.Zero &&
                window.IsLoaded &&
                !window.IsAlwaysOnTop);

            if (!hasBottomWidgets)
            {
                _zOrderMonitorTimer?.Stop();
                _lastForegroundWindow = IntPtr.Zero;
                return;
            }

            if (_zOrderMonitorTimer == null)
            {
                _zOrderMonitorTimer = new DispatcherTimer(DispatcherPriority.Background)
                {
                    Interval = TimeSpan.FromMilliseconds(250)
                };
                _zOrderMonitorTimer.Tick += (_, _) => EnsureWidgetsBehindExternalWindows();
            }

            if (!_zOrderMonitorTimer.IsEnabled)
            {
                _zOrderMonitorTimer.Start();
            }
        }

        private static void EnsureWidgetsBehindExternalWindows()
        {
            if (_isApplyingBottomOrder)
            {
                return;
            }

            var bottomWidgets = RegisteredWidgets.FindAll(window =>
                window.Hwnd != IntPtr.Zero &&
                window.IsLoaded &&
                !window.IsAlwaysOnTop);

            if (bottomWidgets.Count == 0)
            {
                UpdateZOrderMonitorState();
                return;
            }

            var restoredHiddenWidget = false;
            foreach (var window in bottomWidgets)
            {
                restoredHiddenWidget |= window.RestoreIfHiddenByShowDesktop();
            }

            if (restoredHiddenWidget)
            {
                return;
            }

            var foregroundWindow = GetForegroundWindow();
            if (foregroundWindow == _lastForegroundWindow)
            {
                return;
            }

            _lastForegroundWindow = foregroundWindow;

            if (IsCurrentProcessWindow(foregroundWindow))
            {
                return;
            }

            try
            {
                _isApplyingBottomOrder = true;
                foreach (var window in bottomWidgets)
                {
                    window.SendToBottom();
                }
            }
            finally
            {
                _isApplyingBottomOrder = false;
            }
        }

        private static bool IsCurrentProcessWindow(IntPtr hwnd)
        {
            if (hwnd == IntPtr.Zero)
            {
                return false;
            }

            GetWindowThreadProcessId(hwnd, out var processId);
            return processId == (uint)Process.GetCurrentProcess().Id;
        }

        /// <summary>
        /// 获取桌面 WorkerW 窗口句柄
        /// </summary>
        private IntPtr GetDesktopWorkerW()
        {
            var progman = FindWindow("Progman", null);
            if (progman == IntPtr.Zero)
            {
                Logger.Debug("未找到 Progman 窗口");
                return IntPtr.Zero;
            }

            SendMessageTimeout(progman, 0x052C, IntPtr.Zero, IntPtr.Zero, 0, 1000, out _);

            IntPtr workerW = IntPtr.Zero;
            IntPtr hwnd = IntPtr.Zero;

            do
            {
                hwnd = FindWindowEx(IntPtr.Zero, hwnd, "WorkerW", null);
                if (hwnd != IntPtr.Zero)
                {
                    var shellView = FindWindowEx(hwnd, IntPtr.Zero, "SHELLDLL_DefView", null);
                    if (shellView != IntPtr.Zero)
                    {
                        workerW = FindWindowEx(IntPtr.Zero, hwnd, "WorkerW", null);
                        if (workerW != IntPtr.Zero)
                        {
                            Logger.Debug($"找到桌面 WorkerW: {workerW}");
                        }
                        break;
                    }
                }
            } while (hwnd != IntPtr.Zero);

            if (workerW == IntPtr.Zero)
            {
                Logger.Debug("未找到 WorkerW，尝试使用 Progman");
                return progman;
            }

            return workerW;
        }

        public void SetOpacity(double opacity)
        {
            WidgetOpacity = Math.Clamp(opacity, 0.1, 1.0);
            OnOpacityChanged(WidgetOpacity);
        }

        protected virtual void OnOpacityChanged(double opacity)
        {
        }

        public abstract void UpdateConfig(Dictionary<string, object> config);

        public abstract Dictionary<string, object> GetConfig();

        protected void OnHeaderMouseDown(object sender, MouseButtonEventArgs e)
        {
            if (e.LeftButton == MouseButtonState.Pressed)
            {
                e.Handled = true;
                StartWindowDrag();
            }
        }

        protected override void OnMouseLeftButtonDown(MouseButtonEventArgs e)
        {
            base.OnMouseLeftButtonDown(e);
            if (e.LeftButton == MouseButtonState.Pressed)
            {
                StartWindowDrag();
            }
        }

        private void StartWindowDrag()
        {
            if (IsPositionLocked)
            {
                Logger.Debug($"小部件 {WidgetId} 位置已锁定，禁止拖拽");
                return;
            }

            if (Hwnd == IntPtr.Zero)
            {
                return;
            }

            try
            {
                ReleaseCapture();
                SendMessage(Hwnd, WM_NCLBUTTONDOWN, (IntPtr)HTCAPTION, IntPtr.Zero);
            }
            catch (Exception ex)
            {
                Logger.Error($"拖拽窗口失败: {ex.Message}");
            }
        }

        protected override void OnClosed(EventArgs e)
        {
            UnregisterWidgetWindow(this);
            base.OnClosed(e);
        }
    }
}
