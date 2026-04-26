using System.Windows;
using WidgetContainer.Services;

namespace WidgetContainer
{
    /// <summary>
    /// 主窗口 - 隐藏窗口，托管 IPC 服务和小部件管理器
    /// </summary>
    public partial class MainWindow : Window
    {
        private readonly IpcServer _ipcServer;
        private readonly WidgetManager _widgetManager;
        
        public MainWindow()
        {
            InitializeComponent();
            
            // 初始化小部件管理器
            _widgetManager = new WidgetManager();
            
            // 初始化 IPC 服务器
            _ipcServer = new IpcServer(_widgetManager);
            
            Closing += OnClosing;
            
            // 直接启动服务（不等待 Loaded 事件，因为隐藏窗口不会触发 Loaded）
            _ = InitializeServicesAsync();
        }
        
        /// <summary>
        /// 初始化服务 - 启动 IPC 服务器
        /// 注意：不再自动恢复小部件，由 Flutter 端统一控制
        /// </summary>
        private async Task InitializeServicesAsync()
        {
            Logger.Info("开始初始化服务...");
            
            // 启动 IPC 服务器
            await _ipcServer.StartAsync();
            
            // 不再自动恢复小部件，由 Flutter 端统一控制
            // await _widgetManager.RestoreWidgetsAsync();
            Logger.Info("IPC 服务器已启动，等待 Flutter 端连接...");
        }
        
        private void OnClosing(object? sender, System.ComponentModel.CancelEventArgs e)
        {
            Logger.Info("主窗口关闭中...");
            
            // 保存小部件状态
            _widgetManager.SaveWidgets();
            
            // 停止 IPC 服务器
            _ipcServer.Stop();
            
            // 关闭所有小部件窗口
            _widgetManager.CloseAllWidgets();
        }
    }
}
