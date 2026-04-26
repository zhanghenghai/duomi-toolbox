using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using System.Text.Json;
using System.Threading.Tasks;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Media;
using Microsoft.Web.WebView2.Core;

namespace WidgetContainer.Widgets
{
    public partial class DesktopManagerWidgetWindow
    {
        private const string AppWebBridgeVirtualHost = "desktop-manager.local";

        private bool _appWebViewInitialized;
        private bool _appWebViewReady;
        private Task? _appWebViewInitializationTask;
        private Task? _appWebViewPopupWarmupTask;
        private TaskCompletionSource<bool>? _appWebViewReadyTaskSource;
        private bool _isAppWebViewWarmupPopupOpen;
        private WebConfirmDialogState? _webConfirmDialog;

        private sealed class WebConfirmDialogState
        {
            public string Title { get; init; } = "";
            public string Message { get; init; } = "";
            public string ConfirmLabel { get; init; } = "";
            public string CancelLabel { get; init; } = "";
            public string ProcessingText { get; init; } = "正在处理，请稍候...";
            public bool IsProcessing { get; set; }
            public Func<bool> OnConfirm { get; init; } = static () => false;
        }

        private void ApplyPopupInteractionState(bool interactive)
        {
            if (PopupRootBorder == null)
            {
                return;
            }

            PopupRootBorder.Opacity = interactive ? 1d : 0d;
            PopupRootBorder.IsHitTestVisible = interactive;
        }

        private bool IsAppWebViewUsable()
        {
            return _appWebViewInitialized &&
                   _appWebViewReady &&
                   AppWebView?.CoreWebView2 != null;
        }

        private bool IsWebViewCategory(string category)
        {
            return category is "app" or "folder" or "file";
        }

        private void ResetAppWebViewReadyState()
        {
            _appWebViewReady = false;
            _appWebViewReadyTaskSource = new TaskCompletionSource<bool>(TaskCreationOptions.RunContinuationsAsynchronously);
        }

        private void MarkAppWebViewReady()
        {
            _appWebViewReady = true;
            _appWebViewReadyTaskSource?.TrySetResult(true);
        }

        private Task WaitForAppWebViewReadyAsync()
        {
            if (IsAppWebViewUsable())
            {
                return Task.CompletedTask;
            }

            _appWebViewReadyTaskSource ??= new TaskCompletionSource<bool>(TaskCreationOptions.RunContinuationsAsynchronously);
            return _appWebViewReadyTaskSource.Task;
        }

        private void InitializeAppWebBridge()
        {
            if (AppWebView == null)
            {
                Logger.Error("[DesktopManager] AppWebView is null, cannot initialize.");
                return;
            }

            Logger.Info("[DesktopManager] Initializing app web view bridge.");
            AppWebView.Visibility = Visibility.Collapsed;
            AppWebView.NavigationCompleted += OnAppWebViewNavigationCompleted;
            
            // 部件加载完成后立即初始化 WebView2，提前准备好
            Loaded += (_, _) => WarmUpAppWebView();
        }

        private async Task EnsureAppWebViewInitializedAsync()
        {
            if (_appWebViewInitialized || AppWebView == null)
            {
                return;
            }

            var initializationTask = _appWebViewInitializationTask;
            if (initializationTask != null)
            {
                await initializationTask;
                return;
            }

            initializationTask = InitializeAppWebViewCoreAsync();
            _appWebViewInitializationTask = initializationTask;

            try
            {
                await initializationTask;
            }
            finally
            {
                if (ReferenceEquals(_appWebViewInitializationTask, initializationTask))
                {
                    _appWebViewInitializationTask = null;
                }
            }
        }

        private async Task InitializeAppWebViewCoreAsync()
        {
            try
            {
                var assetRoot = ResolveAppWebAssetRoot();
                if (string.IsNullOrWhiteSpace(assetRoot) || !Directory.Exists(assetRoot))
                {
                    var errorMsg = $"[DesktopManager] Web UI assets not found. Searched paths: {string.Join(", ", GetAssetSearchPaths())}";
                    Logger.Error(errorMsg);
                    throw new DirectoryNotFoundException(errorMsg);
                }

                await AppWebView!.EnsureCoreWebView2Async();
                AppWebView.CoreWebView2.SetVirtualHostNameToFolderMapping(
                    AppWebBridgeVirtualHost,
                    assetRoot,
                    CoreWebView2HostResourceAccessKind.Allow);
                AppWebView.CoreWebView2.Settings.AreDefaultContextMenusEnabled = false;
                AppWebView.CoreWebView2.Settings.AreDevToolsEnabled = true;
                AppWebView.CoreWebView2.Settings.IsZoomControlEnabled = false;
                AppWebView.CoreWebView2.WebMessageReceived -= OnAppWebMessageReceived;
                AppWebView.CoreWebView2.WebMessageReceived += OnAppWebMessageReceived;
                ResetAppWebViewReadyState();
                AppWebView.Source = new Uri($"https://{AppWebBridgeVirtualHost}/index.html");
                Logger.Info($"[DesktopManager] App web view initialized with assets: {assetRoot}");
                _appWebViewInitialized = true;
            }
            catch (Exception ex)
            {
                Logger.Error($"[DesktopManager] Failed to initialize app web view: {ex.Message}");
                throw;
            }
        }

        private void WarmUpAppWebView()
        {
            if (AppWebView == null)
            {
                return;
            }

            var warmupTask = _appWebViewPopupWarmupTask;
            if (warmupTask != null)
            {
                return;
            }

            warmupTask = Dispatcher.InvokeAsync(async () =>
            {
                try
                {
                    await WarmUpAppWebViewCoreAsync();
                }
                catch (Exception ex)
                {
                    Logger.Warning($"[DesktopManager] Failed to warm up app web view: {ex.Message}");
                }
                finally
                {
                    _appWebViewPopupWarmupTask = null;
                }
            }).Task.Unwrap();

            _appWebViewPopupWarmupTask = warmupTask;
        }

        private async Task WarmUpAppWebViewCoreAsync()
        {
            var openedHiddenPopup = false;
            var previousPopupOpen = ManagerPopup.IsOpen;
            var previousActiveCategory = _activeCategory;
            var previousPlacementTarget = ManagerPopup.PlacementTarget;
            var previousHorizontalOffset = ManagerPopup.HorizontalOffset;
            var previousVerticalOffset = ManagerPopup.VerticalOffset;
            var previousAvailableVisible = AvailableSectionBorder.Visibility == Visibility.Visible;

            try
            {
                if (!ManagerPopup.IsOpen)
                {
                    openedHiddenPopup = true;
                    _isAppWebViewWarmupPopupOpen = true;
                    _activeCategory = "app";
                    UpdateManagerPopupPlacement();
                    ShowAvailableSection(false);
                    ApplyPopupInteractionState(false);

                    ManagerPopup.IsOpen = true;
                    UpdateAppWebViewVisibility(true);
                    await Dispatcher.InvokeAsync(() => { }, System.Windows.Threading.DispatcherPriority.Loaded);
                }

                await EnsureAppWebViewInitializedAsync();
                await WaitForAppWebViewReadyAsync();
                PushAppWebViewState(true);
            }
            finally
            {
                if (openedHiddenPopup)
                {
                    ApplyPopupInteractionState(true);

                    ManagerPopup.IsOpen = previousPopupOpen;
                    ManagerPopup.PlacementTarget = previousPlacementTarget;
                    ManagerPopup.HorizontalOffset = previousHorizontalOffset;
                    ManagerPopup.VerticalOffset = previousVerticalOffset;
                    _activeCategory = previousActiveCategory;
                    ShowAvailableSection(previousAvailableVisible);
                    UpdateAppWebViewVisibility(false);
                    _isAppWebViewWarmupPopupOpen = false;
                }
            }
        }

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

        private string? ResolveAppWebAssetRoot()
        {
            return GetAssetSearchPaths().FirstOrDefault(Directory.Exists);
        }

        private async void OpenAppManagerPopupAsync()
        {
            try
            {
                WarmUpAppWebView();
                if (_appWebViewPopupWarmupTask != null)
                {
                    await _appWebViewPopupWarmupTask;
                }

                ApplyPopupInteractionState(true);
                var openAvailableView = _openAvailableViewOnPopupOpen;
                _openAvailableViewOnPopupOpen = false;
                ShowAvailableSection(openAvailableView);
                ManagerPopup.IsOpen = true;
                if (openAvailableView)
                {
                    RenderAvailableItems();
                }
                else
                {
                    RenderSelectedItems();
                }
                AvailableItemsPanel.Children.Clear();
                UpdateActionButtons();
            }
            catch (Exception ex)
            {
                Logger.Error($"[DesktopManager] Failed to open app manager popup: {ex.Message}");
            }
        }

        private bool TryRenderItemsInWebView()
        {
            if (!ManagerPopup.IsOpen || !IsWebViewCategory(_activeCategory))
            {
                UpdateAppWebViewVisibility(false);
                return false;
            }

            UpdateAppWebViewVisibility(true);
            Logger.Info($"[DesktopManager] Rendering {_activeCategory} page in WebView2.");

            Dispatcher.InvokeAsync(async () =>
            {
                try
                {
                    await EnsureAppWebViewInitializedAsync();
                    PushAppWebViewState();
                }
                catch (Exception ex)
                {
                    Logger.Error($"[DesktopManager] Failed to render {_activeCategory} items in WebView: {ex.Message}");
                }
            });

            UpdateActionButtons();
            return true;
        }

        private void UpdateAppWebViewVisibility(bool visible)
        {
            if (AppWebViewHost == null || SelectedItemsScrollViewer == null)
            {
                return;
            }

            var showWebView = visible && IsWebViewCategory(_activeCategory);
            AppWebViewHost.Visibility = showWebView ? Visibility.Visible : Visibility.Collapsed;
            NativeToolbarPanel.Visibility = showWebView ? Visibility.Collapsed : Visibility.Visible;
            SelectedItemsScrollViewer.Visibility = Visibility.Collapsed;

            if (AppWebView != null)
            {
                AppWebView.Visibility = showWebView ? Visibility.Visible : Visibility.Collapsed;
            }

            var viewportHeight = AppWebViewHost.Height;
            if (viewportHeight <= 0)
            {
                viewportHeight = SelectedItemsScrollViewer.Height;
            }

            if (viewportHeight > 0)
            {
                AppWebViewHost.Height = viewportHeight;
            }
        }

        private void SyncAppWebViewLayout()
        {
            UpdateAppWebViewVisibility(AppWebViewHost?.Visibility == Visibility.Visible);
        }

        private void OnAppWebViewNavigationCompleted(object? sender, CoreWebView2NavigationCompletedEventArgs e)
        {
            if (!e.IsSuccess)
            {
                var errorMsg = $"[DesktopManager] App web view navigation failed: {e.WebErrorStatus}";
                Logger.Error(errorMsg);
                throw new InvalidOperationException(errorMsg);
            }

            MarkAppWebViewReady();
            Logger.Info("[DesktopManager] App web view navigation completed.");
            PushAppWebViewState(true);

            if (ManagerPopup.IsOpen && IsWebViewCategory(_activeCategory) && AvailableSectionBorder.Visibility != Visibility.Visible)
            {
                RenderSelectedItems();
            }
        }

        private void PushAppWebViewState(bool allowWarmup = false)
        {
            if (!_appWebViewInitialized || !_appWebViewReady || AppWebView?.CoreWebView2 == null)
            {
                return;
            }

            var shouldSyncUi = ManagerPopup.IsOpen && IsWebViewCategory(_activeCategory);
            if (!shouldSyncUi && !allowWarmup)
            {
                return;
            }

            var category = shouldSyncUi ? _activeCategory : "app";
            var isAvailableView = shouldSyncUi && _isAppAvailableViewOpen;
            var searchKeyword = shouldSyncUi
                ? (isAvailableView ? _availableSearchKeyword : _selectedSearchKeyword)
                : string.Empty;
            var allSelectedItems = GetSelectedItemsForCategory(category);
            var selectedEntries = GetSelectedEntriesForCategory(category, isAvailableView ? string.Empty : searchKeyword);
            var availableItems = ApplySearchFilter(GetAvailableItemsForCategory(category), searchKeyword);
            var groupCount = IsAppCategory(category) ? GetAppGroups().Count : 0;
            var activeEntries = isAvailableView
                ? availableItems.Select(item => new DesktopManagerSelectedEntry
                {
                    Item = item,
                    SortKey = item.Label
                }).ToList()
                : selectedEntries;
            var totalPages = Math.Max(1, (int)Math.Ceiling(activeEntries.Count / (double)ItemsPerPage));
            var pageIndex = shouldSyncUi
                ? Math.Clamp(isAvailableView ? _availablePageIndex : _selectedPageIndex, 0, totalPages - 1)
                : 0;
            var pageEntries = activeEntries
                .Skip(pageIndex * ItemsPerPage)
                .Take(ItemsPerPage)
                .ToList();
            var groupEditor = CreateGroupEditorState();

            string emptyText;
            if (isAvailableView)
            {
                emptyText = availableItems.Count == 0
                    ? (string.IsNullOrWhiteSpace(searchKeyword)
                        ? "\u684c\u9762\u4e0a\u6ca1\u6709\u53ef\u6dfb\u52a0\u7684\u5feb\u6377\u65b9\u5f0f"
                        : $"\u672a\u627e\u5230\u300c{searchKeyword}\u300d\u76f8\u5173\u9879\u76ee")
                    : $"\u53ef\u4ece\u684c\u9762\u6dfb\u52a0 {availableItems.Count} \u4e2a\u5feb\u6377\u65b9\u5f0f";
            }
            else if (allSelectedItems.Count == 0)
            {
                emptyText = "\u6682\u65e0\u9879\u76ee";
            }
            else if (activeEntries.Count == 0 && !string.IsNullOrWhiteSpace(searchKeyword))
            {
                emptyText = $"\u672a\u627e\u5230\u300c{searchKeyword}\u300d\u76f8\u5173\u9879\u76ee";
            }
            else
            {
                emptyText = IsAppCategory(category)
                    ? (groupCount > 0
                        ? $"\u5df2\u6dfb\u52a0 {allSelectedItems.Count} \u4e2a\u5e94\u7528\uff0c{groupCount} \u4e2a\u5206\u7ec4\uff0c\u53ef\u62d6\u52a8\u5408\u5e76"
                        : $"\u5df2\u6dfb\u52a0 {allSelectedItems.Count} \u4e2a\u5e94\u7528\uff0c\u53ef\u62d6\u52a8\u5230\u5176\u4ed6\u5e94\u7528\u4e0a\u81ea\u52a8\u5206\u7ec4")
                    : $"\u5df2\u6dfb\u52a0 {allSelectedItems.Count} \u4e2a{GetCategoryLabel(category)}";
            }

            if (shouldSyncUi)
            {
                if (isAvailableView)
                {
                    _availablePageIndex = pageIndex;
                }
                else
                {
                    _selectedPageIndex = pageIndex;
                    SelectedEmptyText.Text = emptyText;
                    SelectedPagerPanel.Visibility = activeEntries.Count > ItemsPerPage ? Visibility.Visible : Visibility.Collapsed;
                    SelectedPageText.Text = $"{pageIndex + 1} / {totalPages}";
                    SelectedPrevPageButton.IsEnabled = pageIndex > 0;
                    SelectedNextPageButton.IsEnabled = pageIndex < totalPages - 1;
                }
            }

            var payload = new
            {
                type = "state",
                payload = new
                {
                    category,
                    mode = isAvailableView ? "available" : "selected",
                    title = GetCategoryLabel(category),
                    availableTitle = GetAvailableTitle(category),
                    selectedCount = allSelectedItems.Count,
                    availableCount = availableItems.Count,
                    groupCount,
                    searchKeyword,
                    pageIndex,
                    totalPages,
                    canPrev = pageIndex > 0,
                    canNext = pageIndex < totalPages - 1,
                    canRestoreAll = allSelectedItems.Count > 0,
                    canAddAll = availableItems.Count > 0,
                    emptyText,
                    dragEnabled = IsAppCategory(category) && !isAvailableView,
                    cards = pageEntries.Select(entry => entry.Group != null
                        ? CreateGroupCardViewModel(entry.Group)
                        : CreateItemCardViewModel(entry.Item!)),
                    groupEditor,
                    confirmDialog = CreateConfirmDialogState()
                }
            };

            try
            {
                AppWebView.CoreWebView2.PostWebMessageAsJson(JsonSerializer.Serialize(payload));
                Logger.Debug("[DesktopManager] Pushed state to WebView2.");
            }
            catch (Exception ex)
            {
                Logger.Error($"[DesktopManager] Failed to push state to WebView2: {ex.Message}");
            }
        }

        private object CreateItemCardViewModel(DesktopManagerItem item)
        {
            return new
            {
                kind = "item",
                path = item.Path,
                label = item.Label,
                groupId = item.GroupId,
                groupName = item.GroupName,
                icon = TryGetItemIconDataUrl(item)
            };
        }

        private object CreateGroupCardViewModel(DesktopManagerAppGroup group)
        {
            return new
            {
                kind = "group",
                groupId = group.GroupId,
                groupName = GetNormalizedGroupName(group.GroupName),
                count = group.Items.Count,
                items = group.Items.Take(9).Select(item => new
                {
                    path = item.Path,
                    label = item.Label,
                    icon = TryGetItemIconDataUrl(item)
                })
            };
        }

        private object CreateGroupEditorState()
        {
            if (!IsAppCategory(_activeCategory))
            {
                return new
                {
                    visible = false
                };
            }

            if (string.IsNullOrWhiteSpace(_appWebGroupEditorId))
            {
                return new
                {
                    visible = false
                };
            }

            var group = GetAppGroupById(_appWebGroupEditorId);
            if (group == null)
            {
                _appWebGroupEditorId = null;
                return new
                {
                    visible = false
                };
            }

            return new
            {
                visible = true,
                groupId = group.GroupId,
                groupName = GetNormalizedGroupName(group.GroupName),
                memberCount = group.Items.Count,
                members = group.Items.Select(item => new
                {
                    path = item.Path,
                    label = item.Label,
                    fileName = Path.GetFileName(item.Path),
                    icon = TryGetItemIconDataUrl(item)
                })
            };
        }

        private object CreateConfirmDialogState()
        {
            if (_webConfirmDialog == null)
            {
                return new
                {
                    visible = false
                };
            }

            return new
            {
                visible = true,
                title = _webConfirmDialog.Title,
                message = _webConfirmDialog.Message,
                confirmLabel = _webConfirmDialog.ConfirmLabel,
                cancelLabel = _webConfirmDialog.CancelLabel,
                processing = _webConfirmDialog.IsProcessing,
                processingText = _webConfirmDialog.ProcessingText
            };
        }

        private string? TryGetItemIconDataUrl(DesktopManagerItem item)
        {
            var cacheKey = GetLivePath(item);
            if (!string.IsNullOrWhiteSpace(cacheKey) &&
                _webIconDataUrlCache.TryGetValue(cacheKey, out var cachedIconDataUrl))
            {
                return cachedIconDataUrl;
            }

            try
            {
                var icon = CreateItemIconElement(item, 56, false) as Image;
                var bitmapSource = icon?.Source as System.Windows.Media.Imaging.BitmapSource;
                if (bitmapSource == null)
                {
                    if (!string.IsNullOrWhiteSpace(cacheKey))
                    {
                        _webIconDataUrlCache[cacheKey] = null;
                    }

                    return null;
                }

                using var stream = new MemoryStream();
                var encoder = new System.Windows.Media.Imaging.PngBitmapEncoder();
                encoder.Frames.Add(System.Windows.Media.Imaging.BitmapFrame.Create(bitmapSource));
                encoder.Save(stream);
                var dataUrl = $"data:image/png;base64,{Convert.ToBase64String(stream.ToArray())}";
                if (!string.IsNullOrWhiteSpace(cacheKey))
                {
                    _webIconDataUrlCache[cacheKey] = dataUrl;
                }

                return dataUrl;
            }
            catch
            {
                if (!string.IsNullOrWhiteSpace(cacheKey))
                {
                    _webIconDataUrlCache[cacheKey] = null;
                }

                return null;
            }
        }

        private void OnAppWebMessageReceived(object? sender, CoreWebView2WebMessageReceivedEventArgs e)
        {
            try
            {
                using var document = JsonDocument.Parse(e.WebMessageAsJson);
                if (!document.RootElement.TryGetProperty("type", out var typeElement))
                {
                    return;
                }

                var type = typeElement.GetString() ?? string.Empty;
                var payload = document.RootElement.TryGetProperty("payload", out var payloadElement)
                    ? payloadElement
                    : default;

                switch (type)
                {
                    case "ready":
                        MarkAppWebViewReady();
                        Logger.Info("[DesktopManager] App web UI reported ready.");
                        PushAppWebViewState(true);
                        if (ManagerPopup.IsOpen && IsWebViewCategory(_activeCategory) && AvailableSectionBorder.Visibility != Visibility.Visible)
                        {
                            RenderSelectedItems();
                        }
                        break;
                    case "js_trace":
                        Logger.Info($"[DesktopManager] App web trace: {GetRequiredString(payload, "stage")}");
                        break;
                    case "js_error":
                        Logger.Warning($"[DesktopManager] App web error ({GetRequiredString(payload, "stage")}): {GetRequiredString(payload, "message")}");
                        break;
                    case "open_item":
                        HandleWebOpenItem(payload);
                        break;
                    case "restore_item":
                        HandleWebRestoreItem(payload);
                        break;
                    case "merge_items":
                        HandleWebMergeItems(payload);
                        break;
                    case "assign_to_group":
                        HandleWebAssignToGroup(payload);
                        break;
                    case "swap_entries":
                        HandleWebSwapEntries(payload);
                        break;
                    case "edit_group":
                        HandleWebEditGroup(payload);
                        break;
                    case "show_available":
                        HandleWebShowAvailable();
                        break;
                    case "close_available":
                        HandleWebCloseAvailable();
                        break;
                    case "selected_search":
                        HandleWebSelectedSearch(payload);
                        break;
                    case "available_search":
                        HandleWebAvailableSearch(payload);
                        break;
                    case "selected_prev_page":
                        HandleWebSelectedPrevPage();
                        break;
                    case "selected_next_page":
                        HandleWebSelectedNextPage();
                        break;
                    case "available_prev_page":
                        HandleWebAvailablePrevPage();
                        break;
                    case "available_next_page":
                        HandleWebAvailableNextPage();
                        break;
                    case "goto_page":
                        HandleWebGotoPage(payload);
                        break;
                    case "restore_all":
                        HandleWebRestoreAll();
                        break;
                    case "add_all":
                        HandleWebAddAll();
                        break;
                    case "add_item":
                        HandleWebAddItem(payload);
                        break;
                    case "close_popup":
                        HandleWebClosePopup();
                        break;
                    case "close_group_editor":
                        HandleWebCloseGroupEditor();
                        break;
                    case "save_group_name":
                        HandleWebSaveGroupName(payload);
                        break;
                    case "open_group_member":
                        HandleWebOpenGroupMember(payload);
                        break;
                    case "ungroup_member":
                        HandleWebUngroupMember(payload);
                        break;
                    case "dissolve_group":
                        HandleWebDissolveGroup(payload);
                        break;
                    case "confirm_action":
                        HandleWebConfirmAction();
                        break;
                    case "cancel_confirm":
                        HandleWebCancelConfirm();
                        break;
                }
            }
            catch (Exception ex)
            {
                Logger.Warning($"[DesktopManager] Failed to handle app web message: {ex.Message}");
            }
        }

        private void HandleWebOpenItem(JsonElement payload)
        {
            if (_webConfirmDialog != null)
            {
                return;
            }

            var item = FindItemByPath(GetRequiredString(payload, "path"));
            if (item != null)
            {
                OpenManagedItem(item);
            }
        }

        private void HandleWebRestoreItem(JsonElement payload)
        {
            if (_webConfirmDialog != null)
            {
                return;
            }

            var item = FindItemByPath(GetRequiredString(payload, "path"));
            if (item != null)
            {
                RestoreItemToDesktop(item);
            }
        }

        private void HandleWebMergeItems(JsonElement payload)
        {
            if (_webConfirmDialog != null)
            {
                return;
            }

            var sourceItem = FindItemByPath(GetRequiredString(payload, "sourcePath"));
            var targetItem = FindItemByPath(GetRequiredString(payload, "targetPath"));
            if (sourceItem == null || targetItem == null)
            {
                return;
            }

            if (TryMergeAppsIntoGroup(sourceItem, targetItem) && !string.IsNullOrWhiteSpace(_pendingAppGroupEditorId))
            {
                var pendingGroupId = _pendingAppGroupEditorId;
                _pendingAppGroupEditorId = null;
                // 合并后不再自动弹出编辑器
                // Dispatcher.BeginInvoke(new Action(() =>
                // {
                //     if (!string.IsNullOrWhiteSpace(pendingGroupId))
                //     {
                //         OpenAppGroupEditor(pendingGroupId);
                //     }
                // }));
            }
        }

        private void HandleWebAssignToGroup(JsonElement payload)
        {
            if (_webConfirmDialog != null)
            {
                return;
            }

            var sourceItem = FindItemByPath(GetRequiredString(payload, "sourcePath"));
            var groupId = GetRequiredString(payload, "groupId");
            if (sourceItem == null || string.IsNullOrWhiteSpace(groupId))
            {
                return;
            }

            var group = GetAppGroupById(groupId);
            if (group != null)
            {
                TryAssignItemToGroup(sourceItem, group.GroupId, group.GroupName);
            }
        }

        private void HandleWebEditGroup(JsonElement payload)
        {
            if (_webConfirmDialog != null)
            {
                return;
            }

            var groupId = GetRequiredString(payload, "groupId");
            if (!string.IsNullOrWhiteSpace(groupId))
            {
                OpenAppGroupEditor(groupId);
            }
        }

        private void HandleWebSwapEntries(JsonElement payload)
        {
            if (_webConfirmDialog != null)
            {
                return;
            }

            var sourceKey = GetRequiredString(payload, "sourceKey");
            var targetKey = GetRequiredString(payload, "targetKey");
            if (string.IsNullOrWhiteSpace(sourceKey) || string.IsNullOrWhiteSpace(targetKey))
            {
                return;
            }

            if (TrySwapAppEntries(sourceKey, targetKey))
            {
                PersistAndRefreshState();
            }
        }

        private void HandleWebCloseGroupEditor()
        {
            _appWebGroupEditorId = null;
            PushAppWebViewState();
        }

        private async void HandleWebConfirmAction()
        {
            if (_webConfirmDialog == null || _webConfirmDialog.IsProcessing)
            {
                return;
            }

            _webConfirmDialog.IsProcessing = true;
            PushAppWebViewState();

            await Task.Delay(180);

            var dialog = _webConfirmDialog;
            if (dialog == null || !dialog.IsProcessing)
            {
                return;
            }

            var confirmed = dialog.OnConfirm();
            _webConfirmDialog = null;

            if (confirmed)
            {
                PersistAndRefreshState();
                return;
            }

            PushAppWebViewState();
        }

        private void HandleWebCancelConfirm()
        {
            if (_webConfirmDialog == null || _webConfirmDialog.IsProcessing)
            {
                return;
            }

            _webConfirmDialog = null;
            PushAppWebViewState();
        }

        private void HandleWebSaveGroupName(JsonElement payload)
        {
            var groupId = GetRequiredString(payload, "groupId");
            if (string.IsNullOrWhiteSpace(groupId))
            {
                return;
            }

            var latestGroup = GetAppGroupById(groupId);
            if (latestGroup == null)
            {
                _appWebGroupEditorId = null;
                PushAppWebViewState();
                return;
            }

            var normalizedName = GetNormalizedGroupName(GetRequiredString(payload, "name"));
            var changed = false;
            foreach (var item in GetActiveAppItems().Where(item =>
                         string.Equals(item.GroupId, groupId, StringComparison.OrdinalIgnoreCase)))
            {
                if (!string.Equals(item.GroupName, normalizedName, StringComparison.Ordinal))
                {
                    item.GroupName = normalizedName;
                    changed = true;
                }
            }

            if (changed)
            {
                NormalizeAppGroups();
                PersistAndRefreshState();
                return;
            }

            PushAppWebViewState();
        }

        private void HandleWebOpenGroupMember(JsonElement payload)
        {
            if (_webConfirmDialog != null)
            {
                return;
            }

            var item = FindItemByPath(GetRequiredString(payload, "path"));
            if (item != null)
            {
                _appWebGroupEditorId = null;
                OpenManagedItem(item);
                PushAppWebViewState();
            }
        }

        private void HandleWebUngroupMember(JsonElement payload)
        {
            if (_webConfirmDialog != null)
            {
                return;
            }

            var item = FindItemByPath(GetRequiredString(payload, "path"));
            if (item == null)
            {
                return;
            }

            var groupId = item.GroupId;
            item.GroupId = string.Empty;
            item.GroupName = string.Empty;
            NormalizeAppGroups();

            if (string.Equals(_appWebGroupEditorId, groupId, StringComparison.OrdinalIgnoreCase))
            {
                var remainingGroup = GetAppGroupById(_appWebGroupEditorId ?? string.Empty);
                if (remainingGroup == null)
                {
                    _appWebGroupEditorId = null;
                }
            }

            PersistAndRefreshState();
        }

        private void HandleWebDissolveGroup(JsonElement payload)
        {
            var groupId = GetRequiredString(payload, "groupId");
            if (string.IsNullOrWhiteSpace(groupId))
            {
                return;
            }

            var latestGroup = GetAppGroupById(groupId);
            if (latestGroup == null)
            {
                _appWebGroupEditorId = null;
                PushAppWebViewState();
                return;
            }

            var groupName = GetNormalizedGroupName(latestGroup.GroupName);
            if (ShowWebConfirmDialog(
                    "\u89e3\u6563\u5206\u7ec4",
                    $"\u786e\u8ba4\u8981\u89e3\u6563\u300c{groupName}\u300d\u5417\uff1f\n\n\u89e3\u6563\u540e\uff0c\u7ec4\u5185\u5e94\u7528\u4f1a\u56de\u5230\u5e94\u7528\u5217\u8868\u4e2d\u3002",
                    "\u662f\uff0c\u89e3\u6563\u5206\u7ec4",
                    "\u5426",
                    () =>
                    {
                        foreach (var item in GetActiveAppItems().Where(item =>
                                     string.Equals(item.GroupId, groupId, StringComparison.OrdinalIgnoreCase)))
                        {
                            item.GroupId = string.Empty;
                            item.GroupName = string.Empty;
                        }

                        _appWebGroupEditorId = null;
                        NormalizeAppGroups();
                        return true;
                    }))
            {
                return;
            }

            foreach (var item in GetActiveAppItems().Where(item =>
                         string.Equals(item.GroupId, groupId, StringComparison.OrdinalIgnoreCase)))
            {
                item.GroupId = string.Empty;
                item.GroupName = string.Empty;
            }

            _appWebGroupEditorId = null;
            NormalizeAppGroups();
            PersistAndRefreshState();
        }

        private void HandleWebShowAvailable()
        {
            if (_webConfirmDialog != null)
            {
                return;
            }

            _appWebGroupEditorId = null;
            _availablePageIndex = 0;
            ShowAvailableSection(true);
        }

        private void HandleWebCloseAvailable()
        {
            if (_webConfirmDialog != null)
            {
                return;
            }

            _appWebGroupEditorId = null;
            ShowAvailableSection(false);
            RenderSelectedItems();
        }

        private void HandleWebSelectedSearch(JsonElement payload)
        {
            if (_webConfirmDialog != null)
            {
                return;
            }

            _selectedSearchKeyword = GetRequiredString(payload, "keyword").Trim();
            _selectedPageIndex = 0;
            PushAppWebViewState();
        }

        private void HandleWebAvailableSearch(JsonElement payload)
        {
            if (_webConfirmDialog != null)
            {
                return;
            }

            _availableSearchKeyword = GetRequiredString(payload, "keyword").Trim();
            _availablePageIndex = 0;
            PushAppWebViewState();
        }

        private void HandleWebSelectedPrevPage()
        {
            if (_webConfirmDialog != null)
            {
                return;
            }

            if (_selectedPageIndex <= 0)
            {
                return;
            }

            _selectedPageIndex--;
            PushAppWebViewState();
        }

        private void HandleWebSelectedNextPage()
        {
            if (_webConfirmDialog != null)
            {
                return;
            }

            _selectedPageIndex++;
            PushAppWebViewState();
        }

        private void HandleWebAvailablePrevPage()
        {
            if (_webConfirmDialog != null)
            {
                return;
            }

            if (_availablePageIndex <= 0)
            {
                return;
            }

            _availablePageIndex--;
            PushAppWebViewState();
        }

        private void HandleWebAvailableNextPage()
        {
            if (_webConfirmDialog != null)
            {
                return;
            }

            _availablePageIndex++;
            PushAppWebViewState();
        }

        private void HandleWebGotoPage(JsonElement payload)
        {
            if (_webConfirmDialog != null)
            {
                return;
            }

            var mode = GetRequiredString(payload, "mode");
            var requestedPageIndex = payload.ValueKind == JsonValueKind.Object &&
                                     payload.TryGetProperty("pageIndex", out var pageIndexProperty) &&
                                     pageIndexProperty.ValueKind == JsonValueKind.Number &&
                                     pageIndexProperty.TryGetInt32(out var pageIndex)
                ? pageIndex
                : 0;

            if (string.Equals(mode, "available", StringComparison.OrdinalIgnoreCase))
            {
                var totalItems = ApplySearchFilter(GetAvailableItemsForCategory(_activeCategory), _availableSearchKeyword).Count;
                var totalPages = Math.Max(1, (int)Math.Ceiling(totalItems / (double)ItemsPerPage));
                _availablePageIndex = Math.Clamp(requestedPageIndex, 0, totalPages - 1);
                PushAppWebViewState();
                return;
            }

            var totalSelectedItems = GetSelectedEntriesForCategory(_activeCategory, _selectedSearchKeyword).Count;
            var selectedPages = Math.Max(1, (int)Math.Ceiling(totalSelectedItems / (double)ItemsPerPage));
            _selectedPageIndex = Math.Clamp(requestedPageIndex, 0, selectedPages - 1);
            PushAppWebViewState();
        }

        private void HandleWebRestoreAll()
        {
            if (_webConfirmDialog != null)
            {
                return;
            }

            RestoreAllCurrentCategoryItems();
        }

        private void HandleWebAddAll()
        {
            if (_webConfirmDialog != null)
            {
                return;
            }

            AddAllCurrentCategoryItems();
        }

        private void HandleWebAddItem(JsonElement payload)
        {
            if (_webConfirmDialog != null)
            {
                return;
            }

            var item = FindAvailableItemByPath(GetRequiredString(payload, "path"));
            if (item == null)
            {
                PushAppWebViewState();
                return;
            }

            var added = TryAddDesktopItem(new DesktopManagerItem
            {
                Category = item.Category,
                Label = item.Label,
                Path = item.Path
            });

            if (added)
            {
                CloseAvailableViewAfterSuccessfulAddIfNeeded(forceClose: false);
                PersistAndRefreshState();
                return;
            }

            PushAppWebViewState();
        }

        private void CloseAvailableViewAfterSuccessfulAddIfNeeded(bool forceClose)
        {
            if (!_isAppAvailableViewOpen)
            {
                return;
            }

            var remainingAvailableCount = GetAvailableItemsForCategory(_activeCategory).Count;
            if (!forceClose && remainingAvailableCount > 0)
            {
                return;
            }

            _isAppAvailableViewOpen = false;
            _availablePageIndex = 0;
            _availableSearchKeyword = string.Empty;
        }

        private void HandleWebClosePopup()
        {
            _webConfirmDialog = null;
            CloseManagerPopup();
        }

        private bool TrySwapAppEntries(string sourceKey, string targetKey)
        {
            var entries = GetSelectedAppEntries(string.Empty);
            if (entries.Count <= 1)
            {
                return false;
            }

            var sourceIndex = entries.FindIndex(entry =>
                string.Equals(GetAppEntryKey(entry), sourceKey, StringComparison.OrdinalIgnoreCase));
            var targetIndex = entries.FindIndex(entry =>
                string.Equals(GetAppEntryKey(entry), targetKey, StringComparison.OrdinalIgnoreCase));
            if (sourceIndex < 0 || targetIndex < 0 || sourceIndex == targetIndex)
            {
                return false;
            }

            (entries[sourceIndex], entries[targetIndex]) = (entries[targetIndex], entries[sourceIndex]);

            var nextSortOrder = 1;
            foreach (var entry in entries)
            {
                var entryItems = ResolveAppEntryItems(GetAppEntryKey(entry));
                foreach (var item in entryItems)
                {
                    item.SortOrder = nextSortOrder++;
                }
            }

            return true;
        }

        private static string GetAppEntryKey(DesktopManagerSelectedEntry entry)
        {
            if (entry.Item != null && !string.IsNullOrWhiteSpace(entry.Item.Path))
            {
                return $"item:{entry.Item.Path}";
            }

            if (entry.Group != null && !string.IsNullOrWhiteSpace(entry.Group.GroupId))
            {
                return $"group:{entry.Group.GroupId}";
            }

            return string.Empty;
        }

        private List<DesktopManagerItem> ResolveAppEntryItems(string entryKey)
        {
            if (string.IsNullOrWhiteSpace(entryKey))
            {
                return new List<DesktopManagerItem>();
            }

            if (entryKey.StartsWith("item:", StringComparison.OrdinalIgnoreCase))
            {
                var itemPath = entryKey.Substring(5);
                var item = FindItemByPath(itemPath);
                return item != null ? new List<DesktopManagerItem> { item } : new List<DesktopManagerItem>();
            }

            if (entryKey.StartsWith("group:", StringComparison.OrdinalIgnoreCase))
            {
                var groupId = entryKey.Substring(6);
                return GetActiveAppItems()
                    .Where(item => string.Equals(item.GroupId, groupId, StringComparison.OrdinalIgnoreCase))
                    .OrderBy(item => item.SortOrder)
                    .ThenBy(item => item.Label, StringComparer.CurrentCultureIgnoreCase)
                    .ToList();
            }

            return new List<DesktopManagerItem>();
        }

        private DesktopManagerItem? FindItemByPath(string path)
        {
            if (string.IsNullOrWhiteSpace(path))
            {
                return null;
            }

            return GetActiveAppItems().FirstOrDefault(item =>
                string.Equals(item.Path, path, StringComparison.OrdinalIgnoreCase));
        }

        private DesktopManagerItem? FindAvailableItemByPath(string path)
        {
            if (string.IsNullOrWhiteSpace(path))
            {
                return null;
            }

            return GetAvailableItemsForCategory(_activeCategory).FirstOrDefault(item =>
                string.Equals(item.Path, path, StringComparison.OrdinalIgnoreCase));
        }

        private List<DesktopManagerSelectedEntry> GetSelectedEntriesForCategory(string category, string keyword)
        {
            if (IsAppCategory(category))
            {
                return GetSelectedAppEntries(keyword);
            }

            return ApplySearchFilter(GetSelectedItemsForCategory(category), keyword)
                .Select(item => new DesktopManagerSelectedEntry
                {
                    Item = item,
                    SortKey = item.Label
                })
                .ToList();
        }

        private bool ShowWebConfirmDialog(string title, string message, string confirmLabel, string cancelLabel, Func<bool> onConfirm)
        {
            if (!IsWebViewCategory(_activeCategory) || !IsAppWebViewUsable() || !ManagerPopup.IsOpen)
            {
                return false;
            }

            _webConfirmDialog = new WebConfirmDialogState
            {
                Title = title,
                Message = message,
                ConfirmLabel = confirmLabel,
                CancelLabel = cancelLabel,
                OnConfirm = onConfirm
            };

            PushAppWebViewState();
            return true;
        }

        private static string GetRequiredString(JsonElement payload, string propertyName)
        {
            return payload.ValueKind == JsonValueKind.Object &&
                   payload.TryGetProperty(propertyName, out var property)
                ? property.GetString() ?? string.Empty
                : string.Empty;
        }
    }
}
