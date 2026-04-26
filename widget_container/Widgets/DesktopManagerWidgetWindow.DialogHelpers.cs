using System;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Media;
using System.Windows.Media.Effects;
using System.Windows.Threading;

namespace WidgetContainer.Widgets
{
    public partial class DesktopManagerWidgetWindow
    {
        /// <summary>
        /// 创建样式化按钮
        /// </summary>
        private Button CreateStyledButton(string text, Color baseColor, double minWidth)
        {
            var button = new Button
            {
                Content = text,
                Padding = new Thickness(16, 8, 16, 8),
                MinWidth = minWidth,
                FontSize = 13,
                FontWeight = FontWeights.SemiBold,
                FontFamily = new FontFamily("Microsoft YaHei UI"),
                Foreground = Brushes.White,
                Cursor = System.Windows.Input.Cursors.Hand,
                Background = new SolidColorBrush(baseColor),
                BorderBrush = new SolidColorBrush(Color.FromArgb(80, 255, 255, 255)),
                BorderThickness = new Thickness(1)
            };

            // 创建圆角模板
            var template = new ControlTemplate(typeof(Button));
            var border = new FrameworkElementFactory(typeof(Border));
            border.SetValue(Border.CornerRadiusProperty, new CornerRadius(8));
            border.SetValue(Border.BackgroundProperty, new TemplateBindingExtension(Button.BackgroundProperty));
            border.SetValue(Border.BorderBrushProperty, new TemplateBindingExtension(Button.BorderBrushProperty));
            border.SetValue(Border.BorderThicknessProperty, new TemplateBindingExtension(Button.BorderThicknessProperty));

            var contentPresenter = new FrameworkElementFactory(typeof(ContentPresenter));
            contentPresenter.SetValue(ContentPresenter.HorizontalAlignmentProperty, HorizontalAlignment.Center);
            contentPresenter.SetValue(ContentPresenter.VerticalAlignmentProperty, VerticalAlignment.Center);
            border.AppendChild(contentPresenter);

            template.VisualTree = border;
            button.Template = template;

            // 悬停效果
            var hoverColor = Color.FromArgb(
                baseColor.A,
                (byte)Math.Min(255, baseColor.R + 20),
                (byte)Math.Min(255, baseColor.G + 20),
                (byte)Math.Min(255, baseColor.B + 20));

            var pressColor = Color.FromArgb(
                baseColor.A,
                (byte)Math.Max(0, baseColor.R - 20),
                (byte)Math.Max(0, baseColor.G - 20),
                (byte)Math.Max(0, baseColor.B - 20));

            button.MouseEnter += (_, _) =>
            {
                button.Background = new SolidColorBrush(hoverColor);
            };
            button.MouseLeave += (_, _) =>
            {
                button.Background = new SolidColorBrush(baseColor);
            };
            button.PreviewMouseLeftButtonDown += (_, _) =>
            {
                button.Background = new SolidColorBrush(pressColor);
            };
            button.PreviewMouseLeftButtonUp += (_, _) =>
            {
                button.Background = new SolidColorBrush(button.IsMouseOver ? hoverColor : baseColor);
            };

            return button;
        }

        /// <summary>
        /// 显示成功提示
        /// </summary>
        private void ShowSuccessToast(Window owner, string message)
        {
            var toast = new Window
            {
                Width = 320,
                Height = 80,
                WindowStyle = WindowStyle.None,
                AllowsTransparency = true,
                Background = Brushes.Transparent,
                ShowInTaskbar = false,
                Topmost = true,
                Owner = owner,
                WindowStartupLocation = WindowStartupLocation.CenterOwner
            };

            var border = new Border
            {
                CornerRadius = new CornerRadius(12),
                Background = new SolidColorBrush(Color.FromArgb(240, 40, 180, 100)),
                BorderBrush = new SolidColorBrush(Color.FromArgb(180, 100, 255, 150)),
                BorderThickness = new Thickness(1),
                Effect = new DropShadowEffect
                {
                    Color = Colors.Black,
                    BlurRadius = 20,
                    ShadowDepth = 4,
                    Opacity = 0.4
                },
                Child = new TextBlock
                {
                    Text = message,
                    FontSize = 14,
                    FontFamily = new FontFamily("Microsoft YaHei UI"),
                    Foreground = Brushes.White,
                    TextAlignment = TextAlignment.Center,
                    VerticalAlignment = VerticalAlignment.Center,
                    HorizontalAlignment = HorizontalAlignment.Center,
                    Margin = new Thickness(20)
                }
            };

            toast.Content = border;
            toast.Show();

            var timer = new DispatcherTimer { Interval = TimeSpan.FromSeconds(2) };
            timer.Tick += (_, _) =>
            {
                timer.Stop();
                toast.Close();
            };
            timer.Start();
        }

        /// <summary>
        /// 显示确认对话框
        /// </summary>
        private bool ShowConfirmDialog(Window owner, string title, string message)
        {
            var dialog = new Window
            {
                Title = title,
                Width = 400,
                Height = 200,
                WindowStyle = WindowStyle.None,
                AllowsTransparency = true,
                Background = Brushes.Transparent,
                Owner = owner,
                WindowStartupLocation = WindowStartupLocation.CenterOwner,
                ShowInTaskbar = false
            };

            var result = false;

            var mainBorder = new Border
            {
                CornerRadius = new CornerRadius(14),
                Background = new SolidColorBrush(Color.FromRgb(24, 30, 42)),
                BorderBrush = new SolidColorBrush(Color.FromArgb(80, 255, 255, 255)),
                BorderThickness = new Thickness(1),
                Effect = new DropShadowEffect
                {
                    Color = Colors.Black,
                    BlurRadius = 25,
                    ShadowDepth = 6,
                    Opacity = 0.5
                }
            };

            var grid = new Grid { Margin = new Thickness(24) };
            grid.RowDefinitions.Add(new RowDefinition { Height = GridLength.Auto });
            grid.RowDefinitions.Add(new RowDefinition { Height = new GridLength(1, GridUnitType.Star) });
            grid.RowDefinitions.Add(new RowDefinition { Height = GridLength.Auto });

            // 标题
            var titleText = new TextBlock
            {
                Text = title,
                FontSize = 18,
                FontWeight = FontWeights.Bold,
                FontFamily = new FontFamily("Microsoft YaHei UI"),
                Foreground = Brushes.White,
                Margin = new Thickness(0, 0, 0, 16)
            };
            grid.Children.Add(titleText);

            // 消息
            var messageText = new TextBlock
            {
                Text = message,
                FontSize = 13,
                FontFamily = new FontFamily("Microsoft YaHei UI"),
                Foreground = new SolidColorBrush(Color.FromArgb(200, 255, 255, 255)),
                TextWrapping = TextWrapping.Wrap,
                VerticalAlignment = VerticalAlignment.Center
            };
            Grid.SetRow(messageText, 1);
            grid.Children.Add(messageText);

            // 按钮
            var buttonPanel = new StackPanel
            {
                Orientation = Orientation.Horizontal,
                HorizontalAlignment = HorizontalAlignment.Right,
                Margin = new Thickness(0, 16, 0, 0)
            };

            var cancelButton = CreateStyledButton("取消", Color.FromRgb(60, 70, 85), 80);
            cancelButton.Click += (_, _) =>
            {
                result = false;
                dialog.Close();
            };
            buttonPanel.Children.Add(cancelButton);

            var confirmButton = CreateStyledButton("确认", Color.FromRgb(220, 60, 60), 80);
            confirmButton.Margin = new Thickness(10, 0, 0, 0);
            confirmButton.Click += (_, _) =>
            {
                result = true;
                dialog.Close();
            };
            buttonPanel.Children.Add(confirmButton);

            Grid.SetRow(buttonPanel, 2);
            grid.Children.Add(buttonPanel);

            mainBorder.Child = grid;
            dialog.Content = mainBorder;

            dialog.ShowDialog();
            return result;
        }
    }
}
