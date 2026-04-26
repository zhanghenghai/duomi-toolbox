using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Globalization;
using System.IO;
using System.Net.Http;
using System.Text;
using System.Text.Json;
using System.Threading.Tasks;
using System.Windows;
using System.Windows.Media;
using System.Windows.Threading;
using WidgetContainer.Services;
using Windows.Devices.Geolocation;

namespace WidgetContainer.Widgets
{
    public partial class WeatherWidgetWindow : WidgetWindow
    {
        private sealed class PersistedLocation
        {
            public string City { get; set; } = "";
            public string CityName { get; set; } = "";
        }

        private sealed class WeatherProxyResponse
        {
            public bool Success { get; set; }
            public string Error { get; set; } = "";
            public string CityId { get; set; } = "";
            public string CityName { get; set; } = "";
            public string UpdateTime { get; set; } = "";
            public List<WeatherDay> Daily { get; set; } = new();
        }

        private sealed class WeatherDay
        {
            public string TempMax { get; set; } = "";
            public string TempMin { get; set; } = "";
            public string TextDay { get; set; } = "";
            public string IconDay { get; set; } = "";
        }

        public override string WidgetType => "weather";

        private readonly DispatcherTimer _timer;
        private readonly HttpClient _httpClient;
        private readonly JsonSerializerOptions _jsonOptions = new()
        {
            PropertyNameCaseInsensitive = true
        };

        private string _city = "";
        private string _cityName = "";
        private bool _hasSavedLocation;
        private bool _persistedLocationLoaded;
        private bool _isShowingNeedLocation = true;

        private const string LegacyDefaultCityId = "101010100";

        private string _cachedTemp = "--";
        private string _cachedDesc = "加载中...";
        private string _cachedIcon = "☁️";
        private DateTime _lastUpdate = DateTime.MinValue;

        public WeatherWidgetWindow()
        {
            InitializeComponent();

            var handler = new HttpClientHandler
            {
                AutomaticDecompression =
                    System.Net.DecompressionMethods.GZip |
                    System.Net.DecompressionMethods.Deflate
            };

            _httpClient = new HttpClient(handler)
            {
                Timeout = TimeSpan.FromSeconds(12)
            };

            _timer = new DispatcherTimer
            {
                Interval = TimeSpan.FromMinutes(30)
            };
            _timer.Tick += OnTimerTick;
            _timer.Start();

            Loaded += async (_, _) => await FetchWeatherAsync();
        }

        private async void OnTimerTick(object? sender, EventArgs e)
        {
            await FetchWeatherAsync();
        }

        private void EnsurePersistedLocationLoaded()
        {
            if (_persistedLocationLoaded || string.IsNullOrWhiteSpace(WidgetId))
            {
                return;
            }

            _persistedLocationLoaded = true;

            try
            {
                var path = GetPersistedLocationPath();
                if (!File.Exists(path))
                {
                    return;
                }

                var json = File.ReadAllText(path, Encoding.UTF8);
                var saved = JsonSerializer.Deserialize<PersistedLocation>(json, _jsonOptions);
                if (!IsValidSavedLocation(saved?.City, saved?.CityName))
                {
                    return;
                }

                _city = saved!.City;
                _cityName = saved.CityName;
                _hasSavedLocation = true;
            }
            catch (Exception ex)
            {
                Logger.Warning($"[Weather] Failed to load persisted location: {ex.Message}");
            }
        }

        private bool IsValidSavedLocation(string? city, string? cityName)
        {
            return !string.IsNullOrWhiteSpace(city) &&
                   !string.IsNullOrWhiteSpace(cityName) &&
                   !string.Equals(city, LegacyDefaultCityId, StringComparison.Ordinal);
        }

        private bool HasUsableSavedLocation()
        {
            return _hasSavedLocation && IsValidSavedLocation(_city, _cityName);
        }

        private void SavePersistedLocation()
        {
            if (!HasUsableSavedLocation() || string.IsNullOrWhiteSpace(WidgetId))
            {
                return;
            }

            try
            {
                var path = GetPersistedLocationPath();
                var directory = Path.GetDirectoryName(path);
                if (!string.IsNullOrWhiteSpace(directory))
                {
                    Directory.CreateDirectory(directory);
                }

                var json = JsonSerializer.Serialize(new PersistedLocation
                {
                    City = _city,
                    CityName = _cityName
                }, new JsonSerializerOptions { WriteIndented = true });

                File.WriteAllText(path, json, Encoding.UTF8);
            }
            catch (Exception ex)
            {
                Logger.Warning($"[Weather] Failed to save persisted location: {ex.Message}");
            }
        }

        private string GetPersistedLocationPath()
        {
            var appData = Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData);
            var configDir = Path.Combine(appData, "FlutterTools", "config");
            var fileName = $"weather_location_{SanitizeFileName(WidgetId)}.json";
            return Path.Combine(configDir, fileName);
        }

        private static string SanitizeFileName(string input)
        {
            foreach (var invalidChar in Path.GetInvalidFileNameChars())
            {
                input = input.Replace(invalidChar, '_');
            }

            return string.IsNullOrWhiteSpace(input) ? "default" : input;
        }

        private void TryLoadSavedLocationFromConfig(Dictionary<string, object> config)
        {
            if (HasUsableSavedLocation())
            {
                return;
            }

            if (!config.TryGetValue("hasSavedLocation", out var hasSaved) || !TryGetBool(hasSaved))
            {
                return;
            }

            var city = config.TryGetValue("city", out var cityObj) ? cityObj?.ToString() : null;
            var cityName = config.TryGetValue("cityName", out var cityNameObj) ? cityNameObj?.ToString() : null;

            if (!IsValidSavedLocation(city, cityName))
            {
                return;
            }

            _city = city!;
            _cityName = cityName!;
            _hasSavedLocation = true;
            SavePersistedLocation();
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

        private async Task<WeatherProxyResponse?> RequestWeatherAsync(object payload)
        {
            try
            {
                var settings = ProxyApiSettings.Load();
                if (!settings.HasWeatherUrl)
                {
                    Logger.Warning("[Weather] Proxy URL is not configured.");
                    return null;
                }

                var requestBody = JsonSerializer.Serialize(payload);

                using var request = new HttpRequestMessage(HttpMethod.Post, settings.WeatherUrl)
                {
                    Content = new StringContent(requestBody, Encoding.UTF8, "application/json")
                };

                using var response = await _httpClient.SendAsync(request);
                var responseBody = await response.Content.ReadAsStringAsync();

                if (!response.IsSuccessStatusCode)
                {
                    Logger.Warning($"[Weather] Proxy request failed: {(int)response.StatusCode} {response.ReasonPhrase}");
                    return null;
                }

                var data = JsonSerializer.Deserialize<WeatherProxyResponse>(responseBody, _jsonOptions);
                if (data == null)
                {
                    Logger.Warning("[Weather] Proxy returned an empty response body.");
                    return null;
                }

                if (!data.Success)
                {
                    Logger.Warning($"[Weather] Proxy returned an error: {data.Error}");
                    return null;
                }

                return data;
            }
            catch (Exception ex)
            {
                Logger.Warning($"[Weather] Proxy request exception: {ex.Message}");
                return null;
            }
        }

        private void ApplyWeatherResponse(WeatherProxyResponse response)
        {
            if (IsValidSavedLocation(response.CityId, response.CityName))
            {
                _city = response.CityId;
                _cityName = response.CityName;
                _hasSavedLocation = true;
                SavePersistedLocation();
            }

            if (response.Daily.Count == 0)
            {
                return;
            }

            var today = response.Daily[0];
            _cachedTemp = $"{today.TempMax}/{today.TempMin}";
            _cachedDesc = string.IsNullOrWhiteSpace(today.TextDay) ? "未知" : today.TextDay;
            _cachedIcon = GetWeatherIcon(string.IsNullOrWhiteSpace(today.IconDay) ? "100" : today.IconDay);
            _lastUpdate = DateTime.Now;
            _isShowingNeedLocation = false;
            UpdateDisplay();
        }

        private async Task<(double Latitude, double Longitude)?> GetSystemCoordinateAsync(
            bool openSettingsOnAccessDenied = false)
        {
            try
            {
                var accessStatus = await Geolocator.RequestAccessAsync();
                if (accessStatus != GeolocationAccessStatus.Allowed)
                {
                    if (openSettingsOnAccessDenied)
                    {
                        OpenLocationSettings();
                    }

                    return null;
                }

                var geolocator = new Geolocator
                {
                    DesiredAccuracyInMeters = 1000,
                    MovementThreshold = 0
                };

                var getPositionTask = geolocator.GetGeopositionAsync().AsTask();
                var completedTask = await Task.WhenAny(getPositionTask, Task.Delay(TimeSpan.FromSeconds(8)));
                if (completedTask != getPositionTask)
                {
                    Logger.Warning("[Weather] System geolocation timed out.");
                    return null;
                }

                var position = await getPositionTask;
                var point = position.Coordinate.Point.Position;

                if (double.IsNaN(point.Latitude) || double.IsNaN(point.Longitude))
                {
                    return null;
                }

                return (point.Latitude, point.Longitude);
            }
            catch (Exception ex)
            {
                Logger.Warning($"[Weather] Failed to get system geolocation: {ex.Message}");
                return null;
            }
        }

        private async Task FetchWeatherAsync(bool openSettingsOnLocationFailure = false)
        {
            try
            {
                EnsurePersistedLocationLoaded();

                WeatherProxyResponse? response = null;
                var coordinate = await GetSystemCoordinateAsync(openSettingsOnLocationFailure);

                if (coordinate != null)
                {
                    response = await RequestWeatherAsync(new
                    {
                        latitude = coordinate.Value.Latitude,
                        longitude = coordinate.Value.Longitude,
                        days = 3
                    });
                }

                if (response == null && HasUsableSavedLocation())
                {
                    response = await RequestWeatherAsync(new
                    {
                        cityId = _city,
                        cityName = _cityName,
                        days = 3
                    });
                }

                if (response == null)
                {
                    if (!HasUsableSavedLocation())
                    {
                        ShowNeedLocationState();
                    }

                    return;
                }

                ApplyWeatherResponse(response);
            }
            catch (Exception ex)
            {
                Logger.Warning($"[Weather] Failed to refresh weather widget: {ex.Message}");
            }
        }

        private void ShowNeedLocationState()
        {
            _cityName = "获取定位";
            _cachedTemp = "--";
            _cachedDesc = "获取定位";
            _cachedIcon = "📍";
            _lastUpdate = DateTime.MinValue;
            _isShowingNeedLocation = true;
            UpdateDisplay();
        }

        private void UpdateDisplay()
        {
            CityText.Text = $" - {_cityName}";
            TemperatureText.Text = _cachedTemp;
            WeatherDesc.Text = _cachedDesc;
            WeatherIcon.Text = _cachedIcon;

            UpdateTimeText.Text = _lastUpdate == DateTime.MinValue
                ? "更新于 --:--"
                : $"更新于 {_lastUpdate:HH:mm}";
        }

        private void OpenLocationSettings()
        {
            try
            {
                Process.Start(new ProcessStartInfo("ms-settings:privacy-location")
                {
                    UseShellExecute = true
                });
            }
            catch (Exception ex)
            {
                Logger.Warning($"[Weather] Failed to open location settings: {ex.Message}");
            }
        }

        private string GetWeatherIcon(string code)
        {
            return code switch
            {
                "100" or "150" => "☀️",
                "101" or "151" => "🌤️",
                "102" or "152" => "⛅",
                "103" or "153" => "☁️",
                "104" or "154" => "☁️",
                "300" or "301" => "🌦️",
                "302" or "303" or "304" => "⛈️",
                "305" or "306" or "307" or "308" or "309" => "🌧️",
                "400" or "401" or "404" or "405" => "🌨️",
                "402" or "403" => "❄️",
                "500" or "501" or "502" or "503" or "504" => "🌫️",
                "507" or "508" => "🌪️",
                _ => "☁️"
            };
        }

        private void OnContentBorderMouseLeftButtonDown(
            object sender,
            System.Windows.Input.MouseButtonEventArgs e)
        {
            if (_isShowingNeedLocation)
            {
                e.Handled = true;
                OpenLocationSettings();
                return;
            }

            OnHeaderMouseDown(sender, e);
        }

        private async void OnRefreshLocationClick(object sender, RoutedEventArgs e)
        {
            e.Handled = true;
            await FetchWeatherAsync(openSettingsOnLocationFailure: true);
        }

        protected override void OnOpacityChanged(double opacity)
        {
            if (ContentBorder.Background is not SolidColorBrush brush)
            {
                return;
            }

            var color = brush.Color;
            ContentBorder.Background = new SolidColorBrush(Color.FromArgb(
                (byte)(opacity * 255 * 0.88),
                color.R,
                color.G,
                color.B));
        }

        public override void UpdateConfig(Dictionary<string, object> config)
        {
            EnsurePersistedLocationLoaded();
            TryLoadSavedLocationFromConfig(config);
            _ = FetchWeatherAsync();
        }

        public override Dictionary<string, object> GetConfig()
        {
            return new Dictionary<string, object>
            {
                ["city"] = _city,
                ["cityName"] = _cityName,
                ["hasSavedLocation"] = HasUsableSavedLocation()
            };
        }

        protected override void OnClosed(EventArgs e)
        {
            _timer.Stop();
            _httpClient.Dispose();
            base.OnClosed(e);
        }
    }
}
