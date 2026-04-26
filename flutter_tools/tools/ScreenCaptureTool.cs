using System;
using System.Drawing;
using System.Drawing.Imaging;
using System.IO;
using System.Runtime.InteropServices;
using System.Threading;
using System.Windows.Forms;

namespace ScreenCaptureTool
{
    /// <summary>
    /// 截图模式枚举
    /// </summary>
    enum CaptureMode
    {
        Fullscreen,  // 全屏截图
        Drag,        // 拖拽区域截图
        Region       // 指定区域截图
    }

    /// <summary>
    /// 截图选项配置类
    /// </summary>
    class CaptureOptions
    {
        public CaptureMode Mode { get; set; }
        public int Delay { get; set; }
        public Rectangle Region { get; set; }
        public string OutputPath { get; set; }
        public bool UseBase64 { get; set; }

        public CaptureOptions()
        {
            Mode = CaptureMode.Fullscreen;
            Delay = 0;
            Region = Rectangle.Empty;
            OutputPath = null;
            UseBase64 = true;
        }
    }

    /// <summary>
    /// 程序入口类
    /// </summary>
    class Program
    {
        // 设置进程 DPI 感知，确保正确捕获高 DPI 屏幕
        [DllImport("user32.dll")]
        static extern bool SetProcessDPIAware();

        [STAThread]
        static int Main(string[] args)
        {
            try
            {
                // 设置 DPI 感知
                SetProcessDPIAware();

                // 解析命令行参数
                var options = CommandLineParser.Parse(args);

                // 执行截图
                var capturer = new ScreenCapturer();
                var bitmap = capturer.Capture(options);

                // 输出结果
                OutputHandler.Output(bitmap, options);

                // 清理资源
                bitmap.Dispose();

                return 0;
            }
            catch (Exception ex)
            {
                ErrorHandler.Handle(ex);
                return ErrorHandler.GetErrorCode(ex);
            }
        }
    }

    /// <summary>
    /// 命令行参数解析器
    /// </summary>
    class CommandLineParser
    {
        public static CaptureOptions Parse(string[] args)
        {
            var options = new CaptureOptions();

            // 如果没有参数或请求帮助，显示帮助信息
            if (args.Length == 0 || Array.Exists(args, arg => arg == "--help" || arg == "-h"))
            {
                ShowHelp();
                Environment.Exit(0);
            }

            foreach (var arg in args)
            {
                if (arg.StartsWith("--mode="))
                {
                    var mode = arg.Substring("--mode=".Length).ToLower();
                    switch (mode)
                    {
                        case "fullscreen":
                            options.Mode = CaptureMode.Fullscreen;
                            break;
                        case "drag":
                            options.Mode = CaptureMode.Drag;
                            break;
                        case "region":
                            options.Mode = CaptureMode.Region;
                            break;
                        default:
                            throw new ArgumentException(string.Format("无效的截图模式: {0}", mode));
                    }
                }
                else if (arg.StartsWith("--delay="))
                {
                    var delayStr = arg.Substring("--delay=".Length);
                    int delay;
                    if (!int.TryParse(delayStr, out delay))
                    {
                        throw new ArgumentException(string.Format("无效的延时值: {0}", delayStr));
                    }
                    if (delay < 1 || delay > 10)
                    {
                        throw new ArgumentException(string.Format("延时值必须在 1-10 秒之间: {0}", delay));
                    }
                    options.Delay = delay;
                }
                else if (arg.StartsWith("--x="))
                {
                    var xStr = arg.Substring("--x=".Length);
                    int x;
                    if (!int.TryParse(xStr, out x))
                    {
                        throw new ArgumentException(string.Format("无效的 X 坐标: {0}", xStr));
                    }
                    options.Region = new Rectangle(x, options.Region.Y, options.Region.Width, options.Region.Height);
                }
                else if (arg.StartsWith("--y="))
                {
                    var yStr = arg.Substring("--y=".Length);
                    int y;
                    if (!int.TryParse(yStr, out y))
                    {
                        throw new ArgumentException(string.Format("无效的 Y 坐标: {0}", yStr));
                    }
                    options.Region = new Rectangle(options.Region.X, y, options.Region.Width, options.Region.Height);
                }
                else if (arg.StartsWith("--width="))
                {
                    var widthStr = arg.Substring("--width=".Length);
                    int width;
                    if (!int.TryParse(widthStr, out width))
                    {
                        throw new ArgumentException(string.Format("无效的宽度: {0}", widthStr));
                    }
                    options.Region = new Rectangle(options.Region.X, options.Region.Y, width, options.Region.Height);
                }
                else if (arg.StartsWith("--height="))
                {
                    var heightStr = arg.Substring("--height=".Length);
                    int height;
                    if (!int.TryParse(heightStr, out height))
                    {
                        throw new ArgumentException(string.Format("无效的高度: {0}", heightStr));
                    }
                    options.Region = new Rectangle(options.Region.X, options.Region.Y, options.Region.Width, height);
                }
                else if (arg.StartsWith("--output="))
                {
                    options.OutputPath = arg.Substring("--output=".Length);
                }
                else if (arg == "--base64")
                {
                    options.UseBase64 = true;
                }
                else
                {
                    throw new ArgumentException(string.Format("未知的参数: {0}", arg));
                }
            }

            // 验证区域截图参数
            if (options.Mode == CaptureMode.Region)
            {
                if (options.Region.Width < 1 || options.Region.Height < 1)
                {
                    throw new ArgumentException("区域截图的宽度和高度必须大于 0");
                }
            }

            return options;
        }

        private static void ShowHelp()
        {
            Console.WriteLine("ScreenCaptureTool - 屏幕截图工具");
            Console.WriteLine();
            Console.WriteLine("用法: ScreenCaptureTool.exe [选项]");
            Console.WriteLine();
            Console.WriteLine("选项:");
            Console.WriteLine("  --mode=<模式>          截图模式：fullscreen | drag | region");
            Console.WriteLine("  --delay=<秒数>         延时截图（1-10秒）");
            Console.WriteLine("  --x=<X坐标>           区域截图 X 坐标");
            Console.WriteLine("  --y=<Y坐标>           区域截图 Y 坐标");
            Console.WriteLine("  --width=<宽度>        区域截图宽度");
            Console.WriteLine("  --height=<高度>       区域截图高度");
            Console.WriteLine("  --output=<路径>       保存到文件路径");
            Console.WriteLine("  --base64              输出 Base64 编码到标准输出");
            Console.WriteLine("  --help, -h            显示此帮助信息");
            Console.WriteLine();
            Console.WriteLine("退出码:");
            Console.WriteLine("  0  - 成功");
            Console.WriteLine("  1  - 权限错误");
            Console.WriteLine("  2  - 文件错误");
            Console.WriteLine("  3  - 参数错误");
            Console.WriteLine("  99 - 未知错误");
            Console.WriteLine();
            Console.WriteLine("示例:");
            Console.WriteLine("  ScreenCaptureTool.exe --mode=fullscreen --base64");
            Console.WriteLine("  ScreenCaptureTool.exe --mode=drag --output=screenshot.png");
            Console.WriteLine("  ScreenCaptureTool.exe --mode=region --x=100 --y=100 --width=800 --height=600 --base64");
            Console.WriteLine("  ScreenCaptureTool.exe --mode=fullscreen --delay=3 --output=screenshot.png");
        }
    }

    /// <summary>
    /// 截图引擎
    /// </summary>
    class ScreenCapturer
    {
        public Bitmap Capture(CaptureOptions options)
        {
            // 延时处理
            if (options.Delay > 0)
            {
                Thread.Sleep(options.Delay * 1000);
            }

            // 根据模式执行截图
            switch (options.Mode)
            {
                case CaptureMode.Fullscreen:
                    return CaptureFullscreen();
                case CaptureMode.Drag:
                    return CaptureDrag();
                case CaptureMode.Region:
                    return CaptureRegion(options.Region);
                default:
                    throw new ArgumentException("无效的截图模式");
            }
        }

        private Bitmap CaptureFullscreen()
        {
            // 获取主屏幕边界
            var bounds = Screen.PrimaryScreen.Bounds;
            
            // 创建位图
            var bitmap = new Bitmap(bounds.Width, bounds.Height, PixelFormat.Format32bppArgb);
            
            // 使用 Graphics 捕获屏幕
            using (var graphics = Graphics.FromImage(bitmap))
            {
                graphics.CopyFromScreen(
                    bounds.Location,
                    Point.Empty,
                    bounds.Size,
                    CopyPixelOperation.SourceCopy
                );
            }
            
            return bitmap;
        }

        private Bitmap CaptureDrag()
        {
            // 显示拖拽遮罩窗口
            Rectangle selectedRegion;
            using (var overlayForm = new DragOverlayForm())
            {
                var result = overlayForm.ShowDialog();
                if (result != DialogResult.OK)
                {
                    throw new OperationCanceledException("用户取消了截图操作");
                }
                selectedRegion = overlayForm.SelectedRegion;
            }

            // 捕获选中区域
            return CaptureRegion(selectedRegion);
        }

        private Bitmap CaptureRegion(Rectangle region)
        {
            // 验证区域参数
            if (region.Width < 1 || region.Height < 1)
            {
                throw new ArgumentException("区域宽度和高度必须大于 0");
            }

            // 获取屏幕边界
            var screenBounds = Screen.PrimaryScreen.Bounds;

            // 裁剪到屏幕有效范围
            var clippedRegion = Rectangle.Intersect(region, screenBounds);
            if (clippedRegion.IsEmpty)
            {
                throw new ArgumentException("指定区域完全超出屏幕范围");
            }

            // 创建位图
            var bitmap = new Bitmap(clippedRegion.Width, clippedRegion.Height, PixelFormat.Format32bppArgb);

            // 使用 Graphics 捕获区域
            using (var graphics = Graphics.FromImage(bitmap))
            {
                graphics.CopyFromScreen(
                    clippedRegion.Location,
                    Point.Empty,
                    clippedRegion.Size,
                    CopyPixelOperation.SourceCopy
                );
            }

            return bitmap;
        }
    }

    /// <summary>
    /// 拖拽遮罩窗口
    /// </summary>
    class DragOverlayForm : Form
    {
        private Point startPoint;
        private Point endPoint;
        private bool isDragging;
        private Bitmap backgroundImage;
        private bool isReady = false;

        public Rectangle SelectedRegion { get; private set; }

        public DragOverlayForm()
        {
            // 先截取背景（在窗口显示之前）
            CaptureBackground();
            
            // 窗口设置
            this.FormBorderStyle = FormBorderStyle.None;
            this.StartPosition = FormStartPosition.Manual;
            this.Location = Screen.PrimaryScreen.Bounds.Location;
            this.Size = Screen.PrimaryScreen.Bounds.Size;
            this.TopMost = true;
            this.Cursor = Cursors.Cross;
            this.DoubleBuffered = true;
            this.ShowInTaskbar = false;
            
            // 使用背景图片作为窗口背景，避免黑色闪烁
            this.BackgroundImage = backgroundImage;
            this.BackgroundImageLayout = ImageLayout.None;

            // 事件绑定
            this.MouseDown += OnMouseDown;
            this.MouseMove += OnMouseMove;
            this.MouseUp += OnMouseUp;
            this.KeyDown += OnKeyDown;
            this.Paint += OnPaint;
            this.Load += OnLoad;
        }

        private void OnLoad(object sender, EventArgs e)
        {
            // 窗口加载完成后标记为就绪
            isReady = true;
            this.Invalidate();
        }

        private void CaptureBackground()
        {
            var bounds = Screen.PrimaryScreen.Bounds;
            backgroundImage = new Bitmap(bounds.Width, bounds.Height);
            using (var graphics = Graphics.FromImage(backgroundImage))
            {
                graphics.CopyFromScreen(bounds.Location, Point.Empty, bounds.Size);
            }
        }

        private void OnMouseDown(object sender, MouseEventArgs e)
        {
            if (e.Button == MouseButtons.Left)
            {
                startPoint = e.Location;
                endPoint = e.Location;
                isDragging = true;
            }
        }

        private void OnMouseMove(object sender, MouseEventArgs e)
        {
            if (isDragging)
            {
                // 计算需要重绘的区域（旧区域 + 新区域）
                var oldRect = GetRectangle(startPoint, endPoint);
                endPoint = e.Location;
                var newRect = GetRectangle(startPoint, endPoint);
                
                // 只重绘变化的区域，提高性能
                var invalidRect = Rectangle.Union(oldRect, newRect);
                invalidRect.Inflate(50, 50); // 扩大一点确保边框和文字也被重绘
                this.Invalidate(invalidRect);
            }
        }

        private void OnMouseUp(object sender, MouseEventArgs e)
        {
            if (e.Button == MouseButtons.Left && isDragging)
            {
                isDragging = false;
                endPoint = e.Location;
                SelectedRegion = GetRectangle(startPoint, endPoint);
                
                // 确保选择区域有效
                if (SelectedRegion.Width > 0 && SelectedRegion.Height > 0)
                {
                    this.DialogResult = DialogResult.OK;
                    this.Close();
                }
            }
        }

        private void OnKeyDown(object sender, KeyEventArgs e)
        {
            if (e.KeyCode == Keys.Escape)
            {
                this.DialogResult = DialogResult.Cancel;
                this.Close();
            }
        }

        private void OnPaint(object sender, PaintEventArgs e)
        {
            if (!isReady) return;
            
            // 只绘制需要更新的区域，提高性能
            var clipRect = e.ClipRectangle;
            
            // 绘制半透明遮罩层
            using (var overlayBrush = new SolidBrush(Color.FromArgb(77, 0, 0, 0)))  // 30% 透明黑色
            {
                e.Graphics.FillRectangle(overlayBrush, clipRect);
            }
            
            if (isDragging)
            {
                // 获取选择区域
                var rect = GetRectangle(startPoint, endPoint);
                
                // 在选择区域显示原始背景（清除遮罩效果）
                if (rect.Width > 0 && rect.Height > 0)
                {
                    e.Graphics.DrawImage(backgroundImage, rect, rect, GraphicsUnit.Pixel);
                }
                
                // 绘制选择矩形边框
                using (var pen = new Pen(Color.Red, 2))
                {
                    e.Graphics.DrawRectangle(pen, rect);
                }

                // 绘制尺寸信息
                var sizeText = string.Format("{0} x {1}", rect.Width, rect.Height);
                using (var brush = new SolidBrush(Color.White))
                using (var font = new Font("Arial", 12, FontStyle.Bold))
                {
                    var textSize = e.Graphics.MeasureString(sizeText, font);
                    var textPos = new PointF(
                        rect.Right - textSize.Width - 5,
                        rect.Bottom + 5
                    );
                    
                    // 确保文字在屏幕内
                    if (textPos.Y + textSize.Height > this.Height)
                    {
                        textPos.Y = rect.Bottom - textSize.Height - 5;
                    }
                    
                    e.Graphics.DrawString(sizeText, font, brush, textPos);
                }
            }
        }

        private Rectangle GetRectangle(Point p1, Point p2)
        {
            return new Rectangle(
                Math.Min(p1.X, p2.X),
                Math.Min(p1.Y, p2.Y),
                Math.Abs(p1.X - p2.X),
                Math.Abs(p1.Y - p2.Y)
            );
        }

        protected override void Dispose(bool disposing)
        {
            if (disposing && backgroundImage != null)
            {
                backgroundImage.Dispose();
            }
            base.Dispose(disposing);
        }
    }

    /// <summary>
    /// 输出处理器
    /// </summary>
    class OutputHandler
    {
        public static void Output(Bitmap bitmap, CaptureOptions options)
        {
            // 保存到文件
            if (!string.IsNullOrEmpty(options.OutputPath))
            {
                try
                {
                    bitmap.Save(options.OutputPath, ImageFormat.Png);
                }
                catch (Exception ex)
                {
                    throw new IOException(string.Format("保存文件失败: {0}", ex.Message), ex);
                }
            }

            // 输出 Base64
            if (options.UseBase64)
            {
                using (var ms = new MemoryStream())
                {
                    bitmap.Save(ms, ImageFormat.Png);
                    var base64 = Convert.ToBase64String(ms.ToArray());
                    Console.WriteLine(base64);
                }
            }
        }
    }

    /// <summary>
    /// 错误处理器
    /// </summary>
    class ErrorHandler
    {
        public static int GetErrorCode(Exception ex)
        {
            if (ex is UnauthorizedAccessException)
                return 1;
            if (ex is IOException)
                return 2;
            if (ex is ArgumentException)
                return 3;
            if (ex is OperationCanceledException)
                return 0; // 用户取消不算错误
            return 99;
        }

        public static void Handle(Exception ex)
        {
            var errorCode = GetErrorCode(ex);
            
            // 用户取消不输出错误
            if (ex is OperationCanceledException)
            {
                return;
            }

            Console.Error.WriteLine(string.Format("错误码: {0}", errorCode));
            Console.Error.WriteLine(string.Format("错误信息: {0}", ex.Message));

            // 未知错误输出详细堆栈
            if (errorCode == 99)
            {
                Console.Error.WriteLine(string.Format("堆栈跟踪: {0}", ex.StackTrace));
            }
        }
    }
}
