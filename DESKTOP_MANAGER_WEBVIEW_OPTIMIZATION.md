# 桌面管理小部件 WebView2 优化说明

## 优化目标
将桌面管理小部件的弹窗完全使用 WebView2 渲染，移除降级到原生 WPF 视图的逻辑，因为项目仅支持 Windows 10 及以上版本。

## 主要修改

### 1. 移除降级标志 (`DesktopManagerWidgetWindow.WebView.cs`)

**修改前：**
```csharp
private bool _appWebViewUnavailable;
```

**修改后：**
```csharp
// 移除了 _appWebViewUnavailable 标志
```

### 2. 简化 WebView2 初始化逻辑

**修改前：**
- 如果 WebView2 初始化失败，设置 `_appWebViewUnavailable = true`
- 降级到原生 WPF 视图
- 使用 `Logger.Warning` 记录警告

**修改后：**
- 如果 WebView2 初始化失败，直接抛出异常
- 使用 `Logger.Error` 记录错误
- 提供详细的资源路径搜索信息

```csharp
private async Task EnsureAppWebViewInitializedAsync()
{
    if (_appWebViewInitialized || AppWebView == null)
    {
        return;
    }

    try
    {
        var assetRoot = ResolveAppWebAssetRoot();
        if (string.IsNullOrWhiteSpace(assetRoot) || !Directory.Exists(assetRoot))
        {
            var errorMsg = $"[DesktopManager] Web UI assets not found. Searched paths: {string.Join(", ", GetAssetSearchPaths())}";
            Logger.Error(errorMsg);
            throw new DirectoryNotFoundException(errorMsg);
        }

        // ... 初始化 WebView2
        _appWebViewInitialized = true;
    }
    catch (Exception ex)
    {
        Logger.Error($"[DesktopManager] Failed to initialize app web view: {ex.Message}");
        throw; // 直接抛出异常，不再降级
    }
}
```

### 3. 优化视图可见性控制

**修改前：**
```csharp
var showWebView = visible && !_appWebViewUnavailable && IsAppCategory(_activeCategory);
AppWebViewHost.Visibility = showWebView ? Visibility.Visible : Visibility.Collapsed;
SelectedItemsScrollViewer.Visibility = showWebView ? Visibility.Collapsed : Visibility.Visible;
```

**修改后：**
```csharp
var showWebView = visible && IsAppCategory(_activeCategory);
AppWebViewHost.Visibility = showWebView ? Visibility.Visible : Visibility.Collapsed;
SelectedItemsScrollViewer.Visibility = Visibility.Collapsed; // 始终隐藏原生视图
```

### 4. 简化渲染逻辑

**修改前：**
```csharp
private bool TryRenderAppItemsInWebView()
{
    // ...
    if (_appWebViewUnavailable)
    {
        UpdateAppWebViewVisibility(false);
        return false; // 返回 false 触发降级
    }
    // ...
}
```

**修改后：**
```csharp
private bool TryRenderAppItemsInWebView()
{
    // ...
    _ = EnsureAppWebViewInitializedAsync();
    UpdateAppWebViewVisibility(true);
    // ... 直接使用 WebView2，不再检查降级标志
    return true;
}
```

### 5. 优化 RenderSelectedItems 方法

**修改前：**
- 先尝试 WebView2，失败则降级到原生视图
- 对应用类别和其他类别使用相同的降级逻辑

**修改后：**
- 应用类别始终使用 WebView2
- 文件夹和文件类别继续使用原生视图（这些类别不需要 WebView2）

```csharp
private void RenderSelectedItems()
{
    // 对于应用类别，始终使用 WebView2
    if (IsAppCategory(_activeCategory))
    {
        TryRenderAppItemsInWebView();
        return;
    }

    // 对于文件夹和文件类别，使用原生视图
    // ...
}
```

### 6. 增强错误处理

**修改前：**
```csharp
private void OnAppWebViewNavigationCompleted(object? sender, CoreWebView2NavigationCompletedEventArgs e)
{
    if (!e.IsSuccess)
    {
        Logger.Warning($"[DesktopManager] App web view navigation failed: {e.WebErrorStatus}");
        _appWebViewUnavailable = true;
        UpdateAppWebViewVisibility(false);
        RenderSelectedItems(); // 触发降级
        return;
    }
    // ...
}
```

**修改后：**
```csharp
private void OnAppWebViewNavigationCompleted(object? sender, CoreWebView2NavigationCompletedEventArgs e)
{
    if (!e.IsSuccess)
    {
        var errorMsg = $"[DesktopManager] App web view navigation failed: {e.WebErrorStatus}";
        Logger.Error(errorMsg);
        throw new InvalidOperationException(errorMsg); // 直接抛出异常
    }
    // ...
}
```

### 7. 添加辅助方法

新增 `GetAssetSearchPaths()` 方法，用于提供更详细的错误信息：

```csharp
private string[] GetAssetSearchPaths()
{
    return new[]
    {
        Path.Combine(AppContext.BaseDirectory, "Web", "DesktopManager"),
        Path.Combine(AppContext.BaseDirectory, "widget_container", "Web", "DesktopManager"),
        Path.Combine(Environment.CurrentDirectory, "widget_container", "Web", "DesktopManager"),
        Path.Combine(Environment.CurrentDirectory, "Web", "DesktopManager")
    };
}
```

## 优化效果

### 优点
1. **代码更简洁**：移除了降级逻辑，减少了代码复杂度
2. **错误更明确**：WebView2 初始化失败时直接抛出异常，便于调试
3. **性能更好**：不需要维护降级状态，减少了条件判断
4. **用户体验一致**：所有用户都使用相同的 WebView2 界面

### 注意事项
1. **必须确保 WebView2 Runtime 已安装**：Windows 10/11 通常已预装
2. **Web 资源必须存在**：确保 `Web/DesktopManager` 目录及其内容正确部署
3. **错误处理**：如果 WebView2 初始化失败，应用会抛出异常，需要在上层捕获处理

## 测试建议

1. **正常场景**：验证应用类别的弹窗正常显示 WebView2 内容
2. **资源缺失**：删除 Web 资源目录，验证错误日志是否清晰
3. **WebView2 Runtime 缺失**：在没有 WebView2 Runtime 的环境测试（理论上不应该发生）
4. **文件夹/文件类别**：验证这些类别仍然使用原生视图正常工作

## 相关文件

- `widget_container/Widgets/DesktopManagerWidgetWindow.WebView.cs` - WebView2 集成逻辑
- `widget_container/Widgets/DesktopManagerWidgetWindow.xaml.cs` - 主窗口逻辑
- `widget_container/Web/DesktopManager/` - Web UI 资源目录（需确保存在）

## 后续优化建议

1. **统一所有类别使用 WebView2**：考虑将文件夹和文件类别也迁移到 WebView2
2. **预加载 WebView2**：在小部件初始化时就加载 WebView2，减少首次打开弹窗的延迟
3. **缓存机制**：对图标等资源实现更好的缓存策略
4. **性能监控**：添加 WebView2 加载时间的性能监控
