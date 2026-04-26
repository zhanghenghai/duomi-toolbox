using System;
using System.Collections.Generic;
using System.Net.Http;
using System.Speech.Synthesis;
using System.Text;
using System.Text.Json;
using System.Threading.Tasks;
using System.Windows;
using WidgetContainer.Services;

namespace WidgetContainer.Widgets
{
    public partial class TranslateWidgetWindow : WidgetWindow
    {
        private sealed class LanguageOption
        {
            public LanguageOption(string code, string displayName)
            {
                Code = code;
                DisplayName = displayName;
            }

            public string Code { get; }
            public string DisplayName { get; }
        }

        public override string WidgetType => "translate";

        private const string DefaultResultText = "翻译结果将显示在这里";
        private static readonly HttpClient HttpClient = new()
        {
            Timeout = TimeSpan.FromSeconds(12)
        };

        private readonly SpeechSynthesizer _speechSynthesizer = new();
        private readonly List<LanguageOption> _languages = new()
        {
            new LanguageOption("auto", "自动检测"),
            new LanguageOption("zh", "中文"),
            new LanguageOption("en", "英语"),
            new LanguageOption("jp", "日语"),
            new LanguageOption("kor", "韩语"),
            new LanguageOption("fra", "法语"),
            new LanguageOption("spa", "西班牙语"),
            new LanguageOption("ru", "俄语"),
            new LanguageOption("de", "德语"),
            new LanguageOption("it", "意大利语")
        };

        private bool _isPlaying;

        public TranslateWidgetWindow()
        {
            InitializeComponent();
            InitializeTts();
            ResultTextBlock.Text = DefaultResultText;
        }

        private void InitializeTts()
        {
            try
            {
                _speechSynthesizer.SetOutputToDefaultAudioDevice();
                _speechSynthesizer.Rate = 0;
                _speechSynthesizer.Volume = 100;
            }
            catch (Exception ex)
            {
                Logger.Warning($"[TranslateWidget] Failed to initialize TTS: {ex.Message}");
            }
        }

        private void Window_Loaded(object sender, RoutedEventArgs e)
        {
            InitializeLanguageCombos();
        }

        private void InitializeLanguageCombos()
        {
            FromLangCombo.Items.Clear();
            ToLangCombo.Items.Clear();

            foreach (var language in _languages)
            {
                FromLangCombo.Items.Add(language.DisplayName);
                if (!string.Equals(language.Code, "auto", StringComparison.Ordinal))
                {
                    ToLangCombo.Items.Add(language.DisplayName);
                }
            }

            FromLangCombo.SelectedIndex = 0;
            ToLangCombo.SelectedIndex = 0;
        }

        private async void TranslateButton_Click(object sender, RoutedEventArgs e)
        {
            var query = InputTextBox.Text.Trim();
            if (string.IsNullOrWhiteSpace(query))
            {
                return;
            }

            var fromDisplay = FromLangCombo.SelectedItem?.ToString() ?? "自动检测";
            var toDisplay = ToLangCombo.SelectedItem?.ToString() ?? "中文";
            var from = ResolveLanguageCode(fromDisplay);
            var to = ResolveLanguageCode(toDisplay);

            TranslateButton.IsEnabled = false;
            TranslateButton.Content = "翻译中...";
            ResultTextBlock.Text = string.Empty;

            try
            {
                var settings = ProxyApiSettings.Load();
                if (!settings.HasTranslateUrl)
                {
                    ResultTextBlock.Text = "翻译接口未配置";
                    return;
                }

                var payload = JsonSerializer.Serialize(new
                {
                    q = query,
                    from,
                    to
                });

                using var request = new HttpRequestMessage(HttpMethod.Post, settings.TranslateUrl)
                {
                    Content = new StringContent(payload, Encoding.UTF8, "application/json")
                };

                using var response = await HttpClient.SendAsync(request);
                var responseBody = await response.Content.ReadAsStringAsync();

                using var document = JsonDocument.Parse(responseBody);
                var root = document.RootElement;
                var success = root.TryGetProperty("success", out var successElement) &&
                              successElement.ValueKind == JsonValueKind.True;

                if (!response.IsSuccessStatusCode || !success)
                {
                    var errorMessage = root.TryGetProperty("error", out var errorElement)
                        ? errorElement.GetString()
                        : $"代理调用失败: {(int)response.StatusCode}";

                    ResultTextBlock.Text = $"错误: {errorMessage}";
                    return;
                }

                if (root.TryGetProperty("result", out var resultElement))
                {
                    ResultTextBlock.Text = resultElement.GetString() ?? string.Empty;
                    return;
                }

                if (root.TryGetProperty("transResult", out var transResultElement) &&
                    transResultElement.ValueKind == JsonValueKind.Array)
                {
                    var builder = new StringBuilder();
                    foreach (var item in transResultElement.EnumerateArray())
                    {
                        if (!item.TryGetProperty("dst", out var dstElement))
                        {
                            continue;
                        }

                        var text = dstElement.GetString();
                        if (string.IsNullOrWhiteSpace(text))
                        {
                            continue;
                        }

                        if (builder.Length > 0)
                        {
                            builder.AppendLine();
                        }

                        builder.Append(text);
                    }

                    ResultTextBlock.Text = builder.Length > 0 ? builder.ToString() : DefaultResultText;
                    return;
                }

                ResultTextBlock.Text = DefaultResultText;
            }
            catch (Exception ex)
            {
                ResultTextBlock.Text = $"翻译失败: {ex.Message}";
                Logger.Error($"[TranslateWidget] Proxy request failed: {ex.Message}");
            }
            finally
            {
                TranslateButton.IsEnabled = true;
                TranslateButton.Content = "翻译";
            }
        }

        private string ResolveLanguageCode(string displayName)
        {
            foreach (var language in _languages)
            {
                if (string.Equals(language.DisplayName, displayName, StringComparison.Ordinal))
                {
                    return language.Code;
                }
            }

            return "auto";
        }

        private void SwapLanguages_Click(object sender, RoutedEventArgs e)
        {
            var fromDisplay = FromLangCombo.SelectedItem?.ToString() ?? string.Empty;
            var toDisplay = ToLangCombo.SelectedItem?.ToString() ?? string.Empty;

            if (string.Equals(fromDisplay, "自动检测", StringComparison.Ordinal))
            {
                return;
            }

            for (var index = 0; index < ToLangCombo.Items.Count; index++)
            {
                if (string.Equals(ToLangCombo.Items[index]?.ToString(), fromDisplay, StringComparison.Ordinal))
                {
                    ToLangCombo.SelectedIndex = index;
                    break;
                }
            }

            for (var index = 0; index < FromLangCombo.Items.Count; index++)
            {
                if (string.Equals(FromLangCombo.Items[index]?.ToString(), toDisplay, StringComparison.Ordinal))
                {
                    FromLangCombo.SelectedIndex = index;
                    break;
                }
            }
        }

        private void CopyButton_Click(object sender, RoutedEventArgs e)
        {
            try
            {
                var result = ResultTextBlock.Text;
                if (string.IsNullOrWhiteSpace(result) ||
                    string.Equals(result, DefaultResultText, StringComparison.Ordinal))
                {
                    return;
                }

                Clipboard.SetText(result);

                var originalContent = CopyButton.Content;
                CopyButton.Content = "已复制";
                CopyButton.IsEnabled = false;

                Task.Delay(1500).ContinueWith(_ =>
                {
                    Dispatcher.Invoke(() =>
                    {
                        CopyButton.Content = originalContent;
                        CopyButton.IsEnabled = true;
                    });
                });
            }
            catch (Exception ex)
            {
                Logger.Warning($"[TranslateWidget] Failed to copy translation result: {ex.Message}");
            }
        }

        private async void PlayButton_Click(object sender, RoutedEventArgs e)
        {
            try
            {
                var result = ResultTextBlock.Text;
                if (string.IsNullOrWhiteSpace(result) ||
                    string.Equals(result, DefaultResultText, StringComparison.Ordinal) ||
                    result.StartsWith("错误:", StringComparison.Ordinal))
                {
                    return;
                }

                if (_isPlaying)
                {
                    _speechSynthesizer.SpeakAsyncCancelAll();
                    _isPlaying = false;
                    PlayButton.Content = "播放";
                    return;
                }

                _isPlaying = true;
                PlayButton.Content = "停止";

                await Task.Run(() => _speechSynthesizer.SpeakAsync(result));

                _isPlaying = false;
                PlayButton.Content = "播放";
            }
            catch (Exception ex)
            {
                _isPlaying = false;
                PlayButton.Content = "播放";
                Logger.Warning($"[TranslateWidget] Failed to play TTS: {ex.Message}");
            }
        }

        protected override void OnOpacityChanged(double opacity)
        {
            if (ContentBorder != null)
            {
                ContentBorder.Opacity = opacity;
            }
        }

        public override void UpdateConfig(Dictionary<string, object> config)
        {
        }

        public override Dictionary<string, object> GetConfig() => new();
    }
}
