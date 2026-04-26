using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using System.Runtime.InteropServices;
using System.Text;
using System.Text.Json;
using System.Diagnostics;
using System.Threading.Tasks;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Controls.Primitives;
using System.Windows.Data;
using System.Windows.Input;
using System.Windows.Interop;
using System.Windows.Media;
using System.Windows.Media.Animation;
using System.Windows.Media.Imaging;
using System.Windows.Media.Effects;
using System.Windows.Threading;
using Forms = System.Windows.Forms;

namespace WidgetContainer.Widgets
{
    public sealed class DesktopManagerItem
    {
        public string Category { get; set; } = "app";
        public string Label { get; set; } = "";
        public string Path { get; set; } = "";
        public string ManagedPath { get; set; } = "";
        public bool RemovedFromDesktop { get; set; }
        public bool IsUserAdded { get; set; }
        public string GroupId { get; set; } = "";
        public string GroupName { get; set; } = "";
        public int SortOrder { get; set; } = 0; // 用于保持位置顺序
    }

    internal sealed class DesktopManagerAppGroup
    {
        public string GroupId { get; init; } = "";
        public string GroupName { get; set; } = "";
        public List<DesktopManagerItem> Items { get; init; } = new();
    }

    internal sealed class DesktopManagerSelectedEntry
    {
        public DesktopManagerItem? Item { get; init; }
        public DesktopManagerAppGroup? Group { get; init; }
        public string SortKey { get; init; } = "";
    }

    internal sealed class DesktopManagerPersistedState
    {
        public List<DesktopManagerItem> SelectedItems { get; set; } = new();
        public List<DesktopManagerItem> DockItems { get; set; } = new();
    }

    /// <summary>
    /// 婵℃鐭傚鎵不閿涘嫭鍊為梺顔哄妺濞嗐垽鏁嶇仦鎯х倒濞撴碍绋撶悮顐ｅ?Dock 闁汇劌瀚、鎴︽閵忕姴寮抽柛娆欑悼椤撴悂鎮堕崱鎰ㄥ亾?
    /// 鐎圭寮堕崸濠囧礉閻樻眹鈧秹鎯勯鑽ょ獥濞寸姴瀛╅、鎴︽閵忋倖顓洪柦妯洪獜缁辨繈鐛捄鍝勮闁革负鍔岄懘濠勭玻濡炴崘鍘柟顓滃灩椤︽煡宕氶悧鍫斀闂傚牜娼块埀?
    /// </summary>
    public partial class DesktopManagerWidgetWindow : WidgetWindow
    {
        [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Auto)]
        private struct SHFILEINFO
        {
            public IntPtr hIcon;
            public int iIcon;
            public uint dwAttributes;

            [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 260)]
            public string szDisplayName;

            [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 80)]
            public string szTypeName;
        }

        [StructLayout(LayoutKind.Sequential)]
        private struct NativePoint
        {
            public int X;
            public int Y;
        }

        [StructLayout(LayoutKind.Sequential)]
        private struct RECT
        {
            public int Left;
            public int Top;
            public int Right;
            public int Bottom;
        }

        [DllImport("Shell32.dll", CharSet = CharSet.Auto)]
        private static extern IntPtr SHGetFileInfo(
            string pszPath,
            uint dwFileAttributes,
            out SHFILEINFO psfi,
            uint cbFileInfo,
            uint uFlags);

        [DllImport("User32.dll", SetLastError = true)]
        private static extern bool DestroyIcon(IntPtr hIcon);

        [DllImport("User32.dll", SetLastError = true)]
        private static extern bool GetCursorPos(out NativePoint point);

        [DllImport("User32.dll", SetLastError = true)]
        private static extern bool GetWindowRect(IntPtr hWnd, out RECT lpRect);

        private const uint ShgfiIcon = 0x000000100;
        private const uint ShgfiLargeIcon = 0x000000000;
        private const uint ShgfiSmallIcon = 0x000000001;
        private const int ItemsPerPage = 40;
        private const string DefaultAppGroupName = "新分组";
        private const string AppItemDragDataFormat = "DesktopManagerAppItemPath";
        private const string PopupAppCollectionMode = "popup";
        private const string DockAppCollectionMode = "dock";

        public override string WidgetType => "desktop_manager";

        private readonly List<DesktopManagerItem> _items = new();
        private readonly List<DesktopManagerItem> _dockItems = new();
        private readonly Dictionary<string, List<DesktopManagerItem>> _availableItemsCache = new(StringComparer.OrdinalIgnoreCase);
        private readonly Dictionary<string, ImageSource?> _iconCache = new(StringComparer.OrdinalIgnoreCase);
        private readonly Dictionary<string, string?> _webIconDataUrlCache = new(StringComparer.OrdinalIgnoreCase);
        private bool _persistedStateLoaded;
        private string _activeCategory = "app";
        private string _activeAppCollectionMode = PopupAppCollectionMode;
        private string _selectedSearchKeyword = "";
        private string _availableSearchKeyword = "";
        private bool _isAppAvailableViewOpen;
        private int _selectedPageIndex;
        private int _availablePageIndex;
        private DesktopManagerItem? _draggedAppItem;
        private Point _dragStartPoint;
        private bool _suppressSelectedCardClick;
        private Popup? _dragPreviewPopup;
        private DispatcherTimer? _dragPreviewTimer;
        private string? _pendingAppGroupEditorId;
        private string? _appWebGroupEditorId;
        private DispatcherTimer? _pageSwitchTimer;
        private int _pendingPageSwitchDirection;
        private bool _isLockingHorizontalCenter;
        private bool _isVerticalDragging;
        private Point _verticalDragStartCursor;
        private double _verticalDragStartTop;
        private bool _openAvailableViewOnPopupOpen;
        private string? _lastOpenedManagedItemPath;
        private DateTime _lastOpenedManagedItemAtUtc = DateTime.MinValue;

        public DesktopManagerWidgetWindow()
        {
            InitializeComponent();
            InitializeAppWebBridge();
            InitializeAppDragPaging();
            Loaded += OnDesktopManagerLoaded;
            RenderDockItems();
        }

        private void OnDesktopManagerLoaded(object sender, RoutedEventArgs e)
        {
            // 使用多个优先级确保居中逻辑在所有初始化完成后执行
            Dispatcher.BeginInvoke(new Action(() =>
            {
                EnsureHorizontalCenter();
            }), DispatcherPriority.Loaded);
            
            // 再次确保，使用更低的优先级
            Dispatcher.BeginInvoke(new Action(() =>
            {
                EnsureHorizontalCenter();
            }), DispatcherPriority.ApplicationIdle);
        }

        private void EnsurePersistedStateLoaded()
        {
            if (_persistedStateLoaded || string.IsNullOrWhiteSpace(WidgetId))
            {
                return;
            }

            _persistedStateLoaded = true;

            try
            {
                var path = GetPersistedStatePath();
                if (!File.Exists(path))
                {
                    return;
                }

                var json = File.ReadAllText(path, Encoding.UTF8);
                var persistedState = DeserializePersistedState(json);
                if (persistedState == null)
                {
                    return;
                }

                _items.Clear();
                _items.AddRange(persistedState.SelectedItems.Where(IsValidItem));
                _dockItems.Clear();
                _dockItems.AddRange(persistedState.DockItems
                    .Where(item => IsValidItem(item) && IsAppCategory(item.Category)));
                var sanitized = SanitizeTrackedItems();
                EnsureSortOrder(_items);
                EnsureSortOrder(_dockItems);
                
                // 初始化 SortOrder：如果没有设置，则按当前顺序分配
                NormalizeAppGroups();
                if (sanitized)
                {
                    SavePersistedState();
                }
                Logger.Info($"[DesktopManager] \u5df2\u52a0\u8f7d {_items.Count} \u4e2a\u5f39\u7a97\u9879\u76ee\u3001{_dockItems.Count} \u4e2a\u5e95\u90e8\u680f\u9879\u76ee");
            }
            catch (Exception ex)
            {
                Logger.Warning($"[DesktopManager] 閻犲洩顕цぐ鍥箰娴ｉ鐣介柛鏍ㄧ墵閸樸倗绱旈绗轰杭閻? {ex.Message}");
            }
        }

        private void SavePersistedState()
        {
            if (string.IsNullOrWhiteSpace(WidgetId))
            {
                return;
            }

            try
            {
                NormalizeAppGroups();
                var path = GetPersistedStatePath();
                var dir = Path.GetDirectoryName(path);
                if (!string.IsNullOrWhiteSpace(dir))
                {
                    Directory.CreateDirectory(dir);
                }

                var json = JsonSerializer.Serialize(new DesktopManagerPersistedState
                {
                    SelectedItems = _items.Select(CloneTrackedItem).ToList(),
                    DockItems = _dockItems.Select(CloneTrackedItem).ToList()
                }, new JsonSerializerOptions
                {
                    WriteIndented = true
                });
                File.WriteAllText(path, json, Encoding.UTF8);
            }
            catch (Exception ex)
            {
                Logger.Warning($"[DesktopManager] 濞ｅ洦绻傞悺銊╁箰娴ｉ鐣介柛鏍ㄧ墵閸樸倗绱旈绗轰杭閻? {ex.Message}");
            }
        }

        private string GetPersistedStatePath()
        {
            var appData = Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData);
            var configDir = Path.Combine(appData, "FlutterTools", "config");
            return Path.Combine(configDir, $"desktop_manager_selected_{SanitizeFileName(WidgetId)}.json");
        }

        private static DesktopManagerPersistedState? DeserializePersistedState(string json)
        {
            if (string.IsNullOrWhiteSpace(json))
            {
                return null;
            }

            using var document = JsonDocument.Parse(json);
            if (document.RootElement.ValueKind == JsonValueKind.Array)
            {
                return new DesktopManagerPersistedState
                {
                    SelectedItems = ParseItems(document.RootElement)
                };
            }

            if (document.RootElement.ValueKind != JsonValueKind.Object)
            {
                return null;
            }

            var selectedItems = TryGetJsonProperty(document.RootElement, "selectedItems", out var selectedItemsElement)
                ? ParseItems(selectedItemsElement)
                : new List<DesktopManagerItem>();
            var dockItems = TryGetJsonProperty(document.RootElement, "dockItems", out var dockItemsElement)
                ? ParseItems(dockItemsElement)
                : new List<DesktopManagerItem>();

            return new DesktopManagerPersistedState
            {
                SelectedItems = selectedItems,
                DockItems = dockItems
            };
        }

        private static DesktopManagerItem CloneTrackedItem(DesktopManagerItem item)
        {
            return new DesktopManagerItem
            {
                Category = item.Category,
                Label = item.Label,
                Path = item.Path,
                ManagedPath = item.ManagedPath,
                RemovedFromDesktop = item.RemovedFromDesktop,
                IsUserAdded = item.IsUserAdded,
                GroupId = item.GroupId,
                GroupName = item.GroupName,
                SortOrder = item.SortOrder
            };
        }

        private static void EnsureSortOrder(List<DesktopManagerItem> items)
        {
            for (var i = 0; i < items.Count; i++)
            {
                if (items[i].SortOrder == 0)
                {
                    items[i].SortOrder = i + 1;
                }
            }
        }

        private static List<Dictionary<string, object>> SerializeItemsForConfig(IEnumerable<DesktopManagerItem> items)
        {
            return items.Select(item => new Dictionary<string, object>
            {
                ["category"] = item.Category,
                ["label"] = item.Label,
                ["path"] = item.Path,
                ["managedPath"] = item.ManagedPath,
                ["removedFromDesktop"] = item.RemovedFromDesktop,
                ["isUserAdded"] = item.IsUserAdded,
                ["groupId"] = item.GroupId,
                ["groupName"] = item.GroupName,
                ["sortOrder"] = item.SortOrder
            }).ToList();
        }

        private static bool IsDockAppCollectionMode(string collectionMode)
        {
            return string.Equals(collectionMode, DockAppCollectionMode, StringComparison.OrdinalIgnoreCase);
        }

        private List<DesktopManagerItem> GetActiveAppItems()
        {
            return IsDockAppCollectionMode(_activeAppCollectionMode) ? _dockItems : _items;
        }

        private List<DesktopManagerItem> GetAllTrackedItems()
        {
            return _items.Concat(_dockItems).ToList();
        }

        private bool RemoveTrackedItem(DesktopManagerItem item)
        {
            var removed = _items.Remove(item);
            removed |= _dockItems.Remove(item);
            if (removed)
            {
                InvalidateAllCaches();
            }

            return removed;
        }

        private List<DesktopManagerItem> GetTargetCollectionForItem(DesktopManagerItem item)
        {
            return IsAppCategory(item.Category) && IsDockAppCollectionMode(_activeAppCollectionMode)
                ? _dockItems
                : _items;
        }

        private string GetManagedStorageRoot()
        {
            var appData = Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData);
            return Path.Combine(appData, "FlutterTools", "desktop_manager_storage", SanitizeFileName(WidgetId));
        }

        private static string SanitizeFileName(string input)
        {
            foreach (var invalidChar in Path.GetInvalidFileNameChars())
            {
                input = input.Replace(invalidChar, '_');
            }

            return string.IsNullOrWhiteSpace(input) ? "default" : input;
        }

        private static bool IsValidItem(DesktopManagerItem? item)
        {
            if (item == null)
            {
                return false;
            }

            return item.Category is "app" or "folder" or "file"
                   && !string.IsNullOrWhiteSpace(item.Label)
                   && !string.IsNullOrWhiteSpace(item.Path);
        }

        private static bool TryNormalizeTrackedItem(DesktopManagerItem? item)
        {
            if (!IsValidItem(item) || item == null)
            {
                return false;
            }

            var hasManagedCopy = !string.IsNullOrWhiteSpace(item.ManagedPath) &&
                                 PathExists(item.ManagedPath);
            var stillExistsOnDesktop = PathExists(item.Path);

            // 桌面管理部件中只允许显示真正托管成功的项目：
            // 已移入托管区，且桌面原位置已经不存在。
            if (!hasManagedCopy || stillExistsOnDesktop)
            {
                return false;
            }

            item.RemovedFromDesktop = true;
            return true;
        }

        private static bool IsSelectedTrackedItem(DesktopManagerItem? item)
        {
            return item != null &&
                   item.IsUserAdded &&
                   TryNormalizeTrackedItem(item);
        }

        private bool SanitizeTrackedItems()
        {
            var changed = SanitizeTrackedItems(_items);
            changed |= SanitizeTrackedItems(_dockItems, appsOnly: true);
            if (!changed)
            {
                return false;
            }

            NormalizeAppGroups();
            InvalidateAllCaches();
            return true;
        }

        private static bool SanitizeTrackedItems(List<DesktopManagerItem> items, bool appsOnly = false)
        {
            var originalCount = items.Count;
            items.RemoveAll(item => !TryNormalizeTrackedItem(item) || (appsOnly && !IsAppCategory(item.Category)));
            return items.Count != originalCount;
        }

        private static string GetLivePath(DesktopManagerItem item)
        {
            if (!string.IsNullOrWhiteSpace(item.ManagedPath) &&
                (File.Exists(item.ManagedPath) || Directory.Exists(item.ManagedPath)))
            {
                return item.ManagedPath;
            }

            return item.Path;
        }

        private void TryLoadItemsFromConfig(Dictionary<string, object> config)
        {
            var loaded = false;

            if (_items.Count == 0 && config.TryGetValue("selectedItems", out var itemsObject))
            {
                var parsedItems = ParseItems(itemsObject);
                if (parsedItems.Count > 0)
                {
                    _items.Clear();
                    _items.AddRange(parsedItems);
                    loaded = true;
                }
            }

            if (_dockItems.Count == 0 && config.TryGetValue("dockItems", out var dockItemsObject))
            {
                var parsedDockItems = ParseItems(dockItemsObject)
                    .Where(item => IsAppCategory(item.Category))
                    .ToList();
                if (parsedDockItems.Count > 0)
                {
                    _dockItems.Clear();
                    _dockItems.AddRange(parsedDockItems);
                    loaded = true;
                }
            }

            if (!loaded)
            {
                return;
            }

            SanitizeTrackedItems();
            EnsureSortOrder(_items);
            EnsureSortOrder(_dockItems);
            NormalizeAppGroups();
            SavePersistedState();
        }

        private static List<DesktopManagerItem> ParseItems(object itemsObject)
        {
            var result = new List<DesktopManagerItem>();

            if (itemsObject is IEnumerable<object> items)
            {
                foreach (var item in items)
                {
                    if (item is Dictionary<string, object> map)
                    {
                        var parsed = ParseItemFromMap(map);
                        if (parsed != null)
                        {
                            result.Add(parsed);
                        }
                    }
                }
            }
            else if (itemsObject is JsonElement jsonElement && jsonElement.ValueKind == JsonValueKind.Array)
            {
                foreach (var element in jsonElement.EnumerateArray())
                {
                    var parsed = ParseItemFromJsonElement(element);
                    if (parsed != null)
                    {
                        result.Add(parsed);
                    }
                }
            }

            return result;
        }

        private static DesktopManagerItem? ParseItemFromMap(Dictionary<string, object> map)
        {
            var item = new DesktopManagerItem
            {
                Category = TryGetMapValue(map, "category")?.ToString() ?? "",
                Label = TryGetMapValue(map, "label")?.ToString() ?? "",
                Path = TryGetMapValue(map, "path")?.ToString() ?? "",
                ManagedPath = TryGetMapValue(map, "managedPath")?.ToString() ?? "",
                RemovedFromDesktop = TryGetMapValue(map, "removedFromDesktop") is { } removed && TryGetBool(removed),
                IsUserAdded = TryGetMapValue(map, "isUserAdded") is { } isUserAdded && TryGetBool(isUserAdded),
                GroupId = TryGetMapValue(map, "groupId")?.ToString() ?? "",
                GroupName = TryGetMapValue(map, "groupName")?.ToString() ?? "",
                SortOrder = TryGetInt(TryGetMapValue(map, "sortOrder"))
            };

            return IsValidItem(item) ? item : null;
        }

        private static DesktopManagerItem? ParseItemFromJsonElement(JsonElement element)
        {
            if (element.ValueKind != JsonValueKind.Object)
            {
                return null;
            }

            var item = new DesktopManagerItem
            {
                Category = TryGetJsonString(element, "category"),
                Label = TryGetJsonString(element, "label"),
                Path = TryGetJsonString(element, "path"),
                ManagedPath = TryGetJsonString(element, "managedPath"),
                RemovedFromDesktop = TryGetJsonBool(element, "removedFromDesktop"),
                IsUserAdded = TryGetJsonBool(element, "isUserAdded"),
                GroupId = TryGetJsonString(element, "groupId"),
                GroupName = TryGetJsonString(element, "groupName"),
                SortOrder = TryGetJsonInt(element, "sortOrder")
            };

            return IsValidItem(item) ? item : null;
        }

        private static object? TryGetMapValue(Dictionary<string, object> map, string key)
        {
            if (map.TryGetValue(key, out var value))
            {
                return value;
            }

            var alternateKey = char.ToUpperInvariant(key[0]) + key[1..];
            return map.TryGetValue(alternateKey, out value) ? value : null;
        }

        private static string TryGetJsonString(JsonElement element, string propertyName)
        {
            return TryGetJsonProperty(element, propertyName, out var property) ? property.GetString() ?? "" : "";
        }

        private static bool TryGetJsonBool(JsonElement element, string propertyName)
        {
            return TryGetJsonProperty(element, propertyName, out var property) &&
                   property.ValueKind is JsonValueKind.True or JsonValueKind.False &&
                   property.GetBoolean();
        }

        private static int TryGetJsonInt(JsonElement element, string propertyName)
        {
            return TryGetJsonProperty(element, propertyName, out var property) && property.TryGetInt32(out var value)
                ? value
                : 0;
        }

        private static bool TryGetJsonProperty(JsonElement element, string propertyName, out JsonElement property)
        {
            if (element.TryGetProperty(propertyName, out property))
            {
                return true;
            }

            var alternatePropertyName = char.ToUpperInvariant(propertyName[0]) + propertyName[1..];
            return element.TryGetProperty(alternatePropertyName, out property);
        }

        private static int TryGetInt(object? value)
        {
            return value switch
            {
                int intValue => intValue,
                long longValue when longValue is >= int.MinValue and <= int.MaxValue => (int)longValue,
                JsonElement jsonElement when jsonElement.TryGetInt32(out var jsonValue) => jsonValue,
                string stringValue when int.TryParse(stringValue, out var parsed) => parsed,
                _ => 0
            };
        }

        private static bool TryGetBool(object value)
        {
            return value switch
            {
                bool boolValue => boolValue,
                string stringValue when bool.TryParse(stringValue, out var parsed) => parsed,
                _ => false
            };
        }

        private void NormalizeAppGroups()
        {
            NormalizeAppGroups(_items);
            NormalizeAppGroups(_dockItems);
        }

        private static void NormalizeAppGroups(List<DesktopManagerItem> trackedItems)
        {
            var appItems = trackedItems
                .Where(item => IsAppCategory(item.Category))
                .ToList();

            foreach (var item in appItems.Where(item => string.IsNullOrWhiteSpace(item.GroupId)))
            {
                item.GroupId = "";
                item.GroupName = "";
            }

            var groups = appItems
                .Where(item => !string.IsNullOrWhiteSpace(item.GroupId))
                .GroupBy(item => item.GroupId, StringComparer.OrdinalIgnoreCase)
                .ToList();

            foreach (var group in groups)
            {
                var normalizedName = group
                    .Select(item => item.GroupName?.Trim())
                    .FirstOrDefault(name => !string.IsNullOrWhiteSpace(name))
                    ?? DefaultAppGroupName;

                if (group.Count() < 2)
                {
                    foreach (var item in group)
                    {
                        item.GroupId = "";
                        item.GroupName = "";
                    }

                    continue;
                }

                foreach (var item in group)
                {
                    item.GroupName = normalizedName;
                }
            }
        }

        private static string CreateAppGroupId()
        {
            return $"app-group-{Guid.NewGuid():N}";
        }

        private static string GetNormalizedGroupName(string? groupName)
        {
            var trimmed = groupName?.Trim();
            return string.IsNullOrWhiteSpace(trimmed) ? DefaultAppGroupName : trimmed;
        }

        private static bool IsGroupedApp(DesktopManagerItem item)
        {
            return IsAppCategory(item.Category) && !string.IsNullOrWhiteSpace(item.GroupId);
        }

        private List<DesktopManagerAppGroup> GetAppGroups()
        {
            return GetAppGroups(GetActiveAppItems());
        }

        private List<DesktopManagerAppGroup> GetAppGroups(List<DesktopManagerItem> trackedItems)
        {
            NormalizeAppGroups(trackedItems);

            return trackedItems
                .Where(IsGroupedApp)
                .GroupBy(item => item.GroupId, StringComparer.OrdinalIgnoreCase)
                .Select(group => new DesktopManagerAppGroup
                {
                    GroupId = group.Key ?? "",
                    GroupName = GetNormalizedGroupName(group.First().GroupName),
                    Items = group
                        .OrderBy(item => item.Label, StringComparer.CurrentCultureIgnoreCase)
                        .ToList()
                })
                .OrderBy(group => group.GroupName, StringComparer.CurrentCultureIgnoreCase)
                .ToList();
        }

        private DesktopManagerAppGroup? GetAppGroupById(string groupId)
        {
            if (string.IsNullOrWhiteSpace(groupId))
            {
                return null;
            }

            return GetAppGroups().FirstOrDefault(group =>
                string.Equals(group.GroupId, groupId, StringComparison.OrdinalIgnoreCase));
        }

        private static bool MatchesItemSearch(DesktopManagerItem item, string term)
        {
            return item.Label.Contains(term, StringComparison.CurrentCultureIgnoreCase) ||
                   Path.GetFileNameWithoutExtension(item.Path).Contains(term, StringComparison.CurrentCultureIgnoreCase) ||
                   Path.GetFileName(item.Path).Contains(term, StringComparison.CurrentCultureIgnoreCase);
        }

        private List<DesktopManagerSelectedEntry> GetSelectedAppEntries(string keyword)
        {
            return GetSelectedAppEntries(GetActiveAppItems(), keyword);
        }

        private List<DesktopManagerSelectedEntry> GetSelectedAppEntries(List<DesktopManagerItem> trackedItems, string keyword)
        {
            NormalizeAppGroups(trackedItems);

            var term = keyword?.Trim() ?? "";
            var standaloneApps = trackedItems
                .Where(item => IsAppCategory(item.Category) && !IsGroupedApp(item) && IsSelectedTrackedItem(item))
                .Where(item => string.IsNullOrWhiteSpace(term) || MatchesItemSearch(item, term))
                .Select(item => new DesktopManagerSelectedEntry
                {
                    Item = item,
                    SortKey = item.Label
                });

            var groups = GetAppGroups(trackedItems)
                .Where(group => group.Items.All(IsSelectedTrackedItem))
                .Where(group =>
                    string.IsNullOrWhiteSpace(term) ||
                    group.GroupName.Contains(term, StringComparison.CurrentCultureIgnoreCase) ||
                    group.Items.Any(item => MatchesItemSearch(item, term)))
                .Select(group => new DesktopManagerSelectedEntry
                {
                    Group = group,
                    SortKey = group.GroupName
                });

            // 使用 SortOrder 排序，如果 SortOrder 相同则按标签名称排序
            return standaloneApps
                .Concat(groups)
                .OrderBy(entry => 
                {
                    if (entry.Item != null) return entry.Item.SortOrder;
                    if (entry.Group != null) return entry.Group.Items.Min(item => item.SortOrder);
                    return 0;
                })
                .ThenBy(entry => entry.SortKey, StringComparer.CurrentCultureIgnoreCase)
                .ToList();
        }

        private void RenderDockItems()
        {
            DockItemsPanel.Children.Clear();
            DockItemsPanel.Children.Add(CreateManagerButton("app"));
            DockItemsPanel.Children.Add(CreateManagerButton("folder"));
            DockItemsPanel.Children.Add(CreateManagerButton("file"));
            DockItemsPanel.Children.Add(CreateQuickAddButton());

            var selectedEntries = GetSelectedAppEntries(_dockItems, "");
            if (selectedEntries.Count > 0)
            {
                DockItemsPanel.Children.Add(CreateDockSeparator());
            }

            foreach (var entry in selectedEntries)
            {
                if (entry.Item != null)
                {
                    DockItemsPanel.Children.Add(CreateDockAppButton(entry.Item));
                    continue;
                }

                if (entry.Group != null)
                {
                    DockItemsPanel.Children.Add(CreateDockAppGroupButton(entry.Group));
                }
            }
        }

        private UIElement CreateManagerButton(string category)
        {
            var button = CreateDockButton(
                CreateGlyphIcon(GetCategoryIcon(category), 22),
                GetCategoryLabel(category),
                category,
                72,
                90);

            button.ToolTip = $"\u7ba1\u7406{GetCategoryLabel(category)}";
            button.Click += (_, _) => ToggleManagerPopup(category, PopupAppCollectionMode);
            return button;
        }

        private UIElement CreateQuickAddButton()
        {
            var button = CreateDockButton(
                CreateGlyphIcon("\uE710", 21),
                "\u6dfb\u52a0",
                "app",
                72,
                90);

            button.ToolTip = "\u5c06\u5e94\u7528\u6dfb\u52a0\u5230\u8fd9\u4e2a\u5e94\u7528\u575e";
            button.Click += (_, _) =>
            {
                ToggleManagerPopup(
                    "app",
                    DockAppCollectionMode,
                    openAvailableView: true);
            };
            return button;
        }

        private UIElement CreateDockAppButton(DesktopManagerItem item)
        {
            var button = CreateDockButton(
                CreateItemIconElement(item, 24, false),
                item.Label,
                item.Category,
                72,
                90);

            button.ToolTip = $"\u6253\u5f00 {item.Label}";
            button.Click += (_, _) => OpenManagedItem(item);

            var root = new Grid();
            root.Children.Add(button);

            var restoreButton = CreateDockRestoreButton(item);
            Panel.SetZIndex(restoreButton, 1);
            root.Children.Add(restoreButton);
            return root;
        }

        private UIElement CreateDockAppGroupButton(DesktopManagerAppGroup group)
        {
            var button = CreateDockButton(
                CreateDockGroupIcon(group),
                GetNormalizedGroupName(group.GroupName),
                "app",
                72,
                90);

            button.ToolTip = $"\u6253\u5f00\u5e94\u7528\u7ec4 {GetNormalizedGroupName(group.GroupName)}";
            button.Click += (_, _) => OpenAppGroupEditor(group.GroupId);
            return button;
        }

        private UIElement CreateDockGroupIcon(DesktopManagerAppGroup group)
        {
            var previewGrid = new UniformGrid
            {
                Rows = 2,
                Columns = 2,
                Width = 28,
                Height = 28,
                HorizontalAlignment = HorizontalAlignment.Center,
                VerticalAlignment = VerticalAlignment.Center
            };

            foreach (var item in group.Items.Take(4))
            {
                previewGrid.Children.Add(CreateDockGroupPreviewTile(item));
            }

            for (var i = group.Items.Count; i < 4; i++)
            {
                previewGrid.Children.Add(new Border
                {
                    Margin = new Thickness(1.5),
                    CornerRadius = new CornerRadius(4),
                    Background = new SolidColorBrush(Color.FromArgb(22, 255, 255, 255)),
                    BorderBrush = new SolidColorBrush(Color.FromArgb(28, 255, 255, 255)),
                    BorderThickness = new Thickness(1)
                });
            }

            return previewGrid;
        }

        private UIElement CreateDockGroupPreviewTile(DesktopManagerItem item)
        {
            return new Border
            {
                Margin = new Thickness(1.5),
                Padding = new Thickness(2),
                CornerRadius = new CornerRadius(4),
                Background = new SolidColorBrush(Color.FromArgb(34, 255, 255, 255)),
                BorderBrush = new SolidColorBrush(Color.FromArgb(36, 255, 255, 255)),
                BorderThickness = new Thickness(1),
                Child = CreateItemIconElement(item, 11, true)
            };
        }

        private UIElement CreateDockSeparator()
        {
            return new Border
            {
                Width = 1,
                Height = 56,
                Margin = new Thickness(10, 0, 12, 0),
                VerticalAlignment = VerticalAlignment.Center,
                Background = new SolidColorBrush(Color.FromArgb(42, 255, 255, 255)),
                BorderBrush = new SolidColorBrush(Color.FromArgb(18, 255, 255, 255)),
                BorderThickness = new Thickness(1)
            };
        }

        private Button CreateDockRestoreButton(DesktopManagerItem item)
        {
            var restoreButton = new Button
            {
                Width = 22,
                Height = 22,
                HorizontalAlignment = HorizontalAlignment.Right,
                VerticalAlignment = VerticalAlignment.Top,
                Margin = new Thickness(0, 4, 6, 0),
                Padding = new Thickness(0),
                Cursor = Cursors.Hand,
                Background = Brushes.Transparent,
                BorderBrush = Brushes.Transparent,
                BorderThickness = new Thickness(0),
                Focusable = false,
                FocusVisualStyle = null,
                ToolTip = "\u6062\u590d\u5230\u684c\u9762"
            };

            restoreButton.Content = new Border
            {
                CornerRadius = new CornerRadius(11),
                Background = new SolidColorBrush(Color.FromArgb(76, 10, 14, 22)),
                BorderBrush = new SolidColorBrush(Color.FromArgb(56, 255, 255, 255)),
                BorderThickness = new Thickness(1),
                Child = CreateGlyphIcon("\uE72C", 10)
            };

            restoreButton.Click += (_, e) =>
            {
                e.Handled = true;
                RestoreItemToDesktop(item);
            };

            return restoreButton;
        }

        private Button CreateDockButton(UIElement iconElement, string labelText, string category, double buttonWidth, double buttonHeight)
        {
            var accentColor = GetCategoryAccentColor(category);
            var iconPlate = new Border
            {
                Width = 42,
                Height = 42,
                CornerRadius = new CornerRadius(14),
                Background = new LinearGradientBrush(
                    Color.FromArgb(64, accentColor.R, accentColor.G, accentColor.B),
                    Color.FromArgb(24, 255, 255, 255),
                    new Point(0, 0),
                    new Point(1, 1)),
                BorderBrush = new SolidColorBrush(Color.FromArgb(52, 255, 255, 255)),
                BorderThickness = new Thickness(1),
                HorizontalAlignment = HorizontalAlignment.Center,
                Child = iconElement
            };

            var label = new TextBlock
            {
                Text = labelText,
                Foreground = Brushes.White,
                FontSize = 12,
                FontWeight = FontWeights.SemiBold,
                FontFamily = new FontFamily("Microsoft YaHei UI"),
                TextTrimming = TextTrimming.CharacterEllipsis,
                Width = buttonWidth - 10,
                HorizontalAlignment = HorizontalAlignment.Center,
                TextAlignment = TextAlignment.Center,
                Margin = new Thickness(0, 10, 0, 0),
                IsHitTestVisible = false
            };

            var stack = new StackPanel
            {
                Width = buttonWidth - 8,
                Orientation = Orientation.Vertical,
                HorizontalAlignment = HorizontalAlignment.Center,
                VerticalAlignment = VerticalAlignment.Center
            };
            stack.Children.Add(iconPlate);
            stack.Children.Add(label);

            var button = new Button
            {
                Content = stack,
                Margin = new Thickness(3, 0, 3, 0),
                Width = buttonWidth,
                Height = buttonHeight,
                Padding = new Thickness(6, 8, 6, 6),
                Cursor = Cursors.Hand,
                Background = Brushes.Transparent,
                Foreground = Brushes.White,
                BorderBrush = Brushes.Transparent,
                BorderThickness = new Thickness(0),
                Focusable = false,
                FocusVisualStyle = null,
                HorizontalAlignment = HorizontalAlignment.Left,
                VerticalAlignment = VerticalAlignment.Center,
                Template = CreateFlatDockButtonTemplate()
            };

            button.MouseEnter += (_, _) =>
            {
                iconPlate.Background = new LinearGradientBrush(
                    new GradientStopCollection
                    {
                        new GradientStop(Color.FromArgb(86, accentColor.R, accentColor.G, accentColor.B), 0.0),
                        new GradientStop(Color.FromArgb(38, 255, 255, 255), 1.0)
                    },
                    new Point(0, 0),
                    new Point(1, 1));
                iconPlate.BorderBrush = new SolidColorBrush(Color.FromArgb(78, 255, 255, 255));
                iconPlate.Effect = new DropShadowEffect
                {
                    Color = Color.FromArgb(120, accentColor.R, accentColor.G, accentColor.B),
                    BlurRadius = 16,
                    ShadowDepth = 0,
                    Opacity = 0.35
                };
                label.Foreground = new SolidColorBrush(Color.FromArgb(255, 255, 255, 255));
            };

            button.MouseLeave += (_, _) =>
            {
                iconPlate.Background = new LinearGradientBrush(
                    Color.FromArgb(64, accentColor.R, accentColor.G, accentColor.B),
                    Color.FromArgb(24, 255, 255, 255),
                    new Point(0, 0),
                    new Point(1, 1));
                iconPlate.BorderBrush = new SolidColorBrush(Color.FromArgb(52, 255, 255, 255));
                iconPlate.Effect = null;
                label.Foreground = Brushes.White;
            };

            button.PreviewMouseLeftButtonDown += (_, _) =>
            {
                iconPlate.Background = new LinearGradientBrush(
                    Color.FromArgb(104, accentColor.R, accentColor.G, accentColor.B),
                    Color.FromArgb(48, 255, 255, 255),
                    new Point(0, 0),
                    new Point(1, 1));
            };

            button.PreviewMouseLeftButtonUp += (_, _) =>
            {
                if (button.IsMouseOver)
                {
                    iconPlate.Background = new LinearGradientBrush(
                        new GradientStopCollection
                        {
                            new GradientStop(Color.FromArgb(86, accentColor.R, accentColor.G, accentColor.B), 0.0),
                            new GradientStop(Color.FromArgb(38, 255, 255, 255), 1.0)
                        },
                        new Point(0, 0),
                        new Point(1, 1));
                }
            };

            return button;
        }

        private static ControlTemplate CreateFlatDockButtonTemplate()
        {
            var template = new ControlTemplate(typeof(Button));

            var presenter = new FrameworkElementFactory(typeof(ContentPresenter));
            presenter.SetValue(HorizontalAlignmentProperty, HorizontalAlignment.Center);
            presenter.SetValue(VerticalAlignmentProperty, VerticalAlignment.Center);
            presenter.SetValue(ContentPresenter.RecognizesAccessKeyProperty, true);
            presenter.SetBinding(ContentPresenter.ContentProperty, new Binding(nameof(Content))
            {
                RelativeSource = RelativeSource.TemplatedParent
            });
            presenter.SetBinding(ContentPresenter.ContentTemplateProperty, new Binding(nameof(ContentTemplate))
            {
                RelativeSource = RelativeSource.TemplatedParent
            });
            presenter.SetBinding(FrameworkElement.MarginProperty, new Binding(nameof(Padding))
            {
                RelativeSource = RelativeSource.TemplatedParent
            });

            var root = new FrameworkElementFactory(typeof(Border));
            root.SetValue(Border.BackgroundProperty, Brushes.Transparent);
            root.AppendChild(presenter);

            template.VisualTree = root;
            return template;
        }

        private static TextBlock CreateGlyphIcon(string glyph, double size)
        {
            return new TextBlock
            {
                Text = glyph,
                FontFamily = new FontFamily("Segoe MDL2 Assets"),
                FontSize = size,
                Foreground = new SolidColorBrush(Color.FromArgb(208, 255, 255, 255)),
                HorizontalAlignment = HorizontalAlignment.Center,
                VerticalAlignment = VerticalAlignment.Center,
                IsHitTestVisible = false
            };
        }

        private static Color GetCategoryAccentColor(string category)
        {
            return category switch
            {
                "app" => Color.FromRgb(96, 182, 255),
                "folder" => Color.FromRgb(118, 212, 186),
                "file" => Color.FromRgb(255, 193, 106),
                _ => Color.FromRgb(180, 200, 255)
            };
        }

        private void OpenManagerPopup(string category, bool openAvailableView = false, string appCollectionMode = PopupAppCollectionMode)
        {
            _activeCategory = category;
            _activeAppCollectionMode = IsAppCategory(category) ? appCollectionMode : PopupAppCollectionMode;
            InvalidateAvailableItemsCache(category);
            _selectedSearchKeyword = "";
            _availableSearchKeyword = "";
            _isAppAvailableViewOpen = false;
            _openAvailableViewOnPopupOpen = openAvailableView;
            _appWebGroupEditorId = null;
            SelectedSearchTextBox.Text = "";
            AvailableSearchTextBox.Text = "";
            UpdateManagerPopupPlacement();
            PopupTitleText.Text = GetCategoryLabel(category);
            RestoreAllButton.ToolTip = $"\u5168\u90e8\u6062\u590d{GetCategoryLabel(category)}";
            AddItemButton.ToolTip = $"\u6dfb\u52a0{GetCategoryLabel(category)}";
            AddAllButton.ToolTip = $"\u5168\u90e8\u6dfb\u52a0{GetCategoryLabel(category)}";
            AddItemButton.Visibility = Visibility.Visible;
            RestoreAllButton.Visibility = Visibility.Visible;
            AddAllButton.Visibility = Visibility.Visible;
            AvailableTitleText.Text = GetAvailableTitle(category);
            UpdateCategoryPanelMetrics();
            _selectedPageIndex = 0;
            _availablePageIndex = 0;
            OpenAppManagerPopupAsync();
        }

        private void ToggleManagerPopup(
            string category,
            string appCollectionMode = PopupAppCollectionMode,
            bool openAvailableView = false)
        {
            var normalizedMode = IsAppCategory(category) ? appCollectionMode : PopupAppCollectionMode;
            var isSameCategory = string.Equals(_activeCategory, category, StringComparison.OrdinalIgnoreCase);
            var isSameMode = string.Equals(_activeAppCollectionMode, normalizedMode, StringComparison.OrdinalIgnoreCase);
            var isSameView = !openAvailableView || _isAppAvailableViewOpen;

            if (ManagerPopup.IsOpen && isSameCategory && isSameMode && isSameView)
            {
                CloseManagerPopup();
                return;
            }

            OpenManagerPopup(
                category,
                openAvailableView: openAvailableView,
                appCollectionMode: normalizedMode);
        }

        private void UpdateManagerPopupPlacement()
        {
            if (ManagerPopup == null || ContentBorder == null || PopupRootBorder == null)
            {
                return;
            }

            ManagerPopup.PlacementTarget = ContentBorder;
            var popupWidth = PopupRootBorder.Width;
            var hostWidth = ContentBorder.ActualWidth;
            var centeredOffset = hostWidth > 0 ? (hostWidth - popupWidth) / 2d : 0d;
            ManagerPopup.HorizontalOffset = centeredOffset;
            ManagerPopup.VerticalOffset = -18d;
        }

        private void OnManagerPopupOpened(object sender, EventArgs e)
        {
            EnsureHorizontalCenter();
            Dispatcher.BeginInvoke(new Action(UpdateManagerPopupPlacement), DispatcherPriority.Loaded);
        }

        private void OnManagerPopupClosed(object sender, EventArgs e)
        {
            if (_isAppWebViewWarmupPopupOpen)
            {
                return;
            }

            _isAppAvailableViewOpen = false;
            _appWebGroupEditorId = null;
            ApplyPopupInteractionState(true);
            ShowAvailableSection(false);
        }

        private void CloseManagerPopup()
        {
            _isAppAvailableViewOpen = false;
            _appWebGroupEditorId = null;
            ApplyPopupInteractionState(true);
            ShowAvailableSection(false);
            ManagerPopup.IsOpen = false;
        }

        private void RenderSelectedItems()
        {
            // 应用 / 文件夹 / 文件类别统一使用 WebView2
            if (AppWebViewHost != null)
            {
                TryRenderItemsInWebView();
                return;
            }

            // 对于文件夹和文件类别，使用原生视图
            SelectedItemsPanel.Children.Clear();

            var allSelectedItems = GetSelectedItemsForCategory(_activeCategory);
            var selectedEntries = ApplySearchFilter(allSelectedItems, _selectedSearchKeyword)
                .Select(item => new DesktopManagerSelectedEntry
                {
                    Item = item,
                    SortKey = item.Label
                })
                .ToList();
            var totalPages = Math.Max(1, (int)Math.Ceiling(selectedEntries.Count / (double)ItemsPerPage));
            _selectedPageIndex = Math.Clamp(_selectedPageIndex, 0, totalPages - 1);
            var pageEntries = selectedEntries
                .Skip(_selectedPageIndex * ItemsPerPage)
                .Take(ItemsPerPage)
                .ToList();

            if (allSelectedItems.Count == 0)
            {
                SelectedEmptyText.Text = "\u6682\u65e0\u9879\u76ee";
            }
            else if (selectedEntries.Count == 0 && !string.IsNullOrWhiteSpace(_selectedSearchKeyword))
            {
                SelectedEmptyText.Text = $"\u672a\u627e\u5230\u300c{_selectedSearchKeyword}\u300d\u76f8\u5173\u9879\u76ee";
            }
            else
            {
                SelectedEmptyText.Text = $"\u5df2\u6dfb\u52a0 {allSelectedItems.Count} \u4e2a{GetCategoryLabel(_activeCategory)}";
            }

            SelectedPagerPanel.Visibility = selectedEntries.Count > ItemsPerPage ? Visibility.Visible : Visibility.Collapsed;
            SelectedPageText.Text = $"{_selectedPageIndex + 1} / {totalPages}";
            SelectedPrevPageButton.IsEnabled = _selectedPageIndex > 0;
            SelectedNextPageButton.IsEnabled = _selectedPageIndex < totalPages - 1;

            foreach (var entry in pageEntries)
            {
                if (entry.Item != null)
                {
                    SelectedItemsPanel.Children.Add(CreateSelectedCard(entry.Item));
                }
            }

            UpdateActionButtons();
        }

        private List<DesktopManagerItem> GetSelectedItemsForCategory(string category)
        {
            var trackedItems = IsAppCategory(category) ? GetActiveAppItems() : _items;
            return trackedItems
                .Where(item => string.Equals(item.Category, category, StringComparison.OrdinalIgnoreCase))
                .Where(item => !IsAppCategory(category) || IsSelectedTrackedItem(item))
                .OrderBy(item => item.Label, StringComparer.CurrentCultureIgnoreCase)
                .ToList();
        }

        private void UpdateCategoryPanelMetrics()
        {
            var metrics = GetCardMetrics(_activeCategory);
            var rowHeight = metrics.Height + metrics.Margin.Top + metrics.Margin.Bottom;
            var targetRows = 5d;
            var targetViewport = rowHeight * targetRows;

            var popupMaxHeight = PopupRootBorder.MaxHeight;
            var popupPadding = PopupRootBorder.Padding.Top + PopupRootBorder.Padding.Bottom;
            var toolbarHeight = 42d;
            var sectionTopMargin = 16d;
            var sectionHeaderHeight = 44d;
            var selectedMaxViewport = Math.Max(320d, popupMaxHeight - popupPadding - toolbarHeight - sectionTopMargin - sectionHeaderHeight);
            var availableSectionPadding = AvailableSectionBorder.Padding.Top + AvailableSectionBorder.Padding.Bottom;
            var availableMaxViewport = Math.Max(300d, selectedMaxViewport - availableSectionPadding);

            SelectedItemsScrollViewer.Height = Math.Min(targetViewport, selectedMaxViewport);
            AvailableItemsScrollViewer.Height = Math.Min(targetViewport, availableMaxViewport);
            AppWebViewHost.Height = Math.Min(popupMaxHeight - popupPadding, toolbarHeight + sectionTopMargin + selectedMaxViewport);
            SyncAppWebViewLayout();
            UpdateManagerPopupPlacement();
        }

        private static bool IsAppCategory(string category)
        {
            return string.Equals(category, "app", StringComparison.OrdinalIgnoreCase);
        }

        private static (double Width, double Height, double IconSize, double LabelWidth, double LabelTopMargin, CornerRadius Radius, Thickness Padding, Thickness Margin)
            GetCardMetrics(string category)
        {
            if (IsAppCategory(category))
            {
                return (
                    88,
                    96,
                    26,
                    70,
                    7,
                    new CornerRadius(18),
                    new Thickness(8, 8, 8, 8),
                    new Thickness(3, 3, 5, 9));
            }

            return (
                82,
                94,
                28,
                58,
                8,
                new CornerRadius(16),
                new Thickness(8),
                new Thickness(0, 0, 8, 8));
        }

        private static Brush CreateCardBackground(string category, bool isSelectedCard)
        {
            if (IsAppCategory(category))
            {
                return new LinearGradientBrush(
                    new GradientStopCollection
                    {
                        new GradientStop(Color.FromArgb(isSelectedCard ? (byte)72 : (byte)58, 255, 255, 255), 0.0),
                        new GradientStop(Color.FromArgb(isSelectedCard ? (byte)34 : (byte)28, 255, 255, 255), 0.45),
                        new GradientStop(Color.FromArgb(isSelectedCard ? (byte)18 : (byte)14, 180, 210, 255), 1.0)
                    },
                    new Point(0, 0),
                    new Point(1, 1));
            }

            return new SolidColorBrush(Color.FromArgb(
                isSelectedCard ? (byte)24 : (byte)22,
                255,
                255,
                255));
        }

        private static Brush CreateCardBorderBrush(string category, bool isSelectedCard)
        {
            if (IsAppCategory(category))
            {
                return new LinearGradientBrush(
                    new GradientStopCollection
                    {
                        new GradientStop(Color.FromArgb(isSelectedCard ? (byte)78 : (byte)68, 255, 255, 255), 0.0),
                        new GradientStop(Color.FromArgb(isSelectedCard ? (byte)44 : (byte)36, 210, 228, 255), 1.0)
                    },
                    new Point(0, 0),
                    new Point(1, 1));
            }

            return new SolidColorBrush(Color.FromArgb(28, 255, 255, 255));
        }

        private static Effect? CreateCardShadow(string category, bool isSelectedCard)
        {
            if (!IsAppCategory(category))
            {
                return null;
            }

            return new DropShadowEffect
            {
                Color = isSelectedCard ? Color.FromArgb(160, 6, 12, 24) : Color.FromArgb(110, 0, 0, 0),
                BlurRadius = isSelectedCard ? 26 : 20,
                ShadowDepth = 0,
                Direction = 270,
                Opacity = isSelectedCard ? 0.38 : 0.24
            };
        }

        private static Border CreateCardSheenOverlay(string category, CornerRadius radius)
        {
            return new Border
            {
                IsHitTestVisible = false
            };
        }

        private static Border CreateCardGlowOverlay(string category, CornerRadius radius, bool isSelectedCard)
        {
            return new Border
            {
                IsHitTestVisible = false,
                Opacity = 0
            };
        }

        private static void AnimateDouble(DependencyObject target, DependencyProperty property, double to, double milliseconds)
        {
            var animation = new DoubleAnimation
            {
                To = to,
                Duration = TimeSpan.FromMilliseconds(milliseconds),
                EasingFunction = new CubicEase { EasingMode = EasingMode.EaseOut }
            };

            if (target is Animatable animatable)
            {
                animatable.BeginAnimation(property, animation);
            }
        }

        private static void ApplyInteractiveCardBehavior(Border card, Border glowOverlay, string category, bool isSelectedCard)
        {
            if (!IsAppCategory(category))
            {
                return;
            }

            var scaleTransform = new ScaleTransform(1, 1);
            var translateTransform = new TranslateTransform(0, 0);
            var transformGroup = new TransformGroup();
            transformGroup.Children.Add(scaleTransform);
            transformGroup.Children.Add(translateTransform);

            card.RenderTransformOrigin = new Point(0.5, 0.5);
            card.RenderTransform = transformGroup;

            var restGlowOpacity = isSelectedCard ? 0.28 : 0.14;
            var hoverGlowOpacity = isSelectedCard ? 0.92 : 0.82;
            var shadow = card.Effect as DropShadowEffect;
            var restShadowOpacity = isSelectedCard ? 0.38 : 0.24;
            var hoverShadowOpacity = isSelectedCard ? 0.52 : 0.38;
            var restBlurRadius = isSelectedCard ? 26 : 20;
            var hoverBlurRadius = isSelectedCard ? 32 : 26;

            card.MouseEnter += (_, _) =>
            {
                AnimateDouble(scaleTransform, ScaleTransform.ScaleXProperty, 1.035, 180);
                AnimateDouble(scaleTransform, ScaleTransform.ScaleYProperty, 1.035, 180);
                AnimateDouble(translateTransform, TranslateTransform.YProperty, -4, 180);
                AnimateDouble(glowOverlay, UIElement.OpacityProperty, hoverGlowOpacity, 180);

                if (shadow != null)
                {
                    AnimateDouble(shadow, DropShadowEffect.OpacityProperty, hoverShadowOpacity, 180);
                    AnimateDouble(shadow, DropShadowEffect.BlurRadiusProperty, hoverBlurRadius, 180);
                }
            };

            card.MouseLeave += (_, _) =>
            {
                AnimateDouble(scaleTransform, ScaleTransform.ScaleXProperty, 1, 180);
                AnimateDouble(scaleTransform, ScaleTransform.ScaleYProperty, 1, 180);
                AnimateDouble(translateTransform, TranslateTransform.YProperty, 0, 180);
                AnimateDouble(glowOverlay, UIElement.OpacityProperty, restGlowOpacity, 180);

                if (shadow != null)
                {
                    AnimateDouble(shadow, DropShadowEffect.OpacityProperty, restShadowOpacity, 180);
                    AnimateDouble(shadow, DropShadowEffect.BlurRadiusProperty, restBlurRadius, 180);
                }
            };

            card.MouseLeftButtonDown += (_, _) =>
            {
                AnimateDouble(scaleTransform, ScaleTransform.ScaleXProperty, 0.985, 90);
                AnimateDouble(scaleTransform, ScaleTransform.ScaleYProperty, 0.985, 90);
                AnimateDouble(translateTransform, TranslateTransform.YProperty, -1, 90);
            };

            card.MouseLeftButtonUp += (_, _) =>
            {
                AnimateDouble(scaleTransform, ScaleTransform.ScaleXProperty, 1.035, 120);
                AnimateDouble(scaleTransform, ScaleTransform.ScaleYProperty, 1.035, 120);
                AnimateDouble(translateTransform, TranslateTransform.YProperty, -4, 120);
            };

            glowOverlay.Opacity = restGlowOpacity;
        }

        private UIElement CreateCardIconElement(DesktopManagerItem item, string category, double iconSize)
        {
            if (!IsAppCategory(category))
            {
                return CreateItemIconElement(item, iconSize, false);
            }

            return CreateItemIconElement(item, iconSize + 8, false);
        }

        private Button CreateRestoreButton(DesktopManagerItem item, string category)
        {
            var restoreButton = new Button
            {
                Width = IsAppCategory(category) ? 26 : 18,
                Height = IsAppCategory(category) ? 26 : 18,
                HorizontalAlignment = HorizontalAlignment.Right,
                VerticalAlignment = VerticalAlignment.Top,
                Margin = IsAppCategory(category) ? new Thickness(0, 2, 2, 0) : new Thickness(0),
                Padding = new Thickness(0),
                Cursor = Cursors.Hand,
                Background = Brushes.Transparent,
                BorderBrush = Brushes.Transparent,
                ToolTip = "\u6062\u590d\u5230\u684c\u9762"
            };

            restoreButton.Content = new Border
            {
                CornerRadius = new CornerRadius(IsAppCategory(category) ? 13 : 9),
                Background = new SolidColorBrush(Color.FromArgb(IsAppCategory(category) ? (byte)56 : (byte)42, 10, 14, 22)),
                BorderBrush = new SolidColorBrush(Color.FromArgb(IsAppCategory(category) ? (byte)64 : (byte)40, 255, 255, 255)),
                BorderThickness = new Thickness(1),
                Child = CreateGlyphIcon("\uE72C", IsAppCategory(category) ? 11 : 10)
            };
            restoreButton.Click += (_, _) => RestoreItemToDesktop(item);
            return restoreButton;
        }

        private UIElement CreateItemCard(DesktopManagerItem item, bool isSelectedCard)
        {
            var metrics = GetCardMetrics(item.Category);
            var border = new Border
            {
                Width = metrics.Width,
                Height = metrics.Height,
                Margin = metrics.Margin,
                Padding = metrics.Padding,
                CornerRadius = metrics.Radius,
                Background = CreateCardBackground(item.Category, isSelectedCard),
                BorderBrush = CreateCardBorderBrush(item.Category, isSelectedCard),
                BorderThickness = new Thickness(1),
                Effect = CreateCardShadow(item.Category, isSelectedCard),
                SnapsToDevicePixels = true,
                HorizontalAlignment = HorizontalAlignment.Center,
                VerticalAlignment = VerticalAlignment.Center
            };

            var root = new Grid();
            var glowOverlay = CreateCardGlowOverlay(item.Category, metrics.Radius, isSelectedCard);
            root.Children.Add(glowOverlay);
            root.Children.Add(CreateCardSheenOverlay(item.Category, metrics.Radius));

            var panel = new StackPanel
            {
                Orientation = Orientation.Vertical,
                HorizontalAlignment = HorizontalAlignment.Center,
                VerticalAlignment = VerticalAlignment.Center
            };

            panel.Children.Add(CreateCardIconElement(item, item.Category, metrics.IconSize));
            panel.Children.Add(new TextBlock
            {
                Text = item.Label,
                Foreground = Brushes.White,
                FontSize = IsAppCategory(item.Category) ? 12 : 11,
                FontWeight = IsAppCategory(item.Category) ? FontWeights.SemiBold : FontWeights.Normal,
                FontFamily = new FontFamily("Microsoft YaHei UI"),
                Width = metrics.LabelWidth,
                TextAlignment = TextAlignment.Center,
                TextTrimming = TextTrimming.CharacterEllipsis,
                Margin = new Thickness(0, metrics.LabelTopMargin, 0, 0)
            });

            root.Children.Add(panel);

            if (isSelectedCard)
            {
                root.Children.Add(CreateRestoreButton(item, item.Category));
            }

            border.Child = root;
            ApplyInteractiveCardBehavior(border, glowOverlay, item.Category, isSelectedCard);
            return border;
        }

        private UIElement CreateSelectedCard(DesktopManagerItem item)
        {
            var card = (Border)CreateItemCard(item, true);
            card.Cursor = Cursors.Hand;
            if (IsAppCategory(item.Category))
            {
                AttachAppCardDragBehavior(card, item);
                AttachAppCardDropBehavior(card, item);
            }

            card.MouseLeftButtonUp += (_, e) =>
            {
                if (_suppressSelectedCardClick)
                {
                    _suppressSelectedCardClick = false;
                    return;
                }

                if (FindVisualParent<Button>(e.OriginalSource as DependencyObject) != null)
                {
                    return;
                }

                OpenManagedItem(item);
            };
            return card;
        }

        private UIElement CreateAppGroupCard(DesktopManagerAppGroup group)
        {
            var metrics = GetCardMetrics("app");
            var border = new Border
            {
                Width = metrics.Width,
                Height = metrics.Height,
                Margin = metrics.Margin,
                Padding = metrics.Padding,
                CornerRadius = metrics.Radius,
                Background = CreateCardBackground("app", true),
                BorderBrush = CreateCardBorderBrush("app", true),
                BorderThickness = new Thickness(1),
                Effect = CreateCardShadow("app", true),
                SnapsToDevicePixels = true,
                HorizontalAlignment = HorizontalAlignment.Center,
                VerticalAlignment = VerticalAlignment.Center,
                Cursor = Cursors.Hand,
                AllowDrop = true
            };

            var defaultBorderBrush = border.BorderBrush;
            var defaultBorderThickness = border.BorderThickness;
            var root = new Grid();
            var glowOverlay = CreateCardGlowOverlay("app", metrics.Radius, true);
            root.Children.Add(glowOverlay);
            root.Children.Add(CreateCardSheenOverlay("app", metrics.Radius));

            var content = new StackPanel
            {
                Orientation = Orientation.Vertical,
                HorizontalAlignment = HorizontalAlignment.Center,
                VerticalAlignment = VerticalAlignment.Center
            };

            var previewGrid = new UniformGrid
            {
                Rows = 2,
                Columns = 2,
                Width = 58,
                Height = 58,
                Margin = new Thickness(0, 2, 0, 0)
            };

            foreach (var item in group.Items.Take(4))
            {
                previewGrid.Children.Add(CreateGroupPreviewTile(item));
            }

            for (var i = group.Items.Count; i < 4; i++)
            {
                previewGrid.Children.Add(new Border
                {
                    Margin = new Thickness(3),
                    CornerRadius = new CornerRadius(8),
                    Background = new SolidColorBrush(Color.FromArgb(20, 255, 255, 255)),
                    BorderBrush = new SolidColorBrush(Color.FromArgb(26, 255, 255, 255)),
                    BorderThickness = new Thickness(1)
                });
            }

            content.Children.Add(previewGrid);
            content.Children.Add(new TextBlock
            {
                Text = GetNormalizedGroupName(group.GroupName),
                Foreground = Brushes.White,
                FontSize = 12,
                FontWeight = FontWeights.SemiBold,
                FontFamily = new FontFamily("Microsoft YaHei UI"),
                Width = metrics.LabelWidth,
                TextAlignment = TextAlignment.Center,
                TextTrimming = TextTrimming.CharacterEllipsis,
                Margin = new Thickness(0, metrics.LabelTopMargin, 0, 0)
            });
            root.Children.Add(content);

            root.Children.Add(new Border
            {
                HorizontalAlignment = HorizontalAlignment.Right,
                VerticalAlignment = VerticalAlignment.Bottom,
                Margin = new Thickness(0, 0, 4, 4),
                Padding = new Thickness(8, 2, 8, 2),
                CornerRadius = new CornerRadius(10),
                Background = new SolidColorBrush(Color.FromArgb(90, 12, 18, 30)),
                BorderBrush = new SolidColorBrush(Color.FromArgb(60, 255, 255, 255)),
                BorderThickness = new Thickness(1),
                Child = new TextBlock
                {
                    Text = $"{group.Items.Count}",
                    Foreground = Brushes.White,
                    FontSize = 10,
                    FontFamily = new FontFamily("Microsoft YaHei UI")
                }
            });

            border.Child = root;
            ApplyInteractiveCardBehavior(border, glowOverlay, "app", true);
            AttachAppGroupDropBehavior(border, group, defaultBorderBrush, defaultBorderThickness);
            border.MouseLeftButtonUp += (_, _) =>
            {
                if (_suppressSelectedCardClick)
                {
                    _suppressSelectedCardClick = false;
                    return;
                }

                OpenAppGroupEditor(group.GroupId);
            };

            return border;
        }

        private UIElement CreateGroupPreviewTile(DesktopManagerItem item)
        {
            return new Border
            {
                Margin = new Thickness(3),
                Padding = new Thickness(4),
                CornerRadius = new CornerRadius(8),
                Background = new SolidColorBrush(Color.FromArgb(34, 255, 255, 255)),
                BorderBrush = new SolidColorBrush(Color.FromArgb(36, 255, 255, 255)),
                BorderThickness = new Thickness(1),
                Child = CreateItemIconElement(item, 18, true)
            };
        }

        private void ShowAppDragPreview(DesktopManagerItem item)
        {
            HideAppDragPreview();

            var preview = new Border
            {
                Width = 110,
                Height = 112,
                Padding = new Thickness(10),
                CornerRadius = new CornerRadius(18),
                Background = new SolidColorBrush(Color.FromArgb(220, 31, 41, 58)),
                BorderBrush = new SolidColorBrush(Color.FromArgb(140, 170, 230, 255)),
                BorderThickness = new Thickness(1.5),
                Effect = new DropShadowEffect
                {
                    BlurRadius = 20,
                    ShadowDepth = 10,
                    Opacity = 0.35,
                    Color = Color.FromArgb(255, 0, 0, 0)
                },
                IsHitTestVisible = false,
                Child = new StackPanel
                {
                    Orientation = Orientation.Vertical,
                    HorizontalAlignment = HorizontalAlignment.Center,
                    VerticalAlignment = VerticalAlignment.Center,
                    Children =
                    {
                        new Border
                        {
                            Width = 52,
                            Height = 52,
                            Padding = new Thickness(8),
                            CornerRadius = new CornerRadius(16),
                            Background = new SolidColorBrush(Color.FromArgb(34, 255, 255, 255)),
                            BorderBrush = new SolidColorBrush(Color.FromArgb(38, 255, 255, 255)),
                            BorderThickness = new Thickness(1),
                            HorizontalAlignment = HorizontalAlignment.Center,
                            Child = CreateItemIconElement(item, 28, false)
                        },
                        new TextBlock
                        {
                            Text = item.Label,
                            Width = 86,
                            Margin = new Thickness(0, 10, 0, 0),
                            TextAlignment = TextAlignment.Center,
                            TextWrapping = TextWrapping.Wrap,
                            TextTrimming = TextTrimming.CharacterEllipsis,
                            MaxHeight = 32,
                            Foreground = Brushes.White,
                            FontSize = 11,
                            FontFamily = new FontFamily("Microsoft YaHei UI")
                        }
                    }
                }
            };

            _dragPreviewPopup = new Popup
            {
                AllowsTransparency = true,
                Placement = PlacementMode.Relative,
                PlacementTarget = this,
                StaysOpen = true,
                IsHitTestVisible = false,
                Child = preview
            };

            void UpdatePreviewPosition()
            {
                if (_dragPreviewPopup == null || !GetCursorPos(out var cursor))
                {
                    return;
                }

                var relativePoint = PointFromScreen(new Point(cursor.X, cursor.Y));
                _dragPreviewPopup.HorizontalOffset = relativePoint.X - (preview.Width / 2) + 4;
                _dragPreviewPopup.VerticalOffset = relativePoint.Y - preview.Height - 10;
            }

            _dragPreviewTimer = new DispatcherTimer
            {
                Interval = TimeSpan.FromMilliseconds(16)
            };
            _dragPreviewTimer.Tick += (_, _) =>
            {
                UpdatePreviewPosition();
            };
            UpdatePreviewPosition();
            _dragPreviewTimer.Start();
            _dragPreviewPopup.IsOpen = true;
        }

        private void HideAppDragPreview()
        {
            StopPageSwitchTimer();

            if (_dragPreviewTimer != null)
            {
                _dragPreviewTimer.Stop();
                _dragPreviewTimer = null;
            }

            if (_dragPreviewPopup != null)
            {
                _dragPreviewPopup.IsOpen = false;
                _dragPreviewPopup.Child = null;
                _dragPreviewPopup = null;
            }
        }

        private void InitializeAppDragPaging()
        {
            AttachPageSwitchDragBehavior(SelectedPrevPageButton, -1);
            AttachPageSwitchDragBehavior(SelectedNextPageButton, 1);
        }

        private void AttachPageSwitchDragBehavior(Button button, int direction)
        {
            button.AllowDrop = true;
            button.DragEnter += (_, e) => HandlePageSwitchDragHover(e, direction);
            button.DragOver += (_, e) => HandlePageSwitchDragHover(e, direction);
            button.DragLeave += (_, _) => StopPageSwitchTimer();
            button.Drop += (_, _) => StopPageSwitchTimer();
        }

        private void HandlePageSwitchDragHover(DragEventArgs e, int direction)
        {
            if (!CanSwitchSelectedPageWhileDragging(e, direction))
            {
                StopPageSwitchTimer();
                e.Effects = DragDropEffects.None;
                e.Handled = true;
                return;
            }

            StartPageSwitchTimer(direction);
            e.Effects = DragDropEffects.Move;
            e.Handled = true;
        }

        private bool CanSwitchSelectedPageWhileDragging(DragEventArgs e, int direction)
        {
            if (!ManagerPopup.IsOpen || !IsAppCategory(_activeCategory) || TryGetDraggedAppItem(e) == null)
            {
                return false;
            }

            var pageCount = GetSelectedEntryPageCount();
            if (pageCount <= 1)
            {
                return false;
            }

            return direction < 0
                ? _selectedPageIndex > 0
                : _selectedPageIndex < pageCount - 1;
        }

        private int GetSelectedEntryPageCount()
        {
            var entryCount = IsAppCategory(_activeCategory)
                ? GetSelectedAppEntries(_selectedSearchKeyword).Count
                : ApplySearchFilter(GetSelectedItemsForCategory(_activeCategory), _selectedSearchKeyword).Count;

            return Math.Max(1, (int)Math.Ceiling(entryCount / (double)ItemsPerPage));
        }

        private void StartPageSwitchTimer(int direction)
        {
            if (_pageSwitchTimer == null)
            {
                _pageSwitchTimer = new DispatcherTimer
                {
                    Interval = TimeSpan.FromMilliseconds(420)
                };
                _pageSwitchTimer.Tick += (_, _) =>
                {
                    var pageCount = GetSelectedEntryPageCount();
                    var targetPageIndex = Math.Clamp(_selectedPageIndex + _pendingPageSwitchDirection, 0, pageCount - 1);
                    if (targetPageIndex == _selectedPageIndex)
                    {
                        StopPageSwitchTimer();
                        return;
                    }

                    _selectedPageIndex = targetPageIndex;
                    RenderSelectedItems();
                    StopPageSwitchTimer();
                };
            }

            _pendingPageSwitchDirection = direction;
            _pageSwitchTimer.Stop();
            _pageSwitchTimer.Start();
        }

        private void StopPageSwitchTimer()
        {
            if (_pageSwitchTimer != null)
            {
                _pageSwitchTimer.Stop();
            }

            _pendingPageSwitchDirection = 0;
        }

        private void AttachAppCardDragBehavior(Border card, DesktopManagerItem item)
        {
            card.PreviewMouseLeftButtonDown += (_, e) =>
            {
                if (FindVisualParent<Button>(e.OriginalSource as DependencyObject) != null)
                {
                    return;
                }

                _draggedAppItem = item;
                _dragStartPoint = e.GetPosition(card);
                _suppressSelectedCardClick = false;
            };

            card.PreviewMouseMove += (_, e) =>
            {
                if (!ReferenceEquals(_draggedAppItem, item) || e.LeftButton != MouseButtonState.Pressed)
                {
                    return;
                }

                var currentPosition = e.GetPosition(card);
                if (Math.Abs(currentPosition.X - _dragStartPoint.X) < SystemParameters.MinimumHorizontalDragDistance &&
                    Math.Abs(currentPosition.Y - _dragStartPoint.Y) < SystemParameters.MinimumVerticalDragDistance)
                {
                    return;
                }

                _draggedAppItem = null;
                _suppressSelectedCardClick = true;
                ShowAppDragPreview(item);
                var dataObject = new DataObject(AppItemDragDataFormat, item.Path);
                DragDropEffects dragResult = DragDropEffects.None;
                try
                {
                    dragResult = DragDrop.DoDragDrop(card, dataObject, DragDropEffects.Move);
                }
                finally
                {
                    HideAppDragPreview();
                }

                if (dragResult == DragDropEffects.Move && !string.IsNullOrWhiteSpace(_pendingAppGroupEditorId))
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
                    // }), DispatcherPriority.Background);
                }
                else
                {
                    _pendingAppGroupEditorId = null;
                }
            };

            card.GiveFeedback += (_, e) =>
            {
                if (_dragPreviewPopup == null)
                {
                    return;
                }

                e.UseDefaultCursors = false;
                Mouse.SetCursor(Cursors.None);
                e.Handled = true;
            };

            card.QueryContinueDrag += (_, e) =>
            {
                if ((e.KeyStates & DragDropKeyStates.LeftMouseButton) != DragDropKeyStates.LeftMouseButton)
                {
                    _draggedAppItem = null;
                    HideAppDragPreview();
                }
            };

            card.PreviewMouseLeftButtonUp += (_, _) =>
            {
                _draggedAppItem = null;
                HideAppDragPreview();
            };
        }

        private void AttachAppCardDropBehavior(Border card, DesktopManagerItem targetItem)
        {
            var defaultBorderBrush = card.BorderBrush;
            var defaultBorderThickness = card.BorderThickness;
            card.AllowDrop = true;
            card.DragEnter += (_, e) =>
            {
                e.Effects = CanAcceptAppDrop(e, targetItem) ? DragDropEffects.Move : DragDropEffects.None;
                if (e.Effects == DragDropEffects.Move)
                {
                    HighlightDropTarget(card);
                }

                e.Handled = true;
            };
            card.DragOver += (_, e) =>
            {
                e.Effects = CanAcceptAppDrop(e, targetItem) ? DragDropEffects.Move : DragDropEffects.None;
                e.Handled = true;
            };
            card.DragLeave += (_, _) => ResetDropTarget(card, defaultBorderBrush, defaultBorderThickness);
            card.Drop += (_, e) =>
            {
                ResetDropTarget(card, defaultBorderBrush, defaultBorderThickness);
                var sourceItem = TryGetDraggedAppItem(e);
                if (sourceItem == null || ReferenceEquals(sourceItem, targetItem))
                {
                    return;
                }

                _draggedAppItem = null;
                HideAppDragPreview();
                if (TryMergeAppsIntoGroup(sourceItem, targetItem))
                {
                    _suppressSelectedCardClick = true;
                }

                e.Handled = true;
            };
        }

        private void AttachAppGroupDropBehavior(
            Border card,
            DesktopManagerAppGroup targetGroup,
            Brush defaultBorderBrush,
            Thickness defaultBorderThickness)
        {
            card.DragEnter += (_, e) =>
            {
                e.Effects = CanAcceptAppDrop(e, targetGroup) ? DragDropEffects.Move : DragDropEffects.None;
                if (e.Effects == DragDropEffects.Move)
                {
                    HighlightDropTarget(card);
                }

                e.Handled = true;
            };
            card.DragOver += (_, e) =>
            {
                e.Effects = CanAcceptAppDrop(e, targetGroup) ? DragDropEffects.Move : DragDropEffects.None;
                e.Handled = true;
            };
            card.DragLeave += (_, _) => ResetDropTarget(card, defaultBorderBrush, defaultBorderThickness);
            card.Drop += (_, e) =>
            {
                ResetDropTarget(card, defaultBorderBrush, defaultBorderThickness);
                var sourceItem = TryGetDraggedAppItem(e);
                if (sourceItem == null)
                {
                    return;
                }

                _draggedAppItem = null;
                HideAppDragPreview();
                if (TryAssignItemToGroup(sourceItem, targetGroup.GroupId, targetGroup.GroupName))
                {
                    _suppressSelectedCardClick = true;
                }

                e.Handled = true;
            };
        }

        private bool CanAcceptAppDrop(DragEventArgs e, DesktopManagerItem targetItem)
        {
            var sourceItem = TryGetDraggedAppItem(e);
            if (sourceItem == null || ReferenceEquals(sourceItem, targetItem))
            {
                return false;
            }

            var bothStandalone = string.IsNullOrWhiteSpace(sourceItem.GroupId) &&
                                 string.IsNullOrWhiteSpace(targetItem.GroupId);

            return IsAppCategory(sourceItem.Category) &&
                   IsAppCategory(targetItem.Category) &&
                   (bothStandalone ||
                    !string.Equals(sourceItem.GroupId, targetItem.GroupId, StringComparison.OrdinalIgnoreCase));
        }

        private bool CanAcceptAppDrop(DragEventArgs e, DesktopManagerAppGroup targetGroup)
        {
            var sourceItem = TryGetDraggedAppItem(e);
            if (sourceItem == null)
            {
                return false;
            }

            return IsAppCategory(sourceItem.Category) &&
                   !string.Equals(sourceItem.GroupId, targetGroup.GroupId, StringComparison.OrdinalIgnoreCase);
        }

        private DesktopManagerItem? TryGetDraggedAppItem(DragEventArgs e)
        {
            if (!e.Data.GetDataPresent(AppItemDragDataFormat))
            {
                return null;
            }

            var path = e.Data.GetData(AppItemDragDataFormat) as string;
            if (string.IsNullOrWhiteSpace(path))
            {
                return null;
            }

            return GetActiveAppItems().FirstOrDefault(item =>
                IsAppCategory(item.Category) &&
                string.Equals(item.Path, path, StringComparison.OrdinalIgnoreCase));
        }

        private static void HighlightDropTarget(Border card)
        {
            card.BorderBrush = new SolidColorBrush(Color.FromArgb(210, 133, 223, 255));
            card.BorderThickness = new Thickness(2);
        }

        private static void ResetDropTarget(Border card, Brush defaultBorderBrush, Thickness defaultBorderThickness)
        {
            card.BorderBrush = defaultBorderBrush;
            card.BorderThickness = defaultBorderThickness;
        }

        private bool TryMergeAppsIntoGroup(DesktopManagerItem sourceItem, DesktopManagerItem targetItem)
        {
            if (!IsAppCategory(sourceItem.Category) || !IsAppCategory(targetItem.Category))
            {
                return false;
            }

            if (!string.IsNullOrWhiteSpace(targetItem.GroupId))
            {
                return TryAssignItemToGroup(sourceItem, targetItem.GroupId, targetItem.GroupName);
            }

            if (!string.IsNullOrWhiteSpace(sourceItem.GroupId))
            {
                targetItem.GroupId = sourceItem.GroupId;
                targetItem.GroupName = GetNormalizedGroupName(sourceItem.GroupName);
                NormalizeAppGroups();
                PersistAndRefreshState();
                return true;
            }

            var groupId = CreateAppGroupId();
            const string groupName = DefaultAppGroupName;
            sourceItem.GroupId = groupId;
            sourceItem.GroupName = groupName;
            targetItem.GroupId = groupId;
            targetItem.GroupName = groupName;
            NormalizeAppGroups();
            PersistAndRefreshState();
            _pendingAppGroupEditorId = groupId;
            return true;
        }

        private bool TryAssignItemToGroup(DesktopManagerItem sourceItem, string targetGroupId, string targetGroupName)
        {
            if (!IsAppCategory(sourceItem.Category) || string.IsNullOrWhiteSpace(targetGroupId))
            {
                return false;
            }

            if (string.Equals(sourceItem.GroupId, targetGroupId, StringComparison.OrdinalIgnoreCase))
            {
                return false;
            }

            sourceItem.GroupId = targetGroupId;
            sourceItem.GroupName = GetNormalizedGroupName(targetGroupName);
            NormalizeAppGroups();
            PersistAndRefreshState();
            return true;
        }

        private void OpenAppGroupEditor(string groupId)
        {
            if (string.IsNullOrWhiteSpace(groupId))
            {
                return;
            }

            if (GetAppGroupById(groupId) == null)
            {
                _appWebGroupEditorId = null;
                PushAppWebViewState();
                return;
            }

            _appWebGroupEditorId = groupId;
            PushAppWebViewState();
        }

        // 保留旧版本作为备份（如果需要可以删除）
        private void OpenAppGroupEditorOld(string groupId)
        {
            var group = GetAppGroupById(groupId);
            if (group == null)
            {
                return;
            }

            var dialog = new Window
            {
                Title = "编辑应用分组",
                Width = 560,
                Height = 480,
                MinWidth = 500,
                MinHeight = 400,
                Owner = this,
                WindowStartupLocation = WindowStartupLocation.CenterOwner,
                ResizeMode = ResizeMode.CanResize,
                WindowStyle = WindowStyle.None,
                AllowsTransparency = true,
                Background = Brushes.Transparent
            };

            var root = new Grid
            {
                Margin = new Thickness(20)
            };
            root.RowDefinitions.Add(new RowDefinition { Height = GridLength.Auto });
            root.RowDefinitions.Add(new RowDefinition { Height = GridLength.Auto });
            root.RowDefinitions.Add(new RowDefinition { Height = new GridLength(1, GridUnitType.Star) });
            root.RowDefinitions.Add(new RowDefinition { Height = GridLength.Auto });

            var titlePanel = new StackPanel
            {
                Orientation = Orientation.Vertical,
                Margin = new Thickness(0, 0, 0, 16)
            };
            titlePanel.Children.Add(new TextBlock
            {
                Text = "应用分组",
                FontSize = 20,
                FontWeight = FontWeights.SemiBold,
                FontFamily = new FontFamily("Microsoft YaHei UI")
            });
            titlePanel.Children.Add(new TextBlock
            {
                Text = "可修改组名、移出成员，或直接解散当前分组。",
                Margin = new Thickness(0, 6, 0, 0),
                Foreground = new SolidColorBrush(Color.FromArgb(178, 255, 255, 255)),
                FontSize = 12,
                FontFamily = new FontFamily("Microsoft YaHei UI")
            });
            Grid.SetRow(titlePanel, 0);
            root.Children.Add(titlePanel);

            var namePanel = new Grid
            {
                Margin = new Thickness(0, 0, 0, 16)
            };
            namePanel.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });
            namePanel.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });
            namePanel.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });

            namePanel.Children.Add(new TextBlock
            {
                Text = "组名称",
                VerticalAlignment = VerticalAlignment.Center,
                Margin = new Thickness(0, 0, 12, 0),
                FontSize = 13,
                FontFamily = new FontFamily("Microsoft YaHei UI")
            });

            var nameBox = new TextBox
            {
                Text = GetNormalizedGroupName(group.GroupName),
                Padding = new Thickness(10, 6, 10, 6),
                BorderThickness = new Thickness(1),
                BorderBrush = new SolidColorBrush(Color.FromArgb(88, 255, 255, 255)),
                Background = new SolidColorBrush(Color.FromArgb(36, 255, 255, 255)),
                Foreground = Brushes.White,
                FontSize = 13,
                FontFamily = new FontFamily("Microsoft YaHei UI")
            };
            Grid.SetColumn(nameBox, 1);
            namePanel.Children.Add(nameBox);

            var saveNameButton = new Button
            {
                Content = "保存名称",
                Margin = new Thickness(12, 0, 0, 0),
                Padding = new Thickness(14, 6, 14, 6),
                MinWidth = 88
            };
            Grid.SetColumn(saveNameButton, 2);
            namePanel.Children.Add(saveNameButton);
            Grid.SetRow(namePanel, 1);
            root.Children.Add(namePanel);

            var membersBorder = new Border
            {
                CornerRadius = new CornerRadius(14),
                Padding = new Thickness(14),
                Background = new SolidColorBrush(Color.FromArgb(28, 255, 255, 255)),
                BorderBrush = new SolidColorBrush(Color.FromArgb(48, 255, 255, 255)),
                BorderThickness = new Thickness(1)
            };

            var membersScroll = new ScrollViewer
            {
                VerticalScrollBarVisibility = ScrollBarVisibility.Auto
            };
            var membersPanel = new StackPanel
            {
                Orientation = Orientation.Vertical
            };
            membersScroll.Content = membersPanel;
            membersBorder.Child = membersScroll;
            Grid.SetRow(membersBorder, 2);
            root.Children.Add(membersBorder);

            var footerPanel = new DockPanel
            {
                Margin = new Thickness(0, 16, 0, 0),
                LastChildFill = false
            };

            var dissolveButton = new Button
            {
                Content = "解散分组",
                Padding = new Thickness(14, 6, 14, 6),
                MinWidth = 88,
                Background = new SolidColorBrush(Color.FromRgb(144, 54, 54)),
                Foreground = Brushes.White
            };
            DockPanel.SetDock(dissolveButton, Dock.Left);
            footerPanel.Children.Add(dissolveButton);

            var closeButton = new Button
            {
                Content = "关闭",
                Padding = new Thickness(14, 6, 14, 6),
                MinWidth = 88,
                Margin = new Thickness(12, 0, 0, 0)
            };
            DockPanel.SetDock(closeButton, Dock.Right);
            footerPanel.Children.Add(closeButton);

            Grid.SetRow(footerPanel, 3);
            root.Children.Add(footerPanel);

            void RefreshMembers()
            {
                membersPanel.Children.Clear();
                var latestGroup = GetAppGroupById(groupId);
                if (latestGroup == null)
                {
                    dialog.Close();
                    return;
                }

                var latestGroupName = GetNormalizedGroupName(latestGroup.GroupName);
                if (!nameBox.IsKeyboardFocusWithin || string.IsNullOrWhiteSpace(nameBox.Text))
                {
                    nameBox.Text = latestGroupName;
                }

                foreach (var member in latestGroup.Items)
                {
                    var row = new Grid
                    {
                        Margin = new Thickness(0, 0, 0, 10)
                    };
                    row.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });
                    row.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });
                    row.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });
                    row.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });

                    row.Children.Add(new Border
                    {
                        Width = 34,
                        Height = 34,
                        Padding = new Thickness(6),
                        CornerRadius = new CornerRadius(10),
                        Background = new SolidColorBrush(Color.FromArgb(34, 255, 255, 255)),
                        BorderBrush = new SolidColorBrush(Color.FromArgb(42, 255, 255, 255)),
                        BorderThickness = new Thickness(1),
                        Child = CreateItemIconElement(member, 18, true)
                    });

                    var memberInfo = new StackPanel
                    {
                        Orientation = Orientation.Vertical,
                        Margin = new Thickness(12, 0, 0, 0),
                        VerticalAlignment = VerticalAlignment.Center
                    };
                    memberInfo.Children.Add(new TextBlock
                    {
                        Text = member.Label,
                        FontSize = 13,
                        FontWeight = FontWeights.SemiBold,
                        FontFamily = new FontFamily("Microsoft YaHei UI"),
                        Foreground = Brushes.White
                    });
                    memberInfo.Children.Add(new TextBlock
                    {
                        Text = Path.GetFileName(member.Path),
                        FontSize = 11,
                        Margin = new Thickness(0, 3, 0, 0),
                        Foreground = new SolidColorBrush(Color.FromArgb(150, 255, 255, 255)),
                        FontFamily = new FontFamily("Microsoft YaHei UI"),
                        TextTrimming = TextTrimming.CharacterEllipsis
                    });
                    Grid.SetColumn(memberInfo, 1);
                    row.Children.Add(memberInfo);

                    var openButton = new Button
                    {
                        Content = "打开",
                        Padding = new Thickness(10, 4, 10, 4),
                        Margin = new Thickness(10, 0, 0, 0),
                        MinWidth = 64
                    };
                    openButton.Click += (_, _) =>
                    {
                        OpenManagedItem(member);
                        dialog.Close();
                    };
                    Grid.SetColumn(openButton, 2);
                    row.Children.Add(openButton);

                    var ungroupButton = new Button
                    {
                        Content = "移出分组",
                        Padding = new Thickness(10, 4, 10, 4),
                        Margin = new Thickness(10, 0, 0, 0),
                        MinWidth = 80
                    };
                    ungroupButton.Click += (_, _) =>
                    {
                        member.GroupId = "";
                        member.GroupName = "";
                        NormalizeAppGroups();
                        PersistAndRefreshState();
                        RefreshMembers();
                    };
                    Grid.SetColumn(ungroupButton, 3);
                    row.Children.Add(ungroupButton);

                    membersPanel.Children.Add(row);
                }
            }

            void SaveGroupName()
            {
                var latestGroup = GetAppGroupById(groupId);
                if (latestGroup == null)
                {
                    dialog.Close();
                    return;
                }

                var normalizedName = GetNormalizedGroupName(nameBox.Text);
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
                    RefreshMembers();
                }

                nameBox.Text = normalizedName;
                nameBox.Focus();
                nameBox.SelectAll();

                MessageBox.Show(
                    dialog,
                    $"已将组名更新为“{normalizedName}”。",
                    "保存成功",
                    MessageBoxButton.OK,
                    MessageBoxImage.Information);
            }

            saveNameButton.Click += (_, _) => SaveGroupName();
            nameBox.KeyDown += (_, e) =>
            {
                if (e.Key != Key.Enter)
                {
                    return;
                }

                e.Handled = true;
                SaveGroupName();
            };

            dissolveButton.Click += (_, _) =>
            {
                var latestGroup = GetAppGroupById(groupId);
                if (latestGroup == null)
                {
                    dialog.Close();
                    return;
                }

                var confirmed = MessageBox.Show(
                    dialog,
                    $"确认要解散“{GetNormalizedGroupName(latestGroup.GroupName)}”吗？解散后应用会回到应用列表里。",
                    "解散分组",
                    MessageBoxButton.YesNo,
                    MessageBoxImage.Question,
                    MessageBoxResult.No);

                if (confirmed != MessageBoxResult.Yes)
                {
                    return;
                }

                foreach (var item in GetActiveAppItems().Where(item =>
                             string.Equals(item.GroupId, groupId, StringComparison.OrdinalIgnoreCase)))
                {
                    item.GroupId = "";
                    item.GroupName = "";
                }

                NormalizeAppGroups();
                PersistAndRefreshState();
                dialog.Close();
            };

            closeButton.Click += (_, _) => dialog.Close();
            dialog.Content = root;
            RefreshMembers();
            dialog.ShowDialog();
        }

        private void OpenManagedItem(DesktopManagerItem item)
        {
            try
            {
                var livePath = GetLivePath(item);
                if (!PathExists(livePath))
                {
                    RemoveTrackedItem(item);
                    PersistAndRefreshState();
                    return;
                }

                var nowUtc = DateTime.UtcNow;
                if (!string.IsNullOrWhiteSpace(_lastOpenedManagedItemPath) &&
                    string.Equals(_lastOpenedManagedItemPath, livePath, StringComparison.OrdinalIgnoreCase) &&
                    (nowUtc - _lastOpenedManagedItemAtUtc).TotalMilliseconds < 900)
                {
                    Logger.Info($"[DesktopManager] Suppressed duplicate open request: {item.Label}");
                    return;
                }

                _lastOpenedManagedItemPath = livePath;
                _lastOpenedManagedItemAtUtc = nowUtc;

                Process.Start(new ProcessStartInfo
                {
                    FileName = livePath,
                    UseShellExecute = true,
                    WorkingDirectory = Directory.Exists(livePath)
                        ? livePath
                        : Path.GetDirectoryName(livePath) ?? Environment.CurrentDirectory
                });

                Logger.Info($"[DesktopManager] 鐎圭寮舵晶锕€顕ｉ埀顒併亜閸︻厽绐? {item.Label}");
                CloseManagerPopup();
            }
            catch (Exception ex)
            {
                Logger.Warning($"[DesktopManager] 闁瑰灚鎸哥槐鎴炪亜閸︻厽绐楀鎯扮簿鐟? {item.Label} - {ex.Message}");
            }
        }

        private void RestoreItemToDesktop(DesktopManagerItem item)
        {
            if (!TryRestoreItemToDesktop(item))
            {
                return;
            }

            PersistAndRefreshState();
        }

        private bool TryRestoreItemToDesktop(DesktopManagerItem item)
        {
            try
            {
                var sourcePath = GetLivePath(item);
                if (!File.Exists(sourcePath) && !Directory.Exists(sourcePath))
                {
                    RemoveTrackedItem(item);
                    NormalizeAppGroups();
                    return true;
                }

                if (PathExists(item.Path))
                {
                    CleanupManagedDuplicate(sourcePath, item);
                    return true;
                }

                try
                {
                    MovePath(sourcePath, item.Path);
                }
                catch (UnauthorizedAccessException)
                {
                    var userDesktop = Environment.GetFolderPath(Environment.SpecialFolder.DesktopDirectory);
                    var fallbackPath = Path.Combine(userDesktop, Path.GetFileName(item.Path));
                    if (PathExists(fallbackPath))
                    {
                        CleanupManagedDuplicate(sourcePath, item);
                        return true;
                    }

                    MovePath(sourcePath, fallbackPath);
                    Logger.Warning($"[DesktopManager] 闁告鍠愰、鎴︽椤厾绉寸紓鍐惧枟濡倝寮堕崘顔筋€欓柨娑樿嫰閸戯繝骞侀姀鐙€妲婚柛鎺撴緲缂嶅宕滃鍥ㄦ殢闁规挳鏀遍、鎴︽? {item.Label}");
                }
                RemoveTrackedItem(item);
                Logger.Info($"[DesktopManager] 鐎规瓕灏换鏇㈠储閻斿嘲鐓傛俊妤€鐭傚? {item.Label}");
                InvalidateAllCaches();
                return true;
            }
            catch (Exception ex)
            {
                Logger.Warning($"[DesktopManager] 閺夆晜锚鐢偊宕氶悧鍫斀闂傚牄鍨归妵鎴犳嫻? {item.Label} - {ex.Message}");
                return false;
            }
        }

        private void CleanupManagedDuplicate(string sourcePath, DesktopManagerItem item)
        {
            if (!PathsEqual(sourcePath, item.Path) && PathExists(sourcePath))
            {
                DeletePath(sourcePath);
            }

            RemoveTrackedItem(item);
            InvalidateAllCaches();
            Logger.Info($"[DesktopManager] 婵℃鐭傚鏉款啅閹绘帞鎽犻柛锔哄妼閹捇宕ュ澶堚偓宥夋儎椤曞棛绀夌€规瓕灏悜锔芥交閸ャ劋鍒掑璺虹Т閼荤喓绮旀繝姘彑闁瑰灚顭囬鎼佸礈椤栨稒鎷? {item.Label}");
        }

        private void AddDesktopItem(DesktopManagerItem item)
        {
            if (!TryAddDesktopItem(item))
            {
                return;
            }

            PersistAndRefreshState();
        }

        private bool TryAddDesktopItem(DesktopManagerItem item)
        {
            var targetCollection = GetTargetCollectionForItem(item);
            var existingItem = FindTrackedDesktopItem(item.Category, item.Path);
            if (existingItem != null && !TryPrepareTrackedItemForReAdd(existingItem))
            {
                return false;
            }

            try
            {
                var managedPath = GetManagedPathForItem(item);
                MovePath(item.Path, managedPath);
                item.ManagedPath = managedPath;
                item.RemovedFromDesktop = true;
                item.IsUserAdded = true;
                item.GroupId = "";
                item.GroupName = "";
                
                // 设置 SortOrder 为当前最大值 + 1
                var maxSortOrder = targetCollection.Any() ? targetCollection.Max(i => i.SortOrder) : 0;
                item.SortOrder = maxSortOrder + 1;
                
                targetCollection.Add(item);
                InvalidateAllCaches();
                Logger.Info($"[DesktopManager] 鐎圭寮堕崸濠囧礉閻樿尪瀚欏ù鐘插椤㈡垿妫冮姀銈嗩吅闁? {item.Label}");
                return true;
            }
            catch (Exception ex)
            {
                Logger.Warning($"[DesktopManager] 婵烇綀顕ф慨鐐村緞鏉堫偉袝: {item.Label} - {ex.Message}");
                return false;
            }
        }

        private bool TryPrepareTrackedItemForReAdd(DesktopManagerItem item)
        {
            if (!CanReAddTrackedDesktopItem(item))
            {
                return false;
            }

            try
            {
                CleanupManagedDuplicate(GetLivePath(item), item);
                return true;
            }
            catch (Exception ex)
            {
                Logger.Warning($"[DesktopManager] 鏍￠獙鍙噸鏂版坊鍔犵殑妗岄潰椤圭洰澶辫触: {item.Label} - {ex.Message}");
                return false;
            }
        }

        private string GetManagedPathForItem(DesktopManagerItem item)
        {
            var categoryDir = Path.Combine(GetManagedStorageRoot(), item.Category);
            Directory.CreateDirectory(categoryDir);
            var name = Path.GetFileName(item.Path.TrimEnd(Path.DirectorySeparatorChar, Path.AltDirectorySeparatorChar));
            return GetUniquePath(Path.Combine(categoryDir, name));
        }

        private static void MovePath(string sourcePath, string destinationPath)
        {
            var destinationDir = Path.GetDirectoryName(destinationPath);
            if (!string.IsNullOrWhiteSpace(destinationDir))
            {
                Directory.CreateDirectory(destinationDir);
            }

            if (File.Exists(sourcePath))
            {
                File.Move(sourcePath, destinationPath);
                return;
            }

            if (Directory.Exists(sourcePath))
            {
                Directory.Move(sourcePath, destinationPath);
                return;
            }

            throw new FileNotFoundException($"Source path not found: {sourcePath}");
        }

        private static void DeletePath(string path)
        {
            if (File.Exists(path))
            {
                File.Delete(path);
                return;
            }

            if (Directory.Exists(path))
            {
                Directory.Delete(path, recursive: true);
            }
        }

        private static bool PathExists(string path)
        {
            return File.Exists(path) || Directory.Exists(path);
        }

        private static bool PathsEqual(string left, string right)
        {
            return string.Equals(
                Path.GetFullPath(left).TrimEnd(Path.DirectorySeparatorChar, Path.AltDirectorySeparatorChar),
                Path.GetFullPath(right).TrimEnd(Path.DirectorySeparatorChar, Path.AltDirectorySeparatorChar),
                StringComparison.OrdinalIgnoreCase);
        }

        private static string GetUniquePath(string desiredPath)
        {
            if (!File.Exists(desiredPath) && !Directory.Exists(desiredPath))
            {
                return desiredPath;
            }

            var directory = Path.GetDirectoryName(desiredPath) ?? "";
            var name = Path.GetFileNameWithoutExtension(desiredPath);
            var extension = Path.GetExtension(desiredPath);
            var index = 1;

            while (true)
            {
                var candidate = Path.Combine(directory, $"{name} ({index}){extension}");
                if (!File.Exists(candidate) && !Directory.Exists(candidate))
                {
                    return candidate;
                }

                index++;
            }
        }

        private void OnAddItemButtonClick(object sender, RoutedEventArgs e)
        {
            _availablePageIndex = 0;
            ShowAvailableSection(true);
            RenderAvailableItems();
        }

        private void OnAddAllButtonClick(object sender, RoutedEventArgs e)
        {
            AddAllCurrentCategoryItems();
        }

        private void AddAllCurrentCategoryItems()
        {
            var availableItems = GetAvailableItemsForCategory(_activeCategory);
            if (availableItems.Count == 0)
            {
                UpdateActionButtons();
                return;
            }

            var message =
                $"\u786e\u8ba4\u8981\u5c06\u5f53\u524d\u5206\u7c7b\u4e0b\u7684 {availableItems.Count} \u4e2a{GetCategoryLabel(_activeCategory)}\u5168\u90e8\u6dfb\u52a0\u5230\u684c\u9762\u7ba1\u7406\u5417\uff1f\n\n" +
                "\u6dfb\u52a0\u540e\u8fd9\u4e9b\u9879\u76ee\u4f1a\u4ece\u684c\u9762\u79fb\u9664\uff0c\u4e4b\u540e\u53ef\u4ee5\u901a\u8fc7\u201c\u5168\u90e8\u6062\u590d\u201d\u6216\u5355\u4e2a\u6062\u590d\u627e\u56de\u3002";

            if (ShowWebConfirmDialog(
                    "\u5168\u90e8\u6dfb\u52a0",
                    message,
                    "\u662f\uff0c\u5168\u90e8\u6dfb\u52a0",
                    "\u5426",
                    () =>
                    {
                        var changed = false;
                        foreach (var item in availableItems)
                        {
                            changed |= TryAddDesktopItem(new DesktopManagerItem
                            {
                                Category = item.Category,
                                Label = item.Label,
                                Path = item.Path
                            });
                        }

                        if (changed)
                        {
                            _isAppAvailableViewOpen = false;
                            _availablePageIndex = 0;
                            _availableSearchKeyword = string.Empty;
                        }

                        return changed;
                    }))
            {
                return;
            }

            var confirmed = MessageBox.Show(
                this,
                message,
                "\u5168\u90e8\u6dfb\u52a0",
                MessageBoxButton.YesNo,
                MessageBoxImage.Question,
                MessageBoxResult.No);

            if (confirmed != MessageBoxResult.Yes)
            {
                return;
            }

            var changed = false;
            foreach (var item in availableItems)
            {
                changed |= TryAddDesktopItem(new DesktopManagerItem
                {
                    Category = item.Category,
                    Label = item.Label,
                    Path = item.Path
                });
            }

            if (changed)
            {
                PersistAndRefreshState();
            }
        }

        private void OnRestoreAllButtonClick(object sender, RoutedEventArgs e)
        {
            RestoreAllCurrentCategoryItems();
        }

        private void RestoreAllCurrentCategoryItems()
        {
            var selectedItems = GetSelectedItemsForCategory(_activeCategory);
            if (selectedItems.Count == 0)
            {
                UpdateActionButtons();
                return;
            }

            var message =
                $"\u786e\u8ba4\u8981\u5c06\u5f53\u524d\u5206\u7c7b\u4e0b\u7684 {selectedItems.Count} \u4e2a{GetCategoryLabel(_activeCategory)}\u5168\u90e8\u6062\u590d\u5230\u684c\u9762\u5417\uff1f\n\n" +
                "\u6062\u590d\u540e\u8fd9\u4e9b\u9879\u76ee\u4f1a\u91cd\u65b0\u663e\u793a\u5728\u684c\u9762\u4e0a\u3002";

            if (ShowWebConfirmDialog(
                    "\u5168\u90e8\u6062\u590d",
                    message,
                    "\u662f\uff0c\u5168\u90e8\u6062\u590d",
                    "\u5426",
                    () =>
                    {
                        var changed = false;
                        foreach (var item in selectedItems)
                        {
                            changed |= TryRestoreItemToDesktop(item);
                        }

                        return changed;
                    }))
            {
                return;
            }

            var confirmed = MessageBox.Show(
                this,
                message,
                "\u5168\u90e8\u6062\u590d",
                MessageBoxButton.YesNo,
                MessageBoxImage.Question,
                MessageBoxResult.No);

            if (confirmed != MessageBoxResult.Yes)
            {
                return;
            }

            var changed = false;
            foreach (var item in selectedItems)
            {
                changed |= TryRestoreItemToDesktop(item);
            }

            if (changed)
            {
                PersistAndRefreshState();
            }
        }

        private void RenderAvailableItems()
        {
            if (AppWebViewHost != null && IsWebViewCategory(_activeCategory))
            {
                ShowAvailableSection(true);
                return;
            }

            UpdateAppWebViewVisibility(false);
            AvailableItemsPanel.Children.Clear();

            var allCandidates = GetAvailableItemsForCategory(_activeCategory);
            var candidates = ApplySearchFilter(allCandidates, _availableSearchKeyword);
            var totalPages = Math.Max(1, (int)Math.Ceiling(candidates.Count / (double)ItemsPerPage));
            _availablePageIndex = Math.Clamp(_availablePageIndex, 0, totalPages - 1);

            if (candidates.Count == 0)
            {
                AvailablePagerPanel.Visibility = Visibility.Collapsed;
                var emptyText = allCandidates.Count == 0
                    ? $"\u684c\u9762\u4e0a\u6ca1\u6709\u53ef\u6dfb\u52a0\u7684{GetCategoryLabel(_activeCategory)}"
                    : $"\u672a\u627e\u5230\u300c{_availableSearchKeyword}\u300d\u76f8\u5173\u9879\u76ee";
                AvailableItemsPanel.Children.Add(new TextBlock
                {
                    Text = emptyText,
                    Foreground = new SolidColorBrush(Color.FromArgb(150, 255, 255, 255)),
                    FontSize = 12,
                    FontFamily = new FontFamily("Microsoft YaHei UI")
                });
                UpdateActionButtons();
                return;
            }

            AvailablePagerPanel.Visibility = candidates.Count > ItemsPerPage ? Visibility.Visible : Visibility.Collapsed;
            AvailablePageText.Text = $"{_availablePageIndex + 1} / {totalPages}";
            AvailablePrevPageButton.IsEnabled = _availablePageIndex > 0;
            AvailableNextPageButton.IsEnabled = _availablePageIndex < totalPages - 1;

            foreach (var item in candidates
                         .Skip(_availablePageIndex * ItemsPerPage)
                         .Take(ItemsPerPage))
            {
                AvailableItemsPanel.Children.Add(CreateAvailableCard(item));
            }

            UpdateActionButtons();
        }

        private static List<DesktopManagerItem> ApplySearchFilter(IEnumerable<DesktopManagerItem> items, string keyword)
        {
            if (string.IsNullOrWhiteSpace(keyword))
            {
                return items.ToList();
            }

            var term = keyword.Trim();
            return items
                .Where(item =>
                    item.Label.Contains(term, StringComparison.CurrentCultureIgnoreCase) ||
                    Path.GetFileNameWithoutExtension(item.Path).Contains(term, StringComparison.CurrentCultureIgnoreCase) ||
                    Path.GetFileName(item.Path).Contains(term, StringComparison.CurrentCultureIgnoreCase))
                .ToList();
        }

        private void OnSelectedSearchTextChanged(object sender, TextChangedEventArgs e)
        {
            _selectedSearchKeyword = SelectedSearchTextBox.Text?.Trim() ?? "";
            _selectedPageIndex = 0;
            if (ManagerPopup.IsOpen && SelectedSectionPanel.Visibility == Visibility.Visible)
            {
                RenderSelectedItems();
            }
        }

        private void OnAvailableSearchTextChanged(object sender, TextChangedEventArgs e)
        {
            _availableSearchKeyword = AvailableSearchTextBox.Text?.Trim() ?? "";
            _availablePageIndex = 0;
            if (ManagerPopup.IsOpen && AvailableSectionBorder.Visibility == Visibility.Visible)
            {
                RenderAvailableItems();
            }
        }

        private void OnSelectedPrevPageButtonClick(object sender, RoutedEventArgs e)
        {
            if (_selectedPageIndex <= 0)
            {
                return;
            }

            _selectedPageIndex--;
            RenderSelectedItems();
        }

        private void OnSelectedNextPageButtonClick(object sender, RoutedEventArgs e)
        {
            _selectedPageIndex++;
            RenderSelectedItems();
        }

        private void OnAvailablePrevPageButtonClick(object sender, RoutedEventArgs e)
        {
            if (_availablePageIndex <= 0)
            {
                return;
            }

            _availablePageIndex--;
            RenderAvailableItems();
        }

        private void OnAvailableNextPageButtonClick(object sender, RoutedEventArgs e)
        {
            _availablePageIndex++;
            RenderAvailableItems();
        }

        private void OnCloseAvailableButtonClick(object sender, RoutedEventArgs e)
        {
            ShowAvailableSection(false);
            RenderSelectedItems();
        }

        private void OnClosePopupButtonClick(object sender, RoutedEventArgs e)
        {
            CloseManagerPopup();
        }

        private List<DesktopManagerItem> GetAvailableItemsForCategory(string category)
        {
            if (_availableItemsCache.TryGetValue(category, out var cachedItems))
            {
                return cachedItems;
            }

            var desktopItems = GetDesktopItems(category);

            var availableItems = desktopItems
                .Where(item => !ShouldSuppressAvailableDesktopItem(item))
                .OrderBy(item => item.Label, StringComparer.CurrentCultureIgnoreCase)
                .ToList();

            _availableItemsCache[category] = availableItems;
            return availableItems;
        }

        private bool ShouldSuppressAvailableDesktopItem(DesktopManagerItem item)
        {
            var trackedItem = FindTrackedDesktopItem(item.Category, item.Path);
            if (trackedItem == null)
            {
                return false;
            }

            return !CanReAddTrackedDesktopItem(trackedItem);
        }

        private DesktopManagerItem? FindTrackedDesktopItem(string category, string path)
        {
            var trackedItems = IsAppCategory(category) ? GetAllTrackedItems() : _items;
            return trackedItems.FirstOrDefault(existing =>
                string.Equals(existing.Category, category, StringComparison.OrdinalIgnoreCase) &&
                string.Equals(existing.Path, path, StringComparison.OrdinalIgnoreCase));
        }

        private static bool CanReAddTrackedDesktopItem(DesktopManagerItem item)
        {
            return PathExists(item.Path);
        }

        private void PersistAndRefreshState()
        {
            NormalizeAppGroups();
            SavePersistedState();
            RenderDockItems();
            RefreshManagerPanels();
            WarmUpAppWebView();
        }

        private void RefreshManagerPanels()
        {
            if (IsAppCategory(_activeCategory))
            {
                RenderSelectedItems();
                return;
            }

            if (AvailableSectionBorder.Visibility == Visibility.Visible)
            {
                RenderAvailableItems();
                return;
            }

            RenderSelectedItems();
        }

        private void ShowAvailableSection(bool visible)
        {
            if (IsWebViewCategory(_activeCategory))
            {
                _isAppAvailableViewOpen = visible;
                SelectedSectionPanel.Visibility = Visibility.Collapsed;
                AvailableSectionBorder.Visibility = Visibility.Collapsed;
                UpdateAppWebViewVisibility(true);
                PushAppWebViewState();
                return;
            }

            _isAppAvailableViewOpen = false;
            SelectedSectionPanel.Visibility = visible ? Visibility.Collapsed : Visibility.Visible;
            AvailableSectionBorder.Visibility = visible ? Visibility.Visible : Visibility.Collapsed;
            UpdateAppWebViewVisibility(!visible && IsWebViewCategory(_activeCategory));
        }

        private void UpdateActionButtons()
        {
            var selectedCount = GetSelectedItemsForCategory(_activeCategory).Count;
            var availableCount = GetAvailableItemsForCategory(_activeCategory).Count;

            RestoreAllButton.IsEnabled = selectedCount > 0;
            RestoreAllButton.Opacity = RestoreAllButton.IsEnabled ? 1.0 : 0.45;

            AddAllButton.IsEnabled = availableCount > 0;
            AddAllButton.Opacity = AddAllButton.IsEnabled ? 1.0 : 0.45;
        }

        private UIElement CreateAvailableCard(DesktopManagerItem item)
        {
            var border = (Border)CreateItemCard(item, false);
            border.Cursor = Cursors.Hand;
            border.MouseLeftButtonUp += (_, _) => AddDesktopItem(new DesktopManagerItem
            {
                Category = item.Category,
                Label = item.Label,
                Path = item.Path
            });
            return border;
        }

        private static List<DesktopManagerItem> GetDesktopItems(string category)
        {
            var items = new List<DesktopManagerItem>();
            var seenPaths = new HashSet<string>(StringComparer.OrdinalIgnoreCase);

            foreach (var desktopPath in GetDesktopRoots())
            {
                try
                {
                    switch (category)
                    {
                        case "app":
                            foreach (var path in Directory.GetFiles(desktopPath, "*.lnk", SearchOption.TopDirectoryOnly))
                            {
                                AddDesktopPath(items, seenPaths, category, path, Path.GetFileNameWithoutExtension(path));
                            }
                            break;
                        case "folder":
                            foreach (var path in Directory.GetDirectories(desktopPath, "*", SearchOption.TopDirectoryOnly))
                            {
                                AddDesktopPath(items, seenPaths, category, path, Path.GetFileName(path));
                            }
                            break;
                        case "file":
                            foreach (var path in Directory.GetFiles(desktopPath, "*", SearchOption.TopDirectoryOnly))
                            {
                                var extension = Path.GetExtension(path);
                                if (string.Equals(extension, ".lnk", StringComparison.OrdinalIgnoreCase) ||
                                    string.Equals(extension, ".url", StringComparison.OrdinalIgnoreCase))
                                {
                                    continue;
                                }

                                AddDesktopPath(items, seenPaths, category, path, Path.GetFileName(path));
                            }
                            break;
                    }
                }
                catch (Exception ex)
                {
                    Logger.Warning($"[DesktopManager] 闁哄鐭俊鍥ь浖瀹€鍕〃闁烩晩鍠栫紞宥嗗緞鏉堫偉袝: {desktopPath} - {ex.Message}");
                }
            }

            return items;
        }

        private static IEnumerable<string> GetDesktopRoots()
        {
            var roots = new[]
            {
                Environment.GetFolderPath(Environment.SpecialFolder.DesktopDirectory),
                Environment.GetFolderPath(Environment.SpecialFolder.CommonDesktopDirectory)
            };

            return roots
                .Where(path => !string.IsNullOrWhiteSpace(path) && Directory.Exists(path))
                .Distinct(StringComparer.OrdinalIgnoreCase);
        }

        private static void AddDesktopPath(List<DesktopManagerItem> items, HashSet<string> seenPaths, string category, string path, string label)
        {
            if (!IsVisibleDesktopEntry(path) || !seenPaths.Add(path))
            {
                return;
            }

            items.Add(new DesktopManagerItem
            {
                Category = category,
                Label = label,
                Path = path
            });
        }

        private static bool IsVisibleDesktopEntry(string path)
        {
            try
            {
                var attributes = File.GetAttributes(path);
                return !attributes.HasFlag(FileAttributes.Hidden) &&
                       !attributes.HasFlag(FileAttributes.System);
            }
            catch
            {
                return false;
            }
        }

        private UIElement CreateItemIconElement(DesktopManagerItem item, double size, bool compact)
        {
            var livePath = GetLivePath(item);
            var cacheKey = $"{livePath}|{compact}";
            if (!_iconCache.TryGetValue(cacheKey, out var icon))
            {
                icon = TryExtractShellIcon(livePath, compact);
                _iconCache[cacheKey] = icon;
            }

            if (icon != null)
            {
                return new Image
                {
                    Source = icon,
                    Width = size,
                    Height = size,
                    Stretch = Stretch.Uniform,
                    HorizontalAlignment = HorizontalAlignment.Center,
                    VerticalAlignment = VerticalAlignment.Center,
                    IsHitTestVisible = false
                };
            }

            return CreateGlyphIcon(GetItemIcon(item.Category), size);
        }

        private void InvalidateAvailableItemsCache(string? category = null)
        {
            if (string.IsNullOrWhiteSpace(category))
            {
                _availableItemsCache.Clear();
                return;
            }

            _availableItemsCache.Remove(category);
        }

        private void InvalidateAllCaches()
        {
            _availableItemsCache.Clear();
            _iconCache.Clear();
            _webIconDataUrlCache.Clear();
        }

        private static ImageSource? TryExtractShellIcon(string path, bool compact)
        {
            try
            {
                var flags = ShgfiIcon | (compact ? ShgfiSmallIcon : ShgfiLargeIcon);
                SHGetFileInfo(path, 0, out var shinfo, (uint)Marshal.SizeOf<SHFILEINFO>(), flags);
                if (shinfo.hIcon == IntPtr.Zero)
                {
                    return null;
                }

                try
                {
                    var imageSource = Imaging.CreateBitmapSourceFromHIcon(
                        shinfo.hIcon,
                        Int32Rect.Empty,
                        BitmapSizeOptions.FromEmptyOptions());
                    imageSource.Freeze();
                    return imageSource;
                }
                finally
                {
                    DestroyIcon(shinfo.hIcon);
                }
            }
            catch
            {
                return null;
            }
        }

        private static string GetAvailableTitle(string category)
        {
            return category switch
            {
                "app" => "\u684c\u9762\u5feb\u6377\u65b9\u5f0f",
                "folder" => "\u684c\u9762\u6587\u4ef6\u5939",
                "file" => "\u684c\u9762\u6587\u4ef6",
                _ => "\u684c\u9762\u9879\u76ee"
            };
        }

        private static string GetCategoryLabel(string category)
        {
            return category switch
            {
                "app" => "\u5e94\u7528",
                "folder" => "\u6587\u4ef6\u5939",
                "file" => "\u6587\u4ef6",
                _ => "\u9879\u76ee"
            };
        }

        private static string GetCategoryIcon(string category)
        {
            return category switch
            {
                "app" => "\uE71D",
                "folder" => "\uE8B7",
                "file" => "\uE7C3",
                _ => "\uE10C"
            };
        }

        private static string GetItemIcon(string category)
        {
            return category switch
            {
                "app" => "\uE8F1",
                "folder" => "\uE8B7",
                "file" => "\uE7C3",
                _ => "\uE10C"
            };
        }

        private void OnDockBackgroundMouseLeftButtonDown(object sender, MouseButtonEventArgs e)
        {
            if (FindVisualParent<Button>(e.OriginalSource as DependencyObject) != null)
            {
                return;
            }

            EnsureHorizontalCenter();
            if (IsPositionLocked)
            {
                return;
            }

            _isVerticalDragging = true;
            _verticalDragStartCursor = e.GetPosition(null);
            _verticalDragStartTop = Top;
            ContentBorder.CaptureMouse();
            e.Handled = true;
        }

        private void OnDockBackgroundMouseMove(object sender, MouseEventArgs e)
        {
            if (!_isVerticalDragging)
            {
                return;
            }

            var current = e.GetPosition(null);
            var deltaY = current.Y - _verticalDragStartCursor.Y;
            Top = _verticalDragStartTop + deltaY;
            EnsureHorizontalCenter();
            e.Handled = true;
        }

        private void OnDockBackgroundMouseLeftButtonUp(object sender, MouseButtonEventArgs e)
        {
            if (!_isVerticalDragging)
            {
                return;
            }

            _isVerticalDragging = false;
            ContentBorder.ReleaseMouseCapture();
            EnsureHorizontalCenter();
            e.Handled = true;
        }

        protected override void OnLocationChanged(EventArgs e)
        {
            base.OnLocationChanged(e);
            
            // 只有在不是由居中逻辑触发的位置变化时，才重新居中
            // 这样可以在用户拖动窗口后自动恢复居中
            if (!_isLockingHorizontalCenter)
            {
                EnsureHorizontalCenter();
            }
        }

        private void EnsureHorizontalCenter()
        {
            if (_isLockingHorizontalCenter)
            {
                return;
            }

            if (Hwnd == IntPtr.Zero)
            {
                Logger.Debug($"[DesktopManager] EnsureHorizontalCenter: Hwnd 为空，跳过居中");
                return;
            }

            if (!IsLoaded)
            {
                Logger.Debug($"[DesktopManager] EnsureHorizontalCenter: 窗口未加载，跳过居中");
                return;
            }

            try
            {
                var workingArea = GetCurrentScreenWorkingArea();
                if (workingArea.Width <= 0)
                {
                    Logger.Debug($"[DesktopManager] EnsureHorizontalCenter: 工作区宽度无效，跳过居中");
                    return;
                }

                var centeredLeft = workingArea.Left + ((workingArea.Width - Width) / 2d);
                
                Logger.Debug($"[DesktopManager] EnsureHorizontalCenter: 当前位置={Left:F2}, 目标位置={centeredLeft:F2}, 窗口宽度={Width:F2}, 工作区={workingArea.Width:F2}");
                
                // 移除容差检查，始终设置到精确的居中位置
                _isLockingHorizontalCenter = true;
                Left = centeredLeft;
                Logger.Info($"[DesktopManager] 窗口已居中: Left={Left:F2}");
            }
            catch (Exception ex)
            {
                Logger.Error($"[DesktopManager] EnsureHorizontalCenter 失败: {ex.Message}");
            }
            finally
            {
                _isLockingHorizontalCenter = false;
            }
        }

        private Rect GetCurrentScreenWorkingArea()
        {
            try
            {
                if (Hwnd != IntPtr.Zero && GetWindowRect(Hwnd, out var rect))
                {
                    var probeX = rect.Left + Math.Max(1, (rect.Right - rect.Left) / 2);
                    var probeY = rect.Top + Math.Max(1, (rect.Bottom - rect.Top) / 2);
                    var screen = Forms.Screen.FromPoint(new System.Drawing.Point(probeX, probeY));
                    var area = screen.WorkingArea;
                    return ConvertDeviceRectToDip(area.Left, area.Top, area.Width, area.Height);
                }
            }
            catch
            {
            }

            var primaryArea = Forms.Screen.PrimaryScreen?.WorkingArea
                ?? new System.Drawing.Rectangle(0, 0, (int)SystemParameters.PrimaryScreenWidth, (int)SystemParameters.PrimaryScreenHeight);
            return ConvertDeviceRectToDip(primaryArea.Left, primaryArea.Top, primaryArea.Width, primaryArea.Height);
        }

        private Rect ConvertDeviceRectToDip(int left, int top, int width, int height)
        {
            try
            {
                var source = PresentationSource.FromVisual(this);
                if (source?.CompositionTarget != null)
                {
                    var transform = source.CompositionTarget.TransformFromDevice;
                    var topLeft = transform.Transform(new Point(left, top));
                    var bottomRight = transform.Transform(new Point(left + width, top + height));
                    return new Rect(topLeft, bottomRight);
                }

                var dpi = VisualTreeHelper.GetDpi(this);
                return new Rect(
                    left / dpi.DpiScaleX,
                    top / dpi.DpiScaleY,
                    width / dpi.DpiScaleX,
                    height / dpi.DpiScaleY);
            }
            catch
            {
                return new Rect(left, top, width, height);
            }
        }

        private static T? FindVisualParent<T>(DependencyObject? child) where T : DependencyObject
        {
            while (child != null)
            {
                if (child is T typed)
                {
                    return typed;
                }

                child = VisualTreeHelper.GetParent(child);
            }

            return null;
        }

        protected override void OnOpacityChanged(double opacity)
        {
            var color = ((SolidColorBrush)ContentBorder.Background).Color;
            ContentBorder.Background = new SolidColorBrush(Color.FromArgb(
                (byte)(opacity * 255 * 0.88),
                color.R, color.G, color.B));
        }

        public override void UpdateConfig(Dictionary<string, object> config)
        {
            EnsurePersistedStateLoaded();
            TryLoadItemsFromConfig(config);
            if (SanitizeTrackedItems())
            {
                SavePersistedState();
            }
            RenderDockItems();
            WarmUpAppWebView();
        }

        public override Dictionary<string, object> GetConfig()
        {
            NormalizeAppGroups();

            return new Dictionary<string, object>
            {
                ["selectedItems"] = SerializeItemsForConfig(_items),
                ["dockItems"] = SerializeItemsForConfig(_dockItems)
            };
        }
    }
}
