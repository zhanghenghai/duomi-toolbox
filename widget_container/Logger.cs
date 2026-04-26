using System;
using System.IO;

namespace WidgetContainer
{
    /// <summary>
    /// 简单的日志记录器
    /// </summary>
    public static class Logger
    {
        private static readonly string LogPath;
        private static readonly object LockObj = new();
        
        static Logger()
        {
            // 日志文件保存在用户 AppData 目录
            var appData = Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData);
            var logDir = Path.Combine(appData, "FlutterTools", "logs");
            Directory.CreateDirectory(logDir);
            LogPath = Path.Combine(logDir, "widget_container.log");
            
            // 启动时清理旧日志（保留最近 1MB）
            TruncateLogIfNeeded();
        }
        
        public static void Info(string message)
        {
            Log("INFO", message);
        }
        
        public static void Warning(string message)
        {
            Log("WARN", message);
        }
        
        public static void Error(string message)
        {
            Log("ERROR", message);
        }
        
        public static void Debug(string message)
        {
#if DEBUG
            Log("DEBUG", message);
#endif
        }
        
        private static void Log(string level, string message)
        {
            var timestamp = DateTime.Now.ToString("yyyy-MM-dd HH:mm:ss.fff");
            var logLine = $"[{timestamp}] [{level}] {message}";
            
            // 输出到控制台（调试用）
            Console.WriteLine(logLine);
            
            // 写入文件（使用 UTF-8 编码）
            lock (LockObj)
            {
                try
                {
                    File.AppendAllText(LogPath, logLine + Environment.NewLine, System.Text.Encoding.UTF8);
                }
                catch
                {
                    // 忽略日志写入错误
                }
            }
        }
        
        private static void TruncateLogIfNeeded()
        {
            try
            {
                if (!File.Exists(LogPath)) return;
                
                var fileInfo = new FileInfo(LogPath);
                if (fileInfo.Length > 1024 * 1024) // 1MB
                {
                    // 保留最后 500KB
                    var content = File.ReadAllText(LogPath);
                    var keepLength = Math.Min(content.Length, 500 * 1024);
                    var startIndex = content.Length - keepLength;
                    File.WriteAllText(LogPath, content.Substring(startIndex));
                }
            }
            catch
            {
                // 忽略错误
            }
        }
    }
}
