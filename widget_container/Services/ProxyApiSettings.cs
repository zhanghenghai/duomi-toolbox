using System.IO;
using System.Text.Json;

namespace WidgetContainer.Services
{
    internal sealed class ProxyApiSettings
    {
        private const string ConfigFileName = "proxy-api.local.json";

        public string TranslateUrl { get; init; } = string.Empty;
        public string WeatherUrl { get; init; } = string.Empty;

        public bool HasTranslateUrl => !string.IsNullOrWhiteSpace(TranslateUrl);
        public bool HasWeatherUrl => !string.IsNullOrWhiteSpace(WeatherUrl);

        public static ProxyApiSettings Load()
        {
            var fileSettings = LoadFromLocalFile();
            return new ProxyApiSettings
            {
                TranslateUrl = FirstNonEmpty(
                    fileSettings?.TranslateUrl,
                    Environment.GetEnvironmentVariable("DUOMI_TRANSLATE_URL")),
                WeatherUrl = FirstNonEmpty(
                    fileSettings?.WeatherUrl,
                    Environment.GetEnvironmentVariable("DUOMI_WEATHER_URL"))
            };
        }

        private static ProxyApiSettings? LoadFromLocalFile()
        {
            var path = Path.Combine(AppContext.BaseDirectory, ConfigFileName);
            if (!File.Exists(path))
            {
                return null;
            }

            try
            {
                using var document = JsonDocument.Parse(File.ReadAllText(path));
                var root = document.RootElement;
                return new ProxyApiSettings
                {
                    TranslateUrl = ReadString(root, "translateUrl"),
                    WeatherUrl = ReadString(root, "weatherUrl")
                };
            }
            catch (Exception error)
            {
                Logger.Warning($"[ProxyApiSettings] Failed to read {ConfigFileName}: {error.Message}");
                return null;
            }
        }

        private static string ReadString(JsonElement root, string name)
        {
            return root.TryGetProperty(name, out var element) &&
                   element.ValueKind == JsonValueKind.String
                ? element.GetString()?.Trim() ?? string.Empty
                : string.Empty;
        }

        private static string FirstNonEmpty(params string?[] values)
        {
            foreach (var value in values)
            {
                if (!string.IsNullOrWhiteSpace(value))
                {
                    return value.Trim();
                }
            }

            return string.Empty;
        }
    }
}
