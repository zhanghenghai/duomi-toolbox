using System.Windows;

namespace WidgetContainer
{
    /// <summary>
    /// 小部件容器应用程序入口
    /// </summary>
    public partial class App : System.Windows.Application
    {
        protected override void OnStartup(StartupEventArgs e)
        {
            base.OnStartup(e);
            
            // 设置未处理异常处理器
            DispatcherUnhandledException += (s, args) =>
            {
                Logger.Error($"未处理的异常: {args.Exception}");
                args.Handled = true; // 防止应用崩溃
            };
            
            AppDomain.CurrentDomain.UnhandledException += (s, args) =>
            {
                Logger.Error($"域未处理异常: {args.ExceptionObject}");
            };
            
            Logger.Info("WidgetContainer 启动");
        }
        
        protected override void OnExit(ExitEventArgs e)
        {
            Logger.Info("WidgetContainer 退出");
            base.OnExit(e);
        }
    }
}
