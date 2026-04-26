using System;
using System.Collections.Generic;
using System.IO;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Media;
using System.Windows.Threading;

namespace WidgetContainer.Widgets
{
    /// <summary>
    /// 便签小部件
    /// </summary>
    public partial class StickyNoteWidgetWindow : WidgetWindow
    {
        public override string WidgetType => "sticky_note";
        
        private readonly DispatcherTimer _saveTimer;
        private readonly string _notesDir;
        private string _noteId = "";
        private string _backgroundColor = "#FFF59D"; // 默认黄色
        private bool _isDirty = false;
        
        // 预设颜色
        private static readonly Dictionary<string, string> ColorPresets = new()
        {
            ["yellow"] = "#FFF59D",
            ["green"] = "#C5E1A5",
            ["blue"] = "#90CAF9",
            ["pink"] = "#F48FB1",
            ["purple"] = "#CE93D8",
            ["orange"] = "#FFCC80"
        };
        
        public StickyNoteWidgetWindow()
        {
            InitializeComponent();
            
            // 便签保存目录
            var appData = Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData);
            _notesDir = Path.Combine(appData, "FlutterTools", "notes");
            Directory.CreateDirectory(_notesDir);
            
            // 延迟保存定时器（防抖）
            _saveTimer = new DispatcherTimer
            {
                Interval = TimeSpan.FromSeconds(2)
            };
            _saveTimer.Tick += OnSaveTimerTick;
        }
        
        /// <summary>
        /// 文本变化时标记为脏数据
        /// </summary>
        private void OnTextChanged(object sender, TextChangedEventArgs e)
        {
            _isDirty = true;
            _saveTimer.Stop();
            _saveTimer.Start();
        }
        
        /// <summary>
        /// 延迟保存
        /// </summary>
        private void OnSaveTimerTick(object? sender, EventArgs e)
        {
            _saveTimer.Stop();
            if (_isDirty)
            {
                SaveNote();
                _isDirty = false;
            }
        }
        
        /// <summary>
        /// 保存便签内容
        /// </summary>
        private void SaveNote()
        {
            try
            {
                if (string.IsNullOrEmpty(_noteId))
                {
                    _noteId = WidgetId;
                }
                
                var filePath = Path.Combine(_notesDir, $"{_noteId}.txt");
                File.WriteAllText(filePath, NoteTextBox.Text);
                Logger.Debug($"便签已保存: {_noteId}");
            }
            catch (Exception ex)
            {
                Logger.Error($"保存便签失败: {ex.Message}");
            }
        }
        
        /// <summary>
        /// 加载便签内容
        /// </summary>
        private void LoadNote()
        {
            try
            {
                if (string.IsNullOrEmpty(_noteId))
                {
                    _noteId = WidgetId;
                }
                
                var filePath = Path.Combine(_notesDir, $"{_noteId}.txt");
                if (File.Exists(filePath))
                {
                    NoteTextBox.Text = File.ReadAllText(filePath);
                    _isDirty = false;
                }
            }
            catch (Exception ex)
            {
                Logger.Error($"加载便签失败: {ex.Message}");
            }
        }
        
        /// <summary>
        /// 更新背景颜色
        /// </summary>
        private void UpdateBackgroundColor()
        {
            try
            {
                var color = (Color)ColorConverter.ConvertFromString(_backgroundColor);
                ContentBorder.Background = new SolidColorBrush(Color.FromArgb(
                    (byte)(WidgetOpacity * 255 * 0.88),
                    color.R, color.G, color.B));
            }
            catch
            {
                // 使用默认颜色
                ContentBorder.Background = new SolidColorBrush(Color.FromArgb(
                    (byte)(WidgetOpacity * 255 * 0.88), 255, 245, 157));
            }
        }
        
        protected override void OnOpacityChanged(double opacity)
        {
            UpdateBackgroundColor();
        }
        
        public override void UpdateConfig(Dictionary<string, object> config)
        {
            if (config.TryGetValue("noteId", out var noteId))
            {
                _noteId = noteId?.ToString() ?? WidgetId;
            }
            
            if (config.TryGetValue("backgroundColor", out var bgColor))
            {
                var colorStr = bgColor?.ToString() ?? "yellow";
                _backgroundColor = ColorPresets.TryGetValue(colorStr, out var preset) 
                    ? preset 
                    : colorStr;
                UpdateBackgroundColor();
            }
            
            if (config.TryGetValue("content", out var content))
            {
                NoteTextBox.Text = content?.ToString() ?? "";
                _isDirty = false;
            }
            else
            {
                // 从文件加载
                LoadNote();
            }
        }
        
        public override Dictionary<string, object> GetConfig()
        {
            return new Dictionary<string, object>
            {
                ["noteId"] = _noteId,
                ["backgroundColor"] = _backgroundColor,
                ["content"] = NoteTextBox.Text
            };
        }
        
        protected override void OnClosed(EventArgs e)
        {
            // 关闭前保存
            if (_isDirty)
            {
                SaveNote();
            }
            _saveTimer.Stop();
            base.OnClosed(e);
        }
    }
}
