using System;
using System.Drawing;
using System.Drawing.Imaging;
using System.IO;
using System.Runtime.InteropServices;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Input;
using System.Windows.Media.Imaging;
using WidgetContainer.Services;

namespace WidgetContainer.Widgets
{
    /// <summary>
    /// 区域选择窗口 - 用于截图时选择区域
    /// </summary>
    public partial class RegionSelectorWindow : Window
    {
        // Win32 API
        [DllImport("user32.dll")]
        private static extern int GetSystemMetrics(int nIndex);
        
        private const int SM_CXSCREEN = 0;  // 屏幕宽度
        private const int SM_CYSCREEN = 1;  // 屏幕高度
        
        private readonly Bitmap _screenBitmap;
        private System.Windows.Point _startPoint;
        private System.Windows.Point _currentPoint;
        private bool _isSelecting = false;
        private readonly double _scaleX;
        private readonly double _scaleY;
        
        public Rectangle SelectedRegion { get; private set; } = Rectangle.Empty;
        
        public RegionSelectorWindow(Bitmap screenBitmap)
        {
            InitializeComponent();
            
            _screenBitmap = screenBitmap;
            
            // 直接使用截图的像素尺寸作为窗口尺寸
            int screenWidth = screenBitmap.Width;
            int screenHeight = screenBitmap.Height;
            
            // 无需缩放，因为窗口尺寸直接匹配截图像素尺寸
            _scaleX = 1.0;
            _scaleY = 1.0;
            
            // 设置窗口为截图尺寸
            Width = screenWidth;
            Height = screenHeight;
            Left = 0;
            Top = 0;
            
            // 设置背景为截图
            SetScreenBackground();
            
            // 聚焦窗口以接收键盘事件
            Loaded += (s, e) => Focus();
        }
        
        /// <summary>
        /// 设置屏幕截图作为背景
        /// </summary>
        private void SetScreenBackground()
        {
            try
            {
                // 将 Bitmap 转换为 BitmapSource
                using var memory = new MemoryStream();
                _screenBitmap.Save(memory, ImageFormat.Png);
                memory.Position = 0;
                
                var bitmapImage = new BitmapImage();
                bitmapImage.BeginInit();
                bitmapImage.StreamSource = memory;
                bitmapImage.CacheOption = BitmapCacheOption.OnLoad;
                bitmapImage.EndInit();
                bitmapImage.Freeze();
                
                // 设置为窗口背景
                var brush = new System.Windows.Media.ImageBrush(bitmapImage)
                {
                    Stretch = System.Windows.Media.Stretch.Fill
                };
                Background = brush;
            }
            catch (Exception ex)
            {
                Logger.Error($"设置屏幕背景失败: {ex.Message}");
            }
        }
        
        /// <summary>
        /// 鼠标按下 - 开始选择
        /// </summary>
        private void OnMouseLeftButtonDown(object sender, MouseButtonEventArgs e)
        {
            _startPoint = e.GetPosition(this);
            _currentPoint = _startPoint;
            _isSelecting = true;
            
            SelectionRectangle.Visibility = Visibility.Visible;
            InfoBorder.Visibility = Visibility.Visible;
            HintText.Visibility = Visibility.Collapsed;
            
            UpdateSelection();
        }
        
        /// <summary>
        /// 鼠标移动 - 更新选择区域
        /// </summary>
        private void OnMouseMove(object sender, System.Windows.Input.MouseEventArgs e)
        {
            if (!_isSelecting) return;
            
            _currentPoint = e.GetPosition(this);
            UpdateSelection();
        }
        
        /// <summary>
        /// 鼠标释放 - 完成选择
        /// </summary>
        private void OnMouseLeftButtonUp(object sender, MouseButtonEventArgs e)
        {
            if (!_isSelecting) return;
            
            _isSelecting = false;
            _currentPoint = e.GetPosition(this);
            
            // 计算选中区域（转换为实际像素坐标）
            var x = Math.Min(_startPoint.X, _currentPoint.X);
            var y = Math.Min(_startPoint.Y, _currentPoint.Y);
            var width = Math.Abs(_currentPoint.X - _startPoint.X);
            var height = Math.Abs(_currentPoint.Y - _startPoint.Y);
            
            // 至少要有 10x10 的区域才算有效
            if (width >= 10 && height >= 10)
            {
                SelectedRegion = new Rectangle(
                    (int)(x * _scaleX), 
                    (int)(y * _scaleY),
                    (int)(width * _scaleX), 
                    (int)(height * _scaleY)
                );
                
                DialogResult = true;
                Close();
            }
            else
            {
                // 区域太小，重置
                ResetSelection();
            }
        }
        
        /// <summary>
        /// 键盘事件
        /// </summary>
        private void OnKeyDown(object sender, System.Windows.Input.KeyEventArgs e)
        {
            if (e.Key == Key.Escape)
            {
                // 取消选择
                DialogResult = false;
                Close();
            }
            else if (e.Key == Key.Enter && SelectionRectangle.Visibility == Visibility.Visible)
            {
                // 确认当前选择（转换为实际像素坐标）
                var x = System.Windows.Controls.Canvas.GetLeft(SelectionRectangle);
                var y = System.Windows.Controls.Canvas.GetTop(SelectionRectangle);
                var width = SelectionRectangle.Width;
                var height = SelectionRectangle.Height;
                
                if (width >= 10 && height >= 10)
                {
                    SelectedRegion = new Rectangle(
                        (int)(x * _scaleX), 
                        (int)(y * _scaleY),
                        (int)(width * _scaleX), 
                        (int)(height * _scaleY)
                    );
                    
                    DialogResult = true;
                    Close();
                }
            }
        }
        
        /// <summary>
        /// 更新选择区域显示
        /// </summary>
        private void UpdateSelection()
        {
            var x = Math.Min(_startPoint.X, _currentPoint.X);
            var y = Math.Min(_startPoint.Y, _currentPoint.Y);
            var width = Math.Abs(_currentPoint.X - _startPoint.X);
            var height = Math.Abs(_currentPoint.Y - _startPoint.Y);
            
            // 更新选择框
            System.Windows.Controls.Canvas.SetLeft(SelectionRectangle, x);
            System.Windows.Controls.Canvas.SetTop(SelectionRectangle, y);
            SelectionRectangle.Width = width;
            SelectionRectangle.Height = height;
            
            // 更新尺寸信息
            InfoText.Text = $"{(int)width} × {(int)height}";
            
            // 信息框位置（在选择框右下角）
            var infoX = x + width + 10;
            var infoY = y + height + 10;
            
            // 确保信息框不超出屏幕
            if (infoX + InfoBorder.ActualWidth > ActualWidth)
            {
                infoX = x + width - InfoBorder.ActualWidth;
            }
            if (infoY + InfoBorder.ActualHeight > ActualHeight)
            {
                infoY = y + height - InfoBorder.ActualHeight - 10;
            }
            
            System.Windows.Controls.Canvas.SetLeft(InfoBorder, infoX);
            System.Windows.Controls.Canvas.SetTop(InfoBorder, infoY);
        }
        
        /// <summary>
        /// 重置选择
        /// </summary>
        private void ResetSelection()
        {
            _isSelecting = false;
            SelectionRectangle.Visibility = Visibility.Collapsed;
            InfoBorder.Visibility = Visibility.Collapsed;
            HintText.Visibility = Visibility.Visible;
        }
    }
}
