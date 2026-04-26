using System;
using System.Collections.Generic;
using System.Drawing;
using System.Drawing.Imaging;
using System.IO;
using System.Runtime.InteropServices;
using System.Windows;
using System.Windows.Threading;
using WidgetContainer.Services;

namespace WidgetContainer.Widgets
{
    /// <summary>
    /// 截图录屏小部件
    /// </summary>
    public partial class ScreenCaptureWidgetWindow : WidgetWindow
    {
        public override string WidgetType => "screen_capture";
        
        // Win32 API
        [DllImport("user32.dll")]
        private static extern int GetSystemMetrics(int nIndex);
        
        private const int SM_CXSCREEN = 0;  // 屏幕宽度
        private const int SM_CYSCREEN = 1;  // 屏幕高度
        
        // 录屏状态
        private bool _isRecording = false;
        private bool _isPaused = false;
        private DateTime _recordStartTime;
        private TimeSpan _pausedDuration = TimeSpan.Zero;
        private DateTime _pauseStartTime;
        private DispatcherTimer? _recordTimer;
        
        // 录屏服务（稍后实现）
        private ScreenRecorder? _recorder;
        
        // 保存路径
        private string _savePath = "";
        
        public ScreenCaptureWidgetWindow()
        {
            InitializeComponent();
            
            // 初始化保存路径
            _savePath = Path.Combine(
                Environment.GetFolderPath(Environment.SpecialFolder.MyPictures),
                "FlutterTools"
            );
            Directory.CreateDirectory(_savePath);
            
            Logger.Info($"截图录屏小部件初始化完成，保存路径: {_savePath}");
        }
        
        #region 截图功能
        
        /// <summary>
        /// 全屏截图
        /// </summary>
        private void OnFullScreenShot(object sender, RoutedEventArgs e)
        {
            try
            {
                UpdateStatus("正在截取全屏...");

                // 获取屏幕尺寸
                var screenBounds = GetScreenBounds();

                // 截图
                using var bitmap = CaptureScreen(screenBounds);

                // 将 Bitmap 转换为字节数组
                byte[] imageBytes;
                using (var ms = new MemoryStream())
                {
                    bitmap.Save(ms, ImageFormat.Png);
                    imageBytes = ms.ToArray();
                }

                // 打开截图编辑器（与区域截图保持一致）
                OpenScreenshotEditor(imageBytes);

                UpdateStatus("全屏截图完成");
            }
            catch (Exception ex)
            {
                Logger.Error($"全屏截图失败: {ex.Message}");
                UpdateStatus($"截图失败: {ex.Message}");
            }
        }
        
        /// <summary>
        /// 区域截图 - 使用 ScreenCaptureTool.exe
        /// </summary>
        private void OnRegionScreenShot(object sender, RoutedEventArgs e)
        {
            try
            {
                UpdateStatus("请选择截图区域...");

                // 调用 ScreenCaptureTool.exe 进行拖拽截图
                var toolPath = FindScreenCaptureTool();
                if (toolPath == null)
                {
                    UpdateStatus("截图工具未找到");
                    Logger.Error("ScreenCaptureTool.exe 未找到");
                    return;
                }

                // 执行截图工具
                var process = System.Diagnostics.Process.Start(new System.Diagnostics.ProcessStartInfo
                {
                    FileName = toolPath,
                    Arguments = "--mode=drag --base64",
                    UseShellExecute = false,
                    CreateNoWindow = true,
                    RedirectStandardOutput = true,
                    RedirectStandardError = true
                });

                if (process == null)
                {
                    UpdateStatus("启动截图工具失败");
                    return;
                }

                // 等待截图完成
                var output = process.StandardOutput.ReadToEnd();
                process.WaitForExit();

                if (process.ExitCode != 0)
                {
                    var error = process.StandardError.ReadToEnd();
                    Logger.Error($"截图失败: {error}");
                    UpdateStatus("截图失败");
                    return;
                }

                if (string.IsNullOrWhiteSpace(output))
                {
                    UpdateStatus("用户取消截图");
                    return;
                }

                // 解码 Base64 图片
                var imageBytes = Convert.FromBase64String(output.Trim());
                
                // 打开截图编辑器
                OpenScreenshotEditor(imageBytes);

                UpdateStatus("区域截图完成");
            }
            catch (Exception ex)
            {
                Logger.Error($"区域截图失败: {ex.Message}");
                UpdateStatus($"截图失败: {ex.Message}");
            }
        }
        
        /// <summary>
        /// 查找 ScreenCaptureTool.exe
        /// </summary>
        private string? FindScreenCaptureTool()
        {
            var baseDir = AppDomain.CurrentDomain.BaseDirectory;
            var projectRoot = Environment.GetEnvironmentVariable("PROJECT_ROOT");
            var hasProjectRoot = !string.IsNullOrWhiteSpace(projectRoot);

            var possiblePaths = new List<string>
            {
                // 发布目录
                System.IO.Path.Combine(baseDir, "ScreenCaptureTool.exe"),
                System.IO.Path.Combine(baseDir, "tools", "ScreenCaptureTool.exe"),
            };

            if (hasProjectRoot)
            {
                possiblePaths.Add(System.IO.Path.Combine(projectRoot!, "flutter_tools", "tools", "ScreenCaptureTool.exe"));
            }

            foreach (var path in possiblePaths)
            {
                var fullPath = System.IO.Path.GetFullPath(path);
                if (System.IO.File.Exists(fullPath))
                {
                    return fullPath;
                }
            }
            
            return null;
        }
        
        /// <summary>
        /// 保存图片字节数组
        /// </summary>
        private void SaveImageBytes(byte[] imageBytes)
        {
            var dialog = new Microsoft.Win32.SaveFileDialog
            {
                Filter = "PNG 图片|*.png|JPEG 图片|*.jpg|位图|*.bmp",
                DefaultExt = ".png",
                FileName = $"截图_{DateTime.Now:yyyyMMdd_HHmmss}"
            };

            if (dialog.ShowDialog() == true)
            {
                try
                {
                    System.IO.File.WriteAllBytes(dialog.FileName, imageBytes);
                    UpdateStatus($"已保存至: {dialog.FileName}");
                    Logger.Info($"截图已保存: {dialog.FileName}");
                }
                catch (Exception ex)
                {
                    Logger.Error($"保存图片失败: {ex.Message}");
                    UpdateStatus($"保存失败: {ex.Message}");
                }
            }
            else
            {
                UpdateStatus("已取消保存");
            }
        }
        
        /// <summary>
        /// 打开截图编辑器
        /// </summary>
        private void OpenScreenshotEditor(byte[] imageBytes)
        {
            try
            {
                var editor = new ScreenshotEditorWindow(imageBytes);
                var result = editor.ShowDialog();
                
                if (result == true && editor.EditedImageBytes != null)
                {
                    // 编辑器中已保存，通知 Flutter（可选）
                    // 这里编辑器窗口内部已经处理了保存逻辑
                    UpdateStatus("截图已编辑并保存");
                }
                else
                {
                    // 用户取消或未保存
                    UpdateStatus("截图已取消");
                }
            }
            catch (Exception ex)
            {
                Logger.Error($"打开截图编辑器失败: {ex.Message}");
                UpdateStatus($"编辑器打开失败: {ex.Message}");
            }
        }
        
        /// <summary>
        /// 获取屏幕边界
        /// </summary>
        private System.Drawing.Rectangle GetScreenBounds()
        {
            // 使用 Win32 API 获取实际屏幕像素尺寸
            int width = GetSystemMetrics(SM_CXSCREEN);
            int height = GetSystemMetrics(SM_CYSCREEN);
            return new System.Drawing.Rectangle(0, 0, width, height);
        }
        
        /// <summary>
        /// 截取屏幕
        /// </summary>
        private Bitmap CaptureScreen(System.Drawing.Rectangle bounds)
        {
            var bitmap = new Bitmap(bounds.Width, bounds.Height, System.Drawing.Imaging.PixelFormat.Format32bppArgb);
            using var graphics = Graphics.FromImage(bitmap);
            graphics.CopyFromScreen(bounds.X, bounds.Y, 0, 0, bounds.Size, System.Drawing.CopyPixelOperation.SourceCopy);
            return bitmap;
        }
        
        /// <summary>
        /// 裁剪位图
        /// </summary>
        private Bitmap CropBitmap(Bitmap source, Rectangle cropArea)
        {
            var cropped = new Bitmap(cropArea.Width, cropArea.Height);
            using var graphics = Graphics.FromImage(cropped);
            graphics.DrawImage(source, 
                new Rectangle(0, 0, cropArea.Width, cropArea.Height),
                cropArea, 
                GraphicsUnit.Pixel);
            return cropped;
        }
        
        /// <summary>
        /// 保存图片（让用户选择保存位置）
        /// </summary>
        private void SaveImage(Bitmap bitmap)
        {
            var dialog = new Microsoft.Win32.SaveFileDialog
            {
                Filter = "PNG 图片|*.png|JPEG 图片|*.jpg|位图|*.bmp",
                DefaultExt = ".png",
                FileName = $"截图_{DateTime.Now:yyyyMMdd_HHmmss}"
            };

            if (dialog.ShowDialog() == true)
            {
                try
                {
                    var ext = System.IO.Path.GetExtension(dialog.FileName).ToLower();
                    var format = ext switch
                    {
                        ".jpg" or ".jpeg" => ImageFormat.Jpeg,
                        ".bmp" => ImageFormat.Bmp,
                        _ => ImageFormat.Png
                    };
                    bitmap.Save(dialog.FileName, format);
                    UpdateStatus($"已保存至: {dialog.FileName}");
                    Logger.Info($"截图已保存: {dialog.FileName}");
                }
                catch (Exception ex)
                {
                    Logger.Error($"保存图片失败: {ex.Message}");
                    UpdateStatus($"保存失败: {ex.Message}");
                }
            }
            else
            {
                UpdateStatus("已取消保存");
            }
        }

        #endregion
        
        #region 录屏功能
        
        /// <summary>
        /// 开始录制
        /// </summary>
        private void OnStartRecord(object sender, RoutedEventArgs e)
        {
            try
            {
                if (_isRecording)
                {
                    Logger.Warning("已经在录制中");
                    return;
                }
                
                // 使用临时文件录制
                var tempPath = Path.Combine(Path.GetTempPath(), $"录屏_{DateTime.Now:yyyyMMdd_HHmmss}.mp4");
                
                // 初始化录屏器
                _recorder = new ScreenRecorder(tempPath);
                _recorder.Start();
                
                // 更新状态
                _isRecording = true;
                _isPaused = false;
                _recordStartTime = DateTime.Now;
                _pausedDuration = TimeSpan.Zero;
                
                // 启动计时器
                StartRecordTimer();
                
                // 更新UI
                StartRecordBtn.IsEnabled = false;
                PauseRecordBtn.IsEnabled = true;
                StopRecordBtn.IsEnabled = true;
                RecordTimeText.Visibility = Visibility.Visible;
                
                UpdateStatus("正在录制...");
                Logger.Info($"开始录制到临时文件: {tempPath}");
            }
            catch (Exception ex)
            {
                Logger.Error($"开始录制失败: {ex.Message}");
                UpdateStatus($"录制失败: {ex.Message}");
                ResetRecordState();
            }
        }
        
        /// <summary>
        /// 暂停/继续录制
        /// </summary>
        private void OnPauseRecord(object sender, RoutedEventArgs e)
        {
            try
            {
                if (!_isRecording || _recorder == null) return;
                
                if (_isPaused)
                {
                    // 继续录制
                    _recorder.Resume();
                    _pausedDuration += DateTime.Now - _pauseStartTime;
                    _isPaused = false;
                    PauseRecordBtn.Content = "暂停";
                    UpdateStatus("正在录制...");
                    Logger.Info("继续录制");
                }
                else
                {
                    // 暂停录制
                    _recorder.Pause();
                    _pauseStartTime = DateTime.Now;
                    _isPaused = true;
                    PauseRecordBtn.Content = "继续";
                    UpdateStatus("已暂停");
                    Logger.Info("暂停录制");
                }
            }
            catch (Exception ex)
            {
                Logger.Error($"暂停/继续录制失败: {ex.Message}");
                UpdateStatus($"操作失败: {ex.Message}");
            }
        }
        
        /// <summary>
        /// 停止录制
        /// </summary>
        private void OnStopRecord(object sender, RoutedEventArgs e)
        {
            try
            {
                if (!_isRecording || _recorder == null) return;
                
                var tempFilePath = _recorder.OutputPath;
                
                // 停止录制
                _recorder.Stop();
                _recorder.Dispose();
                _recorder = null;
                
                // 停止计时器
                StopRecordTimer();
                
                UpdateStatus("录制完成，请选择保存位置");
                Logger.Info($"录制完成，临时文件: {tempFilePath}");
                
                // 让用户选择保存位置
                var saveDialog = new Microsoft.Win32.SaveFileDialog
                {
                    Title = "保存录屏文件",
                    Filter = "MP4 视频文件 (*.mp4)|*.mp4",
                    FileName = $"录屏_{DateTime.Now:yyyyMMdd_HHmmss}.mp4",
                    DefaultExt = ".mp4"
                };
                
                if (saveDialog.ShowDialog() == true)
                {
                    try
                    {
                        // 如果目标文件已存在，先删除
                        if (File.Exists(saveDialog.FileName))
                        {
                            File.Delete(saveDialog.FileName);
                        }
                        
                        // 移动临时文件到用户选择的位置
                        File.Move(tempFilePath, saveDialog.FileName);
                        
                        UpdateStatus("录制已保存");
                        Logger.Info($"录屏文件已保存至: {saveDialog.FileName}");
                        
                        // 显示保存成功提示
                        MessageBox.Show($"录屏已保存至:\n{saveDialog.FileName}", "保存成功", MessageBoxButton.OK, MessageBoxImage.Information);
                    }
                    catch (Exception moveEx)
                    {
                        Logger.Error($"移动文件失败: {moveEx.Message}");
                        MessageBox.Show($"保存失败: {moveEx.Message}\n临时文件位于: {tempFilePath}", "错误", MessageBoxButton.OK, MessageBoxImage.Error);
                    }
                }
                else
                {
                    // 用户取消保存，询问是否保留临时文件
                    var result = MessageBox.Show(
                        $"录屏文件未保存。\n临时文件位于:\n{tempFilePath}\n\n是否保留临时文件？",
                        "取消保存",
                        MessageBoxButton.YesNo,
                        MessageBoxImage.Question);
                    
                    if (result == MessageBoxResult.No)
                    {
                        try
                        {
                            File.Delete(tempFilePath);
                            Logger.Info("已删除临时录屏文件");
                        }
                        catch (Exception delEx)
                        {
                            Logger.Error($"删除临时文件失败: {delEx.Message}");
                        }
                    }
                    else
                    {
                        Logger.Info($"临时录屏文件保留在: {tempFilePath}");
                    }
                }
                
                // 重置状态
                ResetRecordState();
            }
            catch (Exception ex)
            {
                Logger.Error($"停止录制失败: {ex.Message}");
                UpdateStatus($"停止失败: {ex.Message}");
                ResetRecordState();
            }
        }
        
        /// <summary>
        /// 启动录制计时器
        /// </summary>
        private void StartRecordTimer()
        {
            _recordTimer = new DispatcherTimer
            {
                Interval = TimeSpan.FromMilliseconds(100)
            };
            _recordTimer.Tick += OnRecordTimerTick;
            _recordTimer.Start();
        }
        
        /// <summary>
        /// 停止录制计时器
        /// </summary>
        private void StopRecordTimer()
        {
            _recordTimer?.Stop();
            _recordTimer = null;
        }
        
        /// <summary>
        /// 录制计时器回调
        /// </summary>
        private void OnRecordTimerTick(object? sender, EventArgs e)
        {
            if (!_isRecording) return;
            
            var elapsed = DateTime.Now - _recordStartTime - _pausedDuration;
            if (_isPaused)
            {
                elapsed -= DateTime.Now - _pauseStartTime;
            }
            
            RecordTimeText.Text = elapsed.ToString(@"hh\:mm\:ss");
        }
        
        /// <summary>
        /// 重置录制状态
        /// </summary>
        private void ResetRecordState()
        {
            _isRecording = false;
            _isPaused = false;
            
            StartRecordBtn.IsEnabled = true;
            PauseRecordBtn.IsEnabled = false;
            PauseRecordBtn.Content = "暂停";
            StopRecordBtn.IsEnabled = false;
            RecordTimeText.Visibility = Visibility.Collapsed;
            RecordTimeText.Text = "00:00:00";
        }
        
        #endregion
        
        #region 辅助方法
        
        /// <summary>
        /// 更新状态文本
        /// </summary>
        private void UpdateStatus(string status)
        {
            StatusText.Text = status;
        }
        
        protected override void OnOpacityChanged(double opacity)
        {
            var color = BackgroundBrush.Color;
            BackgroundBrush.Color = System.Windows.Media.Color.FromArgb(
                (byte)(opacity * 255 * 0.69),
                color.R, color.G, color.B);
        }
        
        public override void UpdateConfig(Dictionary<string, object> config)
        {
            // 可以添加配置项，如保存路径、视频质量等
            if (config.TryGetValue("savePath", out var savePath))
            {
                _savePath = savePath.ToString() ?? _savePath;
                Directory.CreateDirectory(_savePath);
            }
        }
        
        public override Dictionary<string, object> GetConfig()
        {
            return new Dictionary<string, object>
            {
                ["savePath"] = _savePath
            };
        }
        
        protected override void OnClosed(EventArgs e)
        {
            // 清理资源
            if (_isRecording && _recorder != null)
            {
                try
                {
                    _recorder.Stop();
                    _recorder.Dispose();
                }
                catch { }
            }
            
            StopRecordTimer();
            base.OnClosed(e);
        }
        
        #endregion
    }
}
