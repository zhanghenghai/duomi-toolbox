using System;
using System.Drawing;
using System.Drawing.Imaging;
using System.Runtime.InteropServices;
using System.Threading;
using SharpDX;
using SharpDX.Direct3D11;
using SharpDX.DXGI;
using SharpDX.MediaFoundation;
using Device = SharpDX.Direct3D11.Device;
using MapFlags = SharpDX.Direct3D11.MapFlags;

namespace WidgetContainer.Services
{
    /// <summary>
    /// 屏幕录制器 - 使用 Desktop Duplication API 和 MediaFoundation 录制 MP4 视频
    /// 支持 Windows 8 及以上系统，硬件加速，高性能
    /// </summary>
    public class ScreenRecorder : IDisposable
    {
        // Win32 API - 获取真实屏幕像素尺寸（不受 DPI 缩放影响）
        [DllImport("user32.dll")]
        private static extern int GetSystemMetrics(int nIndex);
        
        private const int SM_CXSCREEN = 0;  // 屏幕宽度
        private const int SM_CYSCREEN = 1;  // 屏幕高度
        
        private readonly string _outputPath;
        private readonly int _frameRate = 30;
        private readonly int _bitRate = 5000000; // 5 Mbps
        private readonly int _screenWidth;
        private readonly int _screenHeight;
        
        public string OutputPath => _outputPath;
        
        private SinkWriter? _sinkWriter;
        private int _videoStreamIndex;
        private long _frameDuration;
        
        private Thread? _recordThread;
        private bool _isRecording = false;
        private bool _isPaused = false;
        private CancellationTokenSource? _cancellationTokenSource;
        
        // Desktop Duplication API 相关
        private Device? _device;
        private OutputDuplication? _outputDuplication;
        private Texture2D? _stagingTexture;
        
        // 实际录制时间跟踪（用于准确的时间戳）
        private DateTime _recordStartTime;
        private TimeSpan _totalPausedDuration = TimeSpan.Zero;
        private DateTime _pauseStartTime;
        
        public ScreenRecorder(string outputPath, int frameRate = 30, int bitRate = 5000000)
        {
            _outputPath = outputPath;
            _frameRate = frameRate;
            _bitRate = bitRate;
            
            // 使用 Win32 API 获取真实屏幕像素尺寸
            _screenWidth = GetSystemMetrics(SM_CXSCREEN);
            _screenHeight = GetSystemMetrics(SM_CYSCREEN);
            
            // 计算帧时长（100纳秒单位）
            _frameDuration = 10000000L / _frameRate;
            
            // 初始化 MediaFoundation
            MediaManager.Startup();
            
            // 初始化 Desktop Duplication API
            InitializeDesktopDuplication();
            
            Logger.Info($"ScreenRecorder 初始化: 屏幕尺寸 {_screenWidth}x{_screenHeight}, 帧率 {frameRate}, 比特率 {bitRate}");
        }
        
        /// <summary>
        /// 初始化 Desktop Duplication API
        /// </summary>
        private void InitializeDesktopDuplication()
        {
            try
            {
                // 创建 D3D11 设备
                _device = new Device(SharpDX.Direct3D.DriverType.Hardware, DeviceCreationFlags.BgraSupport);
                
                // 获取 DXGI 输出（显示器）
                using var adapter = _device.QueryInterface<SharpDX.DXGI.Device>().Adapter;
                var output = adapter.GetOutput(0);
                var output1 = output.QueryInterface<Output1>();
                
                // 创建 Desktop Duplication
                _outputDuplication = output1.DuplicateOutput(_device);
                
                // 创建 Staging Texture 用于 CPU 读取
                var textureDesc = new Texture2DDescription
                {
                    Width = _screenWidth,
                    Height = _screenHeight,
                    MipLevels = 1,
                    ArraySize = 1,
                    Format = Format.B8G8R8A8_UNorm,
                    SampleDescription = new SampleDescription(1, 0),
                    Usage = ResourceUsage.Staging,
                    BindFlags = BindFlags.None,
                    CpuAccessFlags = CpuAccessFlags.Read,
                    OptionFlags = ResourceOptionFlags.None
                };
                _stagingTexture = new Texture2D(_device, textureDesc);
                
                output1.Dispose();
                output.Dispose();
                
                Logger.Info("Desktop Duplication API 初始化成功");
            }
            catch (Exception ex)
            {
                Logger.Error($"Desktop Duplication API 初始化失败: {ex.Message}");
                throw;
            }
        }
        
        /// <summary>
        /// 开始录制
        /// </summary>
        public void Start()
        {
            if (_isRecording)
            {
                Logger.Warning("录制已在进行中");
                return;
            }
            
            try
            {
                // 初始化 SinkWriter
                InitializeSinkWriter();
                
                // 启动录制线程
                _isRecording = true;
                _isPaused = false;
                _recordStartTime = DateTime.Now;
                _totalPausedDuration = TimeSpan.Zero;
                _cancellationTokenSource = new CancellationTokenSource();
                
                _recordThread = new Thread(RecordingLoop)
                {
                    IsBackground = true,
                    Priority = ThreadPriority.AboveNormal
                };
                _recordThread.Start();
                
                Logger.Info($"开始录制屏幕: {_outputPath}, 分辨率: {_screenWidth}x{_screenHeight}, 帧率: {_frameRate}");
            }
            catch (Exception ex)
            {
                Logger.Error($"启动录制失败: {ex.Message}");
                Cleanup();
                throw;
            }
        }
        
        /// <summary>
        /// 初始化 SinkWriter
        /// </summary>
        private void InitializeSinkWriter()
        {
            // 创建 SinkWriter 的属性
            using var attributes = new MediaAttributes(1);
            attributes.Set(SinkWriterAttributeKeys.ReadwriteEnableHardwareTransforms.Guid, true);
            
            _sinkWriter = MediaFactory.CreateSinkWriterFromURL(_outputPath, null, attributes);
            
            // 配置输出媒体类型（MP4 容器，H.264 编码）
            using var outputMediaType = new MediaType();
            outputMediaType.Set(MediaTypeAttributeKeys.MajorType.Guid, MediaTypeGuids.Video);
            outputMediaType.Set(MediaTypeAttributeKeys.Subtype.Guid, VideoFormatGuids.H264);
            outputMediaType.Set(MediaTypeAttributeKeys.AvgBitrate.Guid, _bitRate);
            outputMediaType.Set(MediaTypeAttributeKeys.InterlaceMode.Guid, (int)VideoInterlaceMode.Progressive);
            outputMediaType.Set(MediaTypeAttributeKeys.FrameSize.Guid, ((long)_screenWidth << 32) | (uint)_screenHeight);
            outputMediaType.Set(MediaTypeAttributeKeys.FrameRate.Guid, ((long)_frameRate << 32) | 1);
            outputMediaType.Set(MediaTypeAttributeKeys.PixelAspectRatio.Guid, (1L << 32) | 1);
            
            // 配置输入媒体类型（BGRA32）
            using var inputMediaType = new MediaType();
            inputMediaType.Set(MediaTypeAttributeKeys.MajorType.Guid, MediaTypeGuids.Video);
            inputMediaType.Set(MediaTypeAttributeKeys.Subtype.Guid, VideoFormatGuids.Argb32);
            inputMediaType.Set(MediaTypeAttributeKeys.InterlaceMode.Guid, (int)VideoInterlaceMode.Progressive);
            inputMediaType.Set(MediaTypeAttributeKeys.FrameSize.Guid, ((long)_screenWidth << 32) | (uint)_screenHeight);
            inputMediaType.Set(MediaTypeAttributeKeys.FrameRate.Guid, ((long)_frameRate << 32) | 1);
            inputMediaType.Set(MediaTypeAttributeKeys.PixelAspectRatio.Guid, (1L << 32) | 1);
            
            // 添加视频流
            _sinkWriter.AddStream(outputMediaType, out _videoStreamIndex);
            _sinkWriter.SetInputMediaType(_videoStreamIndex, inputMediaType, null);
            
            // 开始写入
            _sinkWriter.BeginWriting();
        }
        
        /// <summary>
        /// 暂停录制
        /// </summary>
        public void Pause()
        {
            if (!_isRecording || _isPaused)
            {
                Logger.Warning("无法暂停：未在录制或已暂停");
                return;
            }
            
            _isPaused = true;
            _pauseStartTime = DateTime.Now;
            Logger.Info("录制已暂停");
        }
        
        /// <summary>
        /// 继续录制
        /// </summary>
        public void Resume()
        {
            if (!_isRecording || !_isPaused)
            {
                Logger.Warning("无法继续：未在录制或未暂停");
                return;
            }
            
            _totalPausedDuration += DateTime.Now - _pauseStartTime;
            _isPaused = false;
            Logger.Info("录制已继续");
        }
        
        /// <summary>
        /// 停止录制
        /// </summary>
        public void Stop()
        {
            if (!_isRecording)
            {
                Logger.Warning("未在录制中");
                return;
            }
            
            try
            {
                _isRecording = false;
                _cancellationTokenSource?.Cancel();
                
                // 等待录制线程结束
                _recordThread?.Join(TimeSpan.FromSeconds(5));
                
                // 完成写入并关闭文件
                if (_sinkWriter != null)
                {
                    Logger.Info("正在完成视频文件写入...");
                    _sinkWriter.Finalize();
                }
                
                Cleanup();
                
                Logger.Info($"录制已停止，文件保存至: {_outputPath}");
            }
            catch (Exception ex)
            {
                Logger.Error($"停止录制失败: {ex.Message}");
                throw;
            }
        }
        
        /// <summary>
        /// 录制循环 - 使用 Desktop Duplication API
        /// </summary>
        private void RecordingLoop()
        {
            var frameInterval = TimeSpan.FromMilliseconds(1000.0 / _frameRate);
            var nextFrameTime = DateTime.Now;
            
            try
            {
                while (_isRecording && !(_cancellationTokenSource?.Token.IsCancellationRequested ?? true))
                {
                    // 如果暂停，跳过帧捕获
                    if (_isPaused)
                    {
                        Thread.Sleep(100);
                        nextFrameTime = DateTime.Now;
                        continue;
                    }
                    
                    try
                    {
                        // 使用 Desktop Duplication API 捕获帧
                        if (CaptureFrame(out var frameData, out var stride))
                        {
                            // 计算实际录制时间（减去暂停时间）
                            var actualRecordTime = DateTime.Now - _recordStartTime - _totalPausedDuration;
                            if (_isPaused)
                            {
                                actualRecordTime -= DateTime.Now - _pauseStartTime;
                            }
                            
                            // 写入帧
                            WriteFrame(frameData, stride, actualRecordTime);
                        }
                    }
                    catch (SharpDXException ex) when (ex.ResultCode.Code == SharpDX.DXGI.ResultCode.WaitTimeout.Result.Code)
                    {
                        // 超时是正常的，继续下一帧
                    }
                    catch (SharpDXException ex) when (ex.ResultCode.Code == SharpDX.DXGI.ResultCode.AccessLost.Result.Code)
                    {
                        // 访问丢失，重新初始化
                        Logger.Warning("Desktop Duplication 访问丢失，尝试重新初始化");
                        ReinitializeDesktopDuplication();
                    }
                    
                    // 控制帧率
                    nextFrameTime += frameInterval;
                    var delay = nextFrameTime - DateTime.Now;
                    if (delay > TimeSpan.Zero)
                    {
                        Thread.Sleep(delay);
                    }
                    else
                    {
                        // 如果处理太慢，重置时间
                        nextFrameTime = DateTime.Now;
                    }
                }
            }
            catch (Exception ex)
            {
                Logger.Error($"录制循环异常: {ex.Message}");
            }
        }
        
        /// <summary>
        /// 使用 Desktop Duplication API 捕获帧
        /// </summary>
        private bool CaptureFrame(out IntPtr frameData, out int stride)
        {
            frameData = IntPtr.Zero;
            stride = 0;
            
            if (_outputDuplication == null || _device == null || _stagingTexture == null)
                return false;
            
            SharpDX.DXGI.Resource? screenResource = null;
            OutputDuplicateFrameInformation frameInfo;
            
            try
            {
                // 获取下一帧（使用正确的方法名）
                var result = _outputDuplication.TryAcquireNextFrame(100, out frameInfo, out screenResource);
                
                if (result.Failure || screenResource == null)
                    return false;
                
                // 转换为 Texture2D
                using var screenTexture = screenResource.QueryInterface<Texture2D>();
                
                // 复制到 Staging Texture
                _device.ImmediateContext.CopyResource(screenTexture, _stagingTexture);
                
                // 映射 Staging Texture 以读取数据
                var dataBox = _device.ImmediateContext.MapSubresource(_stagingTexture, 0, MapMode.Read, MapFlags.None);
                frameData = dataBox.DataPointer;
                stride = dataBox.RowPitch;
                
                return true;
            }
            finally
            {
                screenResource?.Dispose();
            }
        }
        
        /// <summary>
        /// 写入帧到视频
        /// </summary>
        private void WriteFrame(IntPtr frameData, int stride, TimeSpan timestamp)
        {
            if (_sinkWriter == null || frameData == IntPtr.Zero) return;
            
            try
            {
                // 计算缓冲区大小
                var bufferSize = stride * _screenHeight;
                
                // 创建 MediaBuffer
                using var buffer = MediaFactory.CreateMemoryBuffer(bufferSize);
                buffer.CurrentLength = bufferSize;
                
                // 复制数据到 MediaBuffer
                var bufferPtr = buffer.Lock(out var maxLength, out var currentLength);
                try
                {
                    // 直接复制数据（Desktop Duplication 已经是正确的方向）
                    CopyMemory(bufferPtr, frameData, bufferSize);
                }
                finally
                {
                    buffer.Unlock();
                    
                    // 释放 Desktop Duplication 的帧
                    if (_outputDuplication != null && _device != null && _stagingTexture != null)
                    {
                        _device.ImmediateContext.UnmapSubresource(_stagingTexture, 0);
                        _outputDuplication.ReleaseFrame();
                    }
                }
                
                // 创建 Sample
                using var sample = MediaFactory.CreateSample();
                sample.AddBuffer(buffer);
                
                // 设置时间戳（使用实际录制时间）
                var timestampIn100Ns = (long)(timestamp.TotalSeconds * 10000000);
                sample.SampleTime = timestampIn100Ns;
                sample.SampleDuration = _frameDuration;
                
                // 写入 Sample
                _sinkWriter.WriteSample(_videoStreamIndex, sample);
            }
            catch (Exception ex)
            {
                Logger.Error($"写入帧失败: {ex.Message}");
            }
        }
        
        [DllImport("kernel32.dll", EntryPoint = "RtlMoveMemory", SetLastError = false)]
        private static extern void CopyMemory(IntPtr dest, IntPtr src, int count);
        
        /// <summary>
        /// 重新初始化 Desktop Duplication
        /// </summary>
        private void ReinitializeDesktopDuplication()
        {
            try
            {
                _outputDuplication?.Dispose();
                _stagingTexture?.Dispose();
                _device?.Dispose();
                
                InitializeDesktopDuplication();
            }
            catch (Exception ex)
            {
                Logger.Error($"重新初始化 Desktop Duplication 失败: {ex.Message}");
            }
        }
        
        /// <summary>
        /// 清理资源
        /// </summary>
        private void Cleanup()
        {
            try
            {
                if (_sinkWriter != null)
                {
                    _sinkWriter.Dispose();
                    _sinkWriter = null;
                }
                
                _cancellationTokenSource?.Dispose();
                _cancellationTokenSource = null;
            }
            catch (Exception ex)
            {
                Logger.Error($"清理资源失败: {ex.Message}");
            }
        }
        
        public void Dispose()
        {
            if (_isRecording)
            {
                Stop();
            }
            
            Cleanup();
            
            // 清理 Desktop Duplication 资源
            _outputDuplication?.Dispose();
            _stagingTexture?.Dispose();
            _device?.Dispose();
            
            MediaManager.Shutdown();
            GC.SuppressFinalize(this);
        }
    }
}
