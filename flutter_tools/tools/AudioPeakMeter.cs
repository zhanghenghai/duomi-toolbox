// AudioPeakMeter.cs - Windows 系统音频峰值检测工具
// 编译命令: csc /target:exe /out:AudioPeakMeter.exe AudioPeakMeter.cs
using System;
using System.Runtime.InteropServices;
using System.Threading;

class AudioPeakMeter
{
    // COM 接口定义
    [ComImport, Guid("BCDE0395-E52F-467C-8E3D-C4579291692E")]
    class MMDeviceEnumerator { }

    [ComImport, Guid("A95664D2-9614-4F35-A746-DE8DB63617E6"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    interface IMMDeviceEnumerator
    {
        int NotImpl1();
        int GetDefaultAudioEndpoint(EDataFlow dataFlow, ERole role, out IMMDevice ppDevice);
    }

    [ComImport, Guid("D666063F-1587-4E43-81F1-B948E807363F"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    interface IMMDevice
    {
        int Activate(ref Guid iid, int dwClsCtx, IntPtr pActivationParams, [MarshalAs(UnmanagedType.IUnknown)] out object ppInterface);
    }

    [ComImport, Guid("C02216F6-8C67-4B5B-9D00-D008E73E0064"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    interface IAudioMeterInformation
    {
        int GetPeakValue(out float pfPeak);
    }

    enum EDataFlow { eRender = 0, eCapture = 1, eAll = 2 }
    enum ERole { eConsole = 0, eMultimedia = 1, eCommunications = 2 }

    static void Main(string[] args)
    {
        bool continuous = args.Length > 0 && args[0] == "-c";
        
        try
        {
            var enumerator = (IMMDeviceEnumerator)(new MMDeviceEnumerator());
            IMMDevice device;
            enumerator.GetDefaultAudioEndpoint(EDataFlow.eRender, ERole.eMultimedia, out device);
            
            Guid iid = typeof(IAudioMeterInformation).GUID;
            object obj;
            device.Activate(ref iid, 1, IntPtr.Zero, out obj);
            var meter = (IAudioMeterInformation)obj;

            if (continuous)
            {
                // 持续输出模式
                while (true)
                {
                    float peak;
                    meter.GetPeakValue(out peak);
                    Console.WriteLine(peak.ToString("F4"));
                    Thread.Sleep(50);
                }
            }
            else
            {
                // 单次输出模式
                float peak;
                meter.GetPeakValue(out peak);
                Console.WriteLine(peak.ToString("F4"));
            }
        }
        catch (Exception ex)
        {
            Console.WriteLine("0");
            if (args.Length > 0 && args[0] == "-v")
            {
                Console.Error.WriteLine("Error: " + ex.Message);
            }
        }
    }
}
