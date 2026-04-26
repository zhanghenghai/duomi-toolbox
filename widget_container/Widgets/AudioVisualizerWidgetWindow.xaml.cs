using System;
using System.Collections.Generic;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Media;
using System.Windows.Shapes;
using System.Windows.Threading;
using NAudio.Wave;
using NAudio.Dsp;

namespace WidgetContainer.Widgets
{
    /// <summary>
    /// 音效可视化皮肤配置
    /// </summary>
    public class VisualizerSkin
    {
        public string Name { get; set; } = "";
        public System.Windows.Media.Color ColorLow { get; set; }
        public System.Windows.Media.Color ColorMid { get; set; }
        public System.Windows.Media.Color ColorHigh { get; set; }
        public bool UseGradient { get; set; } = true;  // 是否使用渐变
        public bool UseGlow { get; set; } = false;     // 是否使用发光效果
        public double BarRadius { get; set; } = 2;     // 柱状图圆角
        public double BarGap { get; set; } = 3;        // 柱状图间距
    }

    /// <summary>
    /// 音效可视化小部件
    /// </summary>
    public partial class AudioVisualizerWidgetWindow : WidgetWindow
    {
        public override string WidgetType => "audio_visualizer";
        
        private readonly DispatcherTimer _renderTimer;
        private WasapiLoopbackCapture? _capture;
        private readonly float[] _fftBuffer = new float[1024];
        private readonly float[] _spectrumData = new float[64];
        private readonly float[] _smoothedData = new float[64];
        private readonly Complex[] _fftComplex = new Complex[1024];
        
        // 皮肤索引
        private int _skinIndex = 1; // 默认粉紫简约
        
        // 渲染元素
        private readonly List<System.Windows.Shapes.Rectangle> _bars = new();
        
        // 皮肤配置列表
        private readonly List<VisualizerSkin> _skins = new()
        {
            // 0: 霓虹彩虹 - 彩虹渐变效果
            new VisualizerSkin
            {
                Name = "霓虹彩虹",
                ColorLow = Color.FromRgb(0, 255, 255),    // 青色
                ColorMid = Color.FromRgb(255, 0, 255),    // 品红
                ColorHigh = Color.FromRgb(255, 255, 0),   // 黄色
                UseGradient = true,
                UseGlow = true,
                BarRadius = 3,
                BarGap = 4
            },
            // 1: 粉紫简约 - 柔和的粉紫色调
            new VisualizerSkin
            {
                Name = "粉紫简约",
                ColorLow = Color.FromRgb(255, 182, 193),  // 浅粉色
                ColorMid = Color.FromRgb(221, 160, 221),  // 梅红色
                ColorHigh = Color.FromRgb(186, 85, 211),  // 中紫色
                UseGradient = true,
                UseGlow = false,
                BarRadius = 4,
                BarGap = 3
            },
            // 2: 海洋蓝绿 - 清新的蓝绿色调
            new VisualizerSkin
            {
                Name = "海洋蓝绿",
                ColorLow = Color.FromRgb(0, 191, 255),    // 深天蓝
                ColorMid = Color.FromRgb(0, 255, 200),    // 青绿色
                ColorHigh = Color.FromRgb(127, 255, 212), // 碧绿色
                UseGradient = true,
                UseGlow = true,
                BarRadius = 2,
                BarGap = 3
            },
            // 3: 火焰红橙 - 热情的红橙色调
            new VisualizerSkin
            {
                Name = "火焰红橙",
                ColorLow = Color.FromRgb(255, 69, 0),     // 橙红色
                ColorMid = Color.FromRgb(255, 140, 0),    // 深橙色
                ColorHigh = Color.FromRgb(255, 215, 0),   // 金色
                UseGradient = true,
                UseGlow = true,
                BarRadius = 2,
                BarGap = 3
            },
            // 4: 单色极简 - 纯白色简约风格
            new VisualizerSkin
            {
                Name = "单色极简",
                ColorLow = Color.FromRgb(200, 200, 200),  // 浅灰
                ColorMid = Color.FromRgb(230, 230, 230),  // 更浅灰
                ColorHigh = Color.FromRgb(255, 255, 255), // 白色
                UseGradient = false,
                UseGlow = false,
                BarRadius = 1,
                BarGap = 2
            },
            // 5: 蓝色柱状 - 经典蓝色
            new VisualizerSkin
            {
                Name = "蓝色柱状",
                ColorLow = Color.FromRgb(30, 144, 255),   // 道奇蓝
                ColorMid = Color.FromRgb(65, 105, 225),   // 皇家蓝
                ColorHigh = Color.FromRgb(138, 43, 226),  // 蓝紫色
                UseGradient = true,
                UseGlow = false,
                BarRadius = 3,
                BarGap = 3
            },
            // 6: 红色柱状 - 热烈红色
            new VisualizerSkin
            {
                Name = "红色柱状",
                ColorLow = Color.FromRgb(220, 20, 60),    // 猩红色
                ColorMid = Color.FromRgb(255, 99, 71),    // 番茄色
                ColorHigh = Color.FromRgb(255, 182, 193), // 浅粉色
                UseGradient = true,
                UseGlow = false,
                BarRadius = 3,
                BarGap = 3
            }
        };

        public AudioVisualizerWidgetWindow()
        {
            InitializeComponent();
            
            // 60fps 渲染定时器
            _renderTimer = new DispatcherTimer
            {
                Interval = TimeSpan.FromMilliseconds(16.67)
            };
            _renderTimer.Tick += OnRenderTick;
            
            Loaded += OnWindowLoaded;
            SizeChanged += OnSizeChanged;
        }
        
        private void OnWindowLoaded(object sender, RoutedEventArgs e)
        {
            InitializeVisualElements();
            StartAudioCapture();
            _renderTimer.Start();
        }
        
        private void OnSizeChanged(object sender, SizeChangedEventArgs e)
        {
            InitializeVisualElements();
        }
        
        /// <summary>
        /// 获取当前皮肤配置
        /// </summary>
        private VisualizerSkin CurrentSkin => _skins[Math.Clamp(_skinIndex, 0, _skins.Count - 1)];
        
        /// <summary>
        /// 初始化可视化元素
        /// </summary>
        private void InitializeVisualElements()
        {
            VisualizerCanvas.Children.Clear();
            _bars.Clear();
            
            var width = VisualizerCanvas.ActualWidth;
            var height = VisualizerCanvas.ActualHeight;
            
            if (width <= 0 || height <= 0) return;
            
            var skin = CurrentSkin;
            
            // 根据皮肤调整柱状图数量和样式
            int barCount = 48; // 增加柱状图数量，更细腻
            double barGap = skin.BarGap;
            double barWidth = (width - (barCount - 1) * barGap) / barCount;
            
            for (int i = 0; i < barCount; i++)
            {
                var bar = new Rectangle
                {
                    Width = Math.Max(2, barWidth),
                    Height = 4,
                    Fill = new SolidColorBrush(skin.ColorLow),
                    RadiusX = skin.BarRadius,
                    RadiusY = skin.BarRadius
                };
                Canvas.SetLeft(bar, i * (barWidth + barGap));
                Canvas.SetBottom(bar, 0);
                _bars.Add(bar);
                VisualizerCanvas.Children.Add(bar);
            }
            
            Logger.Debug($"音效可视化初始化: 皮肤={skin.Name}, 柱数={barCount}");
        }
        
        /// <summary>
        /// 启动音频捕获
        /// </summary>
        private void StartAudioCapture()
        {
            try
            {
                _capture = new WasapiLoopbackCapture();
                _capture.DataAvailable += OnAudioDataAvailable;
                _capture.StartRecording();
                Logger.Info("音频捕获已启动");
            }
            catch (Exception ex)
            {
                Logger.Error($"启动音频捕获失败: {ex.Message}");
            }
        }
        
        /// <summary>
        /// 音频数据回调
        /// </summary>
        private void OnAudioDataAvailable(object? sender, WaveInEventArgs e)
        {
            if (e.BytesRecorded == 0) return;
            
            // 将字节数据转换为浮点数
            int sampleCount = Math.Min(e.BytesRecorded / 4, _fftBuffer.Length);
            for (int i = 0; i < sampleCount; i++)
            {
                _fftBuffer[i] = BitConverter.ToSingle(e.Buffer, i * 4);
            }
            
            // 执行 FFT
            for (int i = 0; i < _fftComplex.Length; i++)
            {
                _fftComplex[i].X = i < sampleCount ? _fftBuffer[i] : 0;
                _fftComplex[i].Y = 0;
            }
            
            FastFourierTransform.FFT(true, 10, _fftComplex);
            
            // 计算频谱数据 - 让所有柱状图都能大幅度响应
            // 计算整体音量
            float totalEnergy = 0;
            for (int i = 2; i < 256; i++)
            {
                totalEnergy += (float)Math.Sqrt(
                    _fftComplex[i].X * _fftComplex[i].X +
                    _fftComplex[i].Y * _fftComplex[i].Y);
            }
            totalEnergy = totalEnergy / 254 * 100; // 归一化并放大
            totalEnergy = (float)Math.Pow(totalEnergy, 0.5f); // 压缩动态范围
            totalEnergy = Math.Min(totalEnergy, 1.0f);
            
            // 为每个柱状图分配数据，加入整体音量的影响
            for (int i = 0; i < _spectrumData.Length; i++)
            {
                // 基础频谱值
                double t = (double)i / (_spectrumData.Length - 1);
                int fftIndex = 2 + (int)(t * 200);
                fftIndex = Math.Clamp(fftIndex, 2, 250);
                
                float magnitude = (float)Math.Sqrt(
                    _fftComplex[fftIndex].X * _fftComplex[fftIndex].X +
                    _fftComplex[fftIndex].Y * _fftComplex[fftIndex].Y);
                
                // 放大并压缩
                float value = magnitude * 80;
                value = (float)Math.Pow(value, 0.5f);
                value = Math.Min(value, 1.0f);
                
                // 混合整体音量，让所有柱状图都跟随节奏
                // 70% 整体音量 + 30% 独立频谱，这样所有柱状图都会一起动
                _spectrumData[i] = totalEnergy * 0.7f + value * 0.3f;
            }
        }

        /// <summary>
        /// 渲染回调
        /// </summary>
        private void OnRenderTick(object? sender, EventArgs e)
        {
            // 平滑处理 - 增加平滑度，让动画更有节奏感
            // 上升快，下降慢，产生更好的视觉效果
            for (int i = 0; i < _smoothedData.Length; i++)
            {
                if (_spectrumData[i] > _smoothedData[i])
                {
                    // 上升时稍快
                    _smoothedData[i] = _smoothedData[i] * 0.6f + _spectrumData[i] * 0.4f;
                }
                else
                {
                    // 下降时更慢，产生拖尾效果
                    _smoothedData[i] = _smoothedData[i] * 0.85f + _spectrumData[i] * 0.15f;
                }
            }
            
            var height = VisualizerCanvas.ActualHeight;
            if (height <= 0) return;
            
            RenderBars(height);
        }
        
        /// <summary>
        /// 渲染柱状图
        /// </summary>
        private void RenderBars(double height)
        {
            var skin = CurrentSkin;
            int dataStep = Math.Max(1, _smoothedData.Length / _bars.Count);
            
            for (int i = 0; i < _bars.Count; i++)
            {
                // 获取对应的频谱数据
                int dataIndex = Math.Min(i * dataStep, _smoothedData.Length - 1);
                float value = _smoothedData[dataIndex];
                
                // 计算柱状图高度 - 降低高度系数，让柱状图不要太高
                double barHeight = Math.Max(4, value * height * 0.5);
                _bars[i].Height = barHeight;
                Canvas.SetBottom(_bars[i], 0);
                
                // 根据皮肤设置颜色
                Color color;
                if (skin.UseGradient)
                {
                    // 使用渐变颜色
                    color = InterpolateColor(value, skin);
                }
                else
                {
                    // 单色模式，根据位置使用不同亮度
                    float positionFactor = (float)i / _bars.Count;
                    color = InterpolateColor(positionFactor * 0.3f + value * 0.7f, skin);
                }
                
                // 应用颜色
                if (skin.UseGlow)
                {
                    // 发光效果：使用渐变画刷
                    var gradientBrush = new LinearGradientBrush
                    {
                        StartPoint = new Point(0.5, 1),
                        EndPoint = new Point(0.5, 0)
                    };
                    gradientBrush.GradientStops.Add(new GradientStop(color, 0));
                    gradientBrush.GradientStops.Add(new GradientStop(
                        Color.FromArgb(200, color.R, color.G, color.B), 0.5));
                    gradientBrush.GradientStops.Add(new GradientStop(
                        Color.FromArgb(100, 255, 255, 255), 1));
                    _bars[i].Fill = gradientBrush;
                }
                else
                {
                    _bars[i].Fill = new SolidColorBrush(color);
                }
            }
        }
        
        /// <summary>
        /// 颜色插值
        /// </summary>
        private System.Windows.Media.Color InterpolateColor(float value, VisualizerSkin skin)
        {
            value = Math.Clamp(value, 0, 1);
            
            if (value < 0.5f)
            {
                float t = value * 2;
                return Color.FromRgb(
                    (byte)(skin.ColorLow.R + (skin.ColorMid.R - skin.ColorLow.R) * t),
                    (byte)(skin.ColorLow.G + (skin.ColorMid.G - skin.ColorLow.G) * t),
                    (byte)(skin.ColorLow.B + (skin.ColorMid.B - skin.ColorLow.B) * t));
            }
            else
            {
                float t = (value - 0.5f) * 2;
                return Color.FromRgb(
                    (byte)(skin.ColorMid.R + (skin.ColorHigh.R - skin.ColorMid.R) * t),
                    (byte)(skin.ColorMid.G + (skin.ColorHigh.G - skin.ColorMid.G) * t),
                    (byte)(skin.ColorMid.B + (skin.ColorHigh.B - skin.ColorMid.B) * t));
            }
        }
        
        protected override void OnOpacityChanged(double opacity)
        {
            // 透明背景，不需要处理透明度
        }
        
        public override void UpdateConfig(Dictionary<string, object> config)
        {
            // 处理皮肤索引
            if (config.TryGetValue("skinIndex", out var skinIndex))
            {
                int newSkinIndex = Convert.ToInt32(skinIndex);
                if (newSkinIndex != _skinIndex)
                {
                    _skinIndex = Math.Clamp(newSkinIndex, 0, _skins.Count - 1);
                    Logger.Info($"音效可视化皮肤切换: {CurrentSkin.Name} (索引={_skinIndex})");
                    InitializeVisualElements();
                }
            }
        }
        
        public override Dictionary<string, object> GetConfig()
        {
            return new Dictionary<string, object>
            {
                ["skinIndex"] = _skinIndex
            };
        }
        
        protected override void OnClosed(EventArgs e)
        {
            _renderTimer.Stop();
            
            if (_capture != null)
            {
                _capture.StopRecording();
                _capture.Dispose();
            }
            
            base.OnClosed(e);
        }
    }
}
