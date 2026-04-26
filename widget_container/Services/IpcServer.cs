using System;
using System.Collections.Generic;
using System.Net;
using System.Net.Sockets;
using System.Text;
using System.Text.Json;
using System.Threading;
using System.Threading.Tasks;

namespace WidgetContainer.Services
{
    /// <summary>
    /// IPC 服务器 - 处理来自 Flutter 主应用的 TCP 连接
    /// </summary>
    public class IpcServer
    {
        private const int Port = 19528;
        private const int HeartbeatIntervalMs = 5000;
        
        private TcpListener? _listener;
        private readonly List<TcpClient> _clients = new();
        private readonly WidgetManager _widgetManager;
        private CancellationTokenSource? _cts;
        private bool _isRunning;
        
        public IpcServer(WidgetManager widgetManager)
        {
            _widgetManager = widgetManager;
            
            // 监听小部件位置和大小变化
            Widgets.WidgetWindow.WidgetBoundsChanged += OnWidgetBoundsChanged;
        }

        private void OnWidgetBoundsChanged(string id, double x, double y, double width, double height)
        {
            _ = BroadcastAsync(new
            {
                status = "ok",
                action = "bounds_changed",
                id = id,
                x = x,
                y = y,
                width = width,
                height = height
            });
        }
        
        /// <summary>
        /// 启动 IPC 服务器
        /// </summary>
        public async Task StartAsync()
        {
            if (_isRunning) return;
            
            try
            {
                _cts = new CancellationTokenSource();
                _listener = new TcpListener(IPAddress.Loopback, Port);
                _listener.Start();
                _isRunning = true;
                
                Logger.Info($"IPC 服务器启动，监听端口 {Port}");
                
                // 启动心跳任务
                _ = HeartbeatLoopAsync(_cts.Token);
                
                // 接受客户端连接
                while (!_cts.Token.IsCancellationRequested)
                {
                    try
                    {
                        var client = await _listener.AcceptTcpClientAsync();
                        Logger.Info($"客户端连接: {client.Client.RemoteEndPoint}");
                        _clients.Add(client);
                        _ = HandleClientAsync(client, _cts.Token);
                    }
                    catch (ObjectDisposedException)
                    {
                        break;
                    }
                    catch (Exception ex)
                    {
                        Logger.Error($"接受连接失败: {ex.Message}");
                    }
                }
            }
            catch (Exception ex)
            {
                Logger.Error($"IPC 服务器启动失败: {ex.Message}");
            }
        }
        
        /// <summary>
        /// 停止 IPC 服务器
        /// </summary>
        public void Stop()
        {
            _isRunning = false;
            _cts?.Cancel();
            
            foreach (var client in _clients)
            {
                try { client.Close(); } catch { }
            }
            _clients.Clear();
            
            try { _listener?.Stop(); } catch { }
            
            Logger.Info("IPC 服务器已停止");
        }
        
        /// <summary>
        /// 处理客户端连接
        /// </summary>
        private async Task HandleClientAsync(TcpClient client, CancellationToken ct)
        {
            var buffer = new byte[4096];
            var messageBuffer = new StringBuilder();
            
            try
            {
                var stream = client.GetStream();
                
                while (!ct.IsCancellationRequested && client.Connected)
                {
                    var bytesRead = await stream.ReadAsync(buffer, 0, buffer.Length, ct);
                    if (bytesRead == 0) break;
                    
                    var data = Encoding.UTF8.GetString(buffer, 0, bytesRead);
                    messageBuffer.Append(data);
                    
                    // 处理完整的 JSON 消息（以换行符分隔）
                    var messages = messageBuffer.ToString().Split('\n');
                    messageBuffer.Clear();
                    
                    for (int i = 0; i < messages.Length; i++)
                    {
                        var msg = messages[i].Trim();
                        if (string.IsNullOrEmpty(msg)) continue;
                        
                        // 最后一个可能是不完整的消息
                        if (i == messages.Length - 1 && !data.EndsWith("\n"))
                        {
                            messageBuffer.Append(msg);
                            continue;
                        }
                        
                        await ProcessCommandAsync(client, msg);
                    }
                }
            }
            catch (Exception ex)
            {
                Logger.Error($"处理客户端消息失败: {ex.Message}");
            }
            finally
            {
                _clients.Remove(client);
                try { client.Close(); } catch { }
                Logger.Info("客户端断开连接");
            }
        }
        
        /// <summary>
        /// 处理命令
        /// </summary>
        private async Task ProcessCommandAsync(TcpClient client, string json)
        {
            try
            {
                Logger.Debug($"收到命令: {json}");
                
                var command = JsonSerializer.Deserialize<Dictionary<string, JsonElement>>(json);
                if (command == null || !command.TryGetValue("action", out var actionElement))
                {
                    await SendResponseAsync(client, new { status = "error", message = "Invalid command" });
                    return;
                }
                
                var action = actionElement.GetString();
                object response;
                
                switch (action)
                {
                    case "add":
                        response = await HandleAddAsync(command);
                        break;
                    case "remove":
                        response = HandleRemove(command);
                        break;
                    case "move":
                        response = HandleMove(command);
                        break;
                    case "resize":
                        response = HandleResize(command);
                        break;
                    case "update":
                        response = HandleUpdate(command);
                        break;
                    case "lock":
                        response = HandleLock(command);
                        break;
                    case "lockAll":
                        response = HandleLockAll(command);
                        break;
                    case "list":
                        response = HandleList();
                        break;
                    case "heartbeat":
                        response = new { status = "ok", action = "heartbeat", timestamp = DateTimeOffset.UtcNow.ToUnixTimeMilliseconds() };
                        break;
                    case "exit":
                        response = new { status = "ok", action = "exit" };
                        await SendResponseAsync(client, response);
                        // 延迟退出，确保响应发送完成
                        _ = Task.Run(async () =>
                        {
                            await Task.Delay(500);
                            System.Windows.Application.Current.Dispatcher.Invoke(() =>
                            {
                                System.Windows.Application.Current.Shutdown();
                            });
                        });
                        return;
                    default:
                        response = new { status = "error", action, message = "Unknown action" };
                        break;
                }
                
                await SendResponseAsync(client, response);
            }
            catch (Exception ex)
            {
                Logger.Error($"处理命令失败: {ex.Message}");
                await SendResponseAsync(client, new { status = "error", message = ex.Message });
            }
        }
        
        /// <summary>
        /// 处理添加小部件命令
        /// </summary>
        private async Task<object> HandleAddAsync(Dictionary<string, JsonElement> command)
        {
            var config = ParseWidgetConfig(command);
            
            // 在 UI 线程上创建窗口
            var success = await System.Windows.Application.Current.Dispatcher.InvokeAsync(() =>
            {
                return _widgetManager.AddWidget(config);
            });
            
            if (success)
            {
                return new { status = "ok", action = "add", id = config.Id };
            }
            return new { status = "error", action = "add", message = "Failed to create widget" };
        }
        
        /// <summary>
        /// 处理移除小部件命令
        /// </summary>
        private object HandleRemove(Dictionary<string, JsonElement> command)
        {
            var id = command.GetValueOrDefault("id").GetString() ?? "";
            
            System.Windows.Application.Current.Dispatcher.Invoke(() =>
            {
                _widgetManager.RemoveWidget(id);
            });
            
            return new { status = "ok", action = "remove", id };
        }
        
        /// <summary>
        /// 处理移动小部件命令
        /// </summary>
        private object HandleMove(Dictionary<string, JsonElement> command)
        {
            var id = command.GetValueOrDefault("id").GetString() ?? "";
            var x = command.GetValueOrDefault("x").GetDouble();
            var y = command.GetValueOrDefault("y").GetDouble();
            
            System.Windows.Application.Current.Dispatcher.Invoke(() =>
            {
                _widgetManager.MoveWidget(id, x, y);
            });
            
            return new { status = "ok", action = "move", id };
        }
        
        /// <summary>
        /// 处理调整大小命令
        /// </summary>
        private object HandleResize(Dictionary<string, JsonElement> command)
        {
            var id = command.GetValueOrDefault("id").GetString() ?? "";
            var width = command.GetValueOrDefault("width").GetDouble();
            var height = command.GetValueOrDefault("height").GetDouble();
            
            System.Windows.Application.Current.Dispatcher.Invoke(() =>
            {
                _widgetManager.ResizeWidget(id, width, height);
            });
            
            return new { status = "ok", action = "resize", id };
        }
        
        /// <summary>
        /// 处理更新配置命令
        /// </summary>
        private object HandleUpdate(Dictionary<string, JsonElement> command)
        {
            var id = command.GetValueOrDefault("id").GetString() ?? "";
            var opacity = command.TryGetValue("opacity", out var opacityEl) ? opacityEl.GetDouble() : (double?)null;
            var alwaysOnTop = command.TryGetValue("alwaysOnTop", out var topEl) ? topEl.GetBoolean() : (bool?)null;
            var config = command.TryGetValue("config", out var configEl) 
                ? JsonSerializer.Deserialize<Dictionary<string, object>>(configEl.GetRawText()) 
                : null;
            
            System.Windows.Application.Current.Dispatcher.Invoke(() =>
            {
                _widgetManager.UpdateWidget(id, opacity, alwaysOnTop, config);
            });
            
            return new { status = "ok", action = "update", id };
        }
        
        /// <summary>
        /// 处理锁定/解锁位置命令
        /// </summary>
        private object HandleLock(Dictionary<string, JsonElement> command)
        {
            var id = command.GetValueOrDefault("id").GetString() ?? "";
            var locked = command.TryGetValue("locked", out var lockedEl) ? lockedEl.GetBoolean() : true;
            
            System.Windows.Application.Current.Dispatcher.Invoke(() =>
            {
                _widgetManager.SetWidgetPositionLocked(id, locked);
            });
            
            return new { status = "ok", action = "lock", id, locked };
        }
        
        /// <summary>
        /// 处理锁定/解锁所有小部件位置命令
        /// </summary>
        private object HandleLockAll(Dictionary<string, JsonElement> command)
        {
            var locked = command.TryGetValue("locked", out var lockedEl) ? lockedEl.GetBoolean() : true;
            
            System.Windows.Application.Current.Dispatcher.Invoke(() =>
            {
                _widgetManager.SetAllWidgetsPositionLocked(locked);
            });
            
            return new { status = "ok", action = "lockAll", locked };
        }
        
        /// <summary>
        /// 处理获取列表命令
        /// </summary>
        private object HandleList()
        {
            var widgets = System.Windows.Application.Current.Dispatcher.Invoke(() =>
            {
                return _widgetManager.GetAllWidgets();
            });
            
            return new { status = "ok", action = "list", widgets };
        }
        
        /// <summary>
        /// 解析小部件配置
        /// </summary>
        private WidgetConfig ParseWidgetConfig(Dictionary<string, JsonElement> command)
        {
            return new WidgetConfig
            {
                Id = command.GetValueOrDefault("id").GetString() ?? Guid.NewGuid().ToString(),
                Type = command.GetValueOrDefault("type").GetString() ?? "unknown",
                X = command.TryGetValue("x", out var x) ? x.GetDouble() : 100,
                Y = command.TryGetValue("y", out var y) ? y.GetDouble() : 100,
                Width = command.TryGetValue("width", out var w) ? w.GetDouble() : 320,
                Height = command.TryGetValue("height", out var h) ? h.GetDouble() : 200,
                Opacity = command.TryGetValue("opacity", out var o) ? o.GetDouble() : 0.9,
                AlwaysOnTop = command.TryGetValue("alwaysOnTop", out var top) ? top.GetBoolean() : false,  // 默认不置顶
                Config = command.TryGetValue("config", out var c) 
                    ? JsonSerializer.Deserialize<Dictionary<string, object>>(c.GetRawText()) ?? new()
                    : new()
            };
        }
        
        /// <summary>
        /// 发送响应
        /// </summary>
        private async Task SendResponseAsync(TcpClient client, object response)
        {
            try
            {
                var json = JsonSerializer.Serialize(response);
                var data = Encoding.UTF8.GetBytes(json + "\n");
                await client.GetStream().WriteAsync(data, 0, data.Length);
                Logger.Debug($"发送响应: {json}");
            }
            catch (Exception ex)
            {
                Logger.Error($"发送响应失败: {ex.Message}");
            }
        }

        /// <summary>
        /// 向所有客户端广播消息
        /// </summary>
        private async Task BroadcastAsync(object message)
        {
            var json = JsonSerializer.Serialize(message);
            var data = Encoding.UTF8.GetBytes(json + "\n");

            foreach (var client in _clients.ToArray())
            {
                try
                {
                    if (client.Connected)
                    {
                        await client.GetStream().WriteAsync(data, 0, data.Length);
                    }
                }
                catch
                {
                    // 忽略发送失败
                }
            }
        }
        
        /// <summary>
        /// 心跳循环
        /// </summary>
        private async Task HeartbeatLoopAsync(CancellationToken ct)
        {
            while (!ct.IsCancellationRequested)
            {
                await Task.Delay(HeartbeatIntervalMs, ct);
                
                // 向所有客户端发送心跳
                var heartbeat = new { status = "ok", action = "heartbeat", timestamp = DateTimeOffset.UtcNow.ToUnixTimeMilliseconds() };
                var json = JsonSerializer.Serialize(heartbeat);
                var data = Encoding.UTF8.GetBytes(json + "\n");
                
                foreach (var client in _clients.ToArray())
                {
                    try
                    {
                        if (client.Connected)
                        {
                            await client.GetStream().WriteAsync(data, 0, data.Length, ct);
                        }
                    }
                    catch
                    {
                        // 忽略发送失败
                    }
                }
            }
        }
    }
}
