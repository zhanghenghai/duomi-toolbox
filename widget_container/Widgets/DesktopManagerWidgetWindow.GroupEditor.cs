using System;
using System.IO;
using System.Linq;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Input;
using System.Windows.Media;
using System.Windows.Media.Effects;

namespace WidgetContainer.Widgets
{
    public partial class DesktopManagerWidgetWindow
    {
        /// <summary>
        /// 打开应用分组编辑器（优化版）
        /// </summary>
        private void OpenAppGroupEditorOptimized(string groupId)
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

            // 主容器 - 带圆角和阴影
            var mainBorder = new Border
            {
                CornerRadius = new CornerRadius(16),
                Background = new LinearGradientBrush(
                    new GradientStopCollection
                    {
                        new GradientStop(Color.FromRgb(24, 30, 42), 0.0),
                        new GradientStop(Color.FromRgb(18, 24, 34), 0.6),
                        new GradientStop(Color.FromRgb(20, 26, 38), 1.0)
                    },
                    new Point(0, 0),
                    new Point(1, 1)),
                BorderBrush = new SolidColorBrush(Color.FromArgb(80, 255, 255, 255)),
                BorderThickness = new Thickness(1),
                Effect = new DropShadowEffect
                {
                    Color = Colors.Black,
                    BlurRadius = 30,
                    ShadowDepth = 8,
                    Opacity = 0.5,
                    Direction = 270
                }
            };

            var root = new Grid
            {
                Margin = new Thickness(24)
            };
            root.RowDefinitions.Add(new RowDefinition { Height = GridLength.Auto }); // 标题栏
            root.RowDefinitions.Add(new RowDefinition { Height = GridLength.Auto }); // 组名编辑
            root.RowDefinitions.Add(new RowDefinition { Height = new GridLength(1, GridUnitType.Star) }); // 成员列表
            root.RowDefinitions.Add(new RowDefinition { Height = GridLength.Auto }); // 底部按钮

            // 标题栏
            var titleBar = CreateTitleBar(dialog);
            Grid.SetRow(titleBar, 0);
            root.Children.Add(titleBar);

            // 组名编辑区域
            var nameBox = new TextBox();
            var namePanel = CreateNameEditPanel(group, nameBox);
            Grid.SetRow(namePanel, 1);
            root.Children.Add(namePanel);

            // 成员列表区域
            var membersPanel = new StackPanel { Orientation = Orientation.Vertical };
            var membersBorder = CreateMembersPanel(membersPanel);
            Grid.SetRow(membersBorder, 2);
            root.Children.Add(membersBorder);

            // 底部按钮区域
            var footerPanel = CreateFooterPanel(dialog, groupId);
            Grid.SetRow(footerPanel, 3);
            root.Children.Add(footerPanel);

            mainBorder.Child = root;
            dialog.Content = mainBorder;

            // 刷新成员列表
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
                    var memberCard = CreateMemberCard(member, dialog, RefreshMembers);
                    membersPanel.Children.Add(memberCard);
                }
            }

            // 保存组名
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

                ShowSuccessToast(dialog, $"已将组名更新为 \"{normalizedName}\"");
            }

            // 绑定保存事件
            var saveButton = (Button)((Grid)namePanel.Child).Children[2];
            saveButton.Click += (_, _) => SaveGroupName();
            nameBox.KeyDown += (_, e) =>
            {
                if (e.Key == Key.Enter)
                {
                    e.Handled = true;
                    SaveGroupName();
                }
            };

            // 绑定解散事件
            var dissolveButton = (Button)((Grid)footerPanel).Children[0];
            dissolveButton.Click += (_, _) =>
            {
                var latestGroup = GetAppGroupById(groupId);
                if (latestGroup == null)
                {
                    dialog.Close();
                    return;
                }

                var confirmed = ShowConfirmDialog(
                    dialog,
                    "解散分组",
                    $"确认要解散 \"{GetNormalizedGroupName(latestGroup.GroupName)}\" 吗？\n解散后应用会回到应用列表里。");

                if (confirmed)
                {
                    foreach (var item in GetActiveAppItems().Where(item =>
                                 string.Equals(item.GroupId, groupId, StringComparison.OrdinalIgnoreCase)))
                    {
                        item.GroupId = "";
                        item.GroupName = "";
                    }

                    NormalizeAppGroups();
                    PersistAndRefreshState();
                    dialog.Close();
                }
            };

            // 窗口拖拽
            titleBar.MouseLeftButtonDown += (_, e) =>
            {
                if (e.ClickCount == 1)
                {
                    dialog.DragMove();
                }
            };

            RefreshMembers();
            dialog.ShowDialog();
        }

        private Grid CreateTitleBar(Window dialog)
        {
            var titleBar = new Grid
            {
                Margin = new Thickness(0, 0, 0, 20)
            };
            titleBar.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });
            titleBar.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });

            var titlePanel = new StackPanel
            {
                Orientation = Orientation.Vertical
            };
            titlePanel.Children.Add(new TextBlock
            {
                Text = "应用分组",
                FontSize = 22,
                FontWeight = FontWeights.Bold,
                FontFamily = new FontFamily("Microsoft YaHei UI"),
                Foreground = Brushes.White
            });
            titlePanel.Children.Add(new TextBlock
            {
                Text = "可修改组名、移出成员，或直接解散当前分组",
                Margin = new Thickness(0, 6, 0, 0),
                Foreground = new SolidColorBrush(Color.FromArgb(180, 255, 255, 255)),
                FontSize = 12,
                FontFamily = new FontFamily("Microsoft YaHei UI")
            });
            titleBar.Children.Add(titlePanel);

            // 关闭按钮
            var closeButton = new Button
            {
                Content = new TextBlock
                {
                    Text = "\uE711",
                    FontFamily = new FontFamily("Segoe MDL2 Assets"),
                    FontSize = 14,
                    Foreground = new SolidColorBrush(Color.FromArgb(220, 255, 255, 255))
                },
                Width = 36,
                Height = 36,
                Background = Brushes.Transparent,
                BorderBrush = Brushes.Transparent,
                Cursor = Cursors.Hand,
                ToolTip = "关闭"
            };
            closeButton.Click += (_, _) => dialog.Close();
            Grid.SetColumn(closeButton, 1);
            titleBar.Children.Add(closeButton);

            return titleBar;
        }

        private Border CreateNameEditPanel(DesktopManagerAppGroup group, TextBox nameBox)
        {
            var namePanel = new Border
            {
                Margin = new Thickness(0, 0, 0, 18),
                Padding = new Thickness(16, 14, 16, 14),
                CornerRadius = new CornerRadius(12),
                Background = new SolidColorBrush(Color.FromArgb(40, 255, 255, 255)),
                BorderBrush = new SolidColorBrush(Color.FromArgb(60, 255, 255, 255)),
                BorderThickness = new Thickness(1)
            };

            var nameGrid = new Grid();
            nameGrid.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });
            nameGrid.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });
            nameGrid.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });

            var nameLabel = new TextBlock
            {
                Text = "组名称",
                VerticalAlignment = VerticalAlignment.Center,
                Margin = new Thickness(0, 0, 14, 0),
                FontSize = 13,
                FontWeight = FontWeights.SemiBold,
                FontFamily = new FontFamily("Microsoft YaHei UI"),
                Foreground = new SolidColorBrush(Color.FromArgb(220, 255, 255, 255))
            };
            nameGrid.Children.Add(nameLabel);

            nameBox.Text = GetNormalizedGroupName(group.GroupName);
            nameBox.Padding = new Thickness(12, 8, 12, 8);
            nameBox.BorderThickness = new Thickness(1);
            nameBox.BorderBrush = new SolidColorBrush(Color.FromArgb(100, 255, 255, 255));
            nameBox.Background = new SolidColorBrush(Color.FromArgb(50, 255, 255, 255));
            nameBox.Foreground = Brushes.White;
            nameBox.FontSize = 13;
            nameBox.FontFamily = new FontFamily("Microsoft YaHei UI");
            nameBox.CaretBrush = Brushes.White;
            nameBox.VerticalContentAlignment = VerticalAlignment.Center;
            Grid.SetColumn(nameBox, 1);
            nameGrid.Children.Add(nameBox);

            var saveNameButton = CreateStyledButton("保存名称", Color.FromRgb(70, 130, 255), 90);
            saveNameButton.Margin = new Thickness(12, 0, 0, 0);
            Grid.SetColumn(saveNameButton, 2);
            nameGrid.Children.Add(saveNameButton);

            namePanel.Child = nameGrid;
            return namePanel;
        }

        private Border CreateMembersPanel(StackPanel membersPanel)
        {
            var membersBorder = new Border
            {
                CornerRadius = new CornerRadius(14),
                Padding = new Thickness(16),
                Background = new SolidColorBrush(Color.FromArgb(35, 255, 255, 255)),
                BorderBrush = new SolidColorBrush(Color.FromArgb(55, 255, 255, 255)),
                BorderThickness = new Thickness(1)
            };

            var membersScroll = new ScrollViewer
            {
                VerticalScrollBarVisibility = ScrollBarVisibility.Auto,
                HorizontalScrollBarVisibility = ScrollBarVisibility.Disabled
            };
            membersScroll.Content = membersPanel;
            membersBorder.Child = membersScroll;

            return membersBorder;
        }

        private Grid CreateFooterPanel(Window dialog, string groupId)
        {
            var footerPanel = new Grid
            {
                Margin = new Thickness(0, 18, 0, 0)
            };
            footerPanel.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });
            footerPanel.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });

            var dissolveButton = CreateStyledButton("解散分组", Color.FromRgb(220, 60, 60), 100);
            footerPanel.Children.Add(dissolveButton);

            var closeButton = CreateStyledButton("关闭", Color.FromRgb(60, 70, 85), 100);
            closeButton.HorizontalAlignment = HorizontalAlignment.Right;
            closeButton.Click += (_, _) => dialog.Close();
            Grid.SetColumn(closeButton, 1);
            footerPanel.Children.Add(closeButton);

            return footerPanel;
        }

        private Border CreateMemberCard(DesktopManagerItem member, Window parentDialog, Action onRefresh)
        {
            var card = new Border
            {
                Margin = new Thickness(0, 0, 0, 10),
                Padding = new Thickness(12),
                CornerRadius = new CornerRadius(10),
                Background = new SolidColorBrush(Color.FromArgb(45, 255, 255, 255)),
                BorderBrush = new SolidColorBrush(Color.FromArgb(50, 255, 255, 255)),
                BorderThickness = new Thickness(1)
            };

            var grid = new Grid();
            grid.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });
            grid.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });
            grid.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });
            grid.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });

            // 图标
            var iconBorder = new Border
            {
                Width = 40,
                Height = 40,
                Padding = new Thickness(8),
                CornerRadius = new CornerRadius(10),
                Background = new SolidColorBrush(Color.FromArgb(50, 255, 255, 255)),
                BorderBrush = new SolidColorBrush(Color.FromArgb(60, 255, 255, 255)),
                BorderThickness = new Thickness(1),
                Child = CreateItemIconElement(member, 20, true)
            };
            grid.Children.Add(iconBorder);

            // 信息
            var infoPanel = new StackPanel
            {
                Orientation = Orientation.Vertical,
                Margin = new Thickness(12, 0, 0, 0),
                VerticalAlignment = VerticalAlignment.Center
            };
            infoPanel.Children.Add(new TextBlock
            {
                Text = member.Label,
                FontSize = 13,
                FontWeight = FontWeights.SemiBold,
                FontFamily = new FontFamily("Microsoft YaHei UI"),
                Foreground = Brushes.White
            });
            infoPanel.Children.Add(new TextBlock
            {
                Text = Path.GetFileName(member.Path),
                FontSize = 11,
                Margin = new Thickness(0, 3, 0, 0),
                Foreground = new SolidColorBrush(Color.FromArgb(160, 255, 255, 255)),
                FontFamily = new FontFamily("Microsoft YaHei UI"),
                TextTrimming = TextTrimming.CharacterEllipsis
            });
            Grid.SetColumn(infoPanel, 1);
            grid.Children.Add(infoPanel);

            // 打开按钮
            var openButton = CreateStyledButton("打开", Color.FromRgb(70, 130, 255), 70);
            openButton.Margin = new Thickness(10, 0, 0, 0);
            openButton.Click += (_, _) =>
            {
                OpenManagedItem(member);
                parentDialog.Close();
            };
            Grid.SetColumn(openButton, 2);
            grid.Children.Add(openButton);

            // 移出分组按钮
            var ungroupButton = CreateStyledButton("移出分组", Color.FromRgb(180, 90, 60), 85);
            ungroupButton.Margin = new Thickness(10, 0, 0, 0);
            ungroupButton.Click += (_, _) =>
            {
                member.GroupId = "";
                member.GroupName = "";
                NormalizeAppGroups();
                PersistAndRefreshState();
                onRefresh();
            };
            Grid.SetColumn(ungroupButton, 3);
            grid.Children.Add(ungroupButton);

            card.Child = grid;

            // 悬停效果
            card.MouseEnter += (_, _) =>
            {
                card.Background = new SolidColorBrush(Color.FromArgb(55, 255, 255, 255));
                card.BorderBrush = new SolidColorBrush(Color.FromArgb(70, 255, 255, 255));
            };
            card.MouseLeave += (_, _) =>
            {
                card.Background = new SolidColorBrush(Color.FromArgb(45, 255, 255, 255));
                card.BorderBrush = new SolidColorBrush(Color.FromArgb(50, 255, 255, 255));
            };

            return card;
        }
    }
}
