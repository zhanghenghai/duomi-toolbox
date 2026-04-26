// SoftwarePage 向后兼容性测试
// 验证"工具"菜单中的"桌面小部件"入口仍然可用

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_tools/pages/software_page.dart';
import 'package:flutter_tools/pages/widget_manager_page.dart';

void main() {
  // 设置测试环境
  TestWidgetsFlutterBinding.ensureInitialized();

  group('SoftwarePage 向后兼容性测试', () {
    testWidgets('"日常"标签应该显示"桌面小部件"工具卡片', (WidgetTester tester) async {
      // 构建 SoftwarePage
      await tester.pumpWidget(
        const MaterialApp(
          locale: Locale('zh', 'CN'),
          localizationsDelegates: [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: SoftwarePage(),
        ),
      );

      // 等待页面加载
      await tester.pumpAndSettle();

      // 验证"日常"标签存在
      expect(find.text('日常'), findsOneWidget);

      // 点击"日常"标签（默认应该已经选中）
      // 验证"桌面小部件"卡片存在
      expect(find.text('桌面小部件'), findsOneWidget);
    });

    testWidgets('点击"桌面小部件"卡片应该导航到 WidgetManagerPage', (WidgetTester tester) async {
      // 构建 SoftwarePage
      await tester.pumpWidget(
        const MaterialApp(
          locale: Locale('zh', 'CN'),
          localizationsDelegates: [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: SoftwarePage(),
        ),
      );

      // 等待页面加载
      await tester.pumpAndSettle();

      // 查找"桌面小部件"卡片
      final widgetCard = find.text('桌面小部件');
      expect(widgetCard, findsOneWidget);

      // 点击卡片
      await tester.tap(widgetCard);
      await tester.pumpAndSettle();

      // 验证导航到 WidgetManagerPage
      expect(find.byType(WidgetManagerPage), findsOneWidget);
    });

    testWidgets('"桌面小部件"卡片应该显示正确的描述', (WidgetTester tester) async {
      // 构建 SoftwarePage
      await tester.pumpWidget(
        const MaterialApp(
          locale: Locale('zh', 'CN'),
          localizationsDelegates: [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: SoftwarePage(),
        ),
      );

      // 等待页面加载
      await tester.pumpAndSettle();

      // 验证描述文本存在
      expect(find.text('管理桌面小部件，时钟/监控/便签等'), findsOneWidget);
    });

    testWidgets('"桌面小部件"卡片应该使用 widgets 图标', (WidgetTester tester) async {
      // 构建 SoftwarePage
      await tester.pumpWidget(
        const MaterialApp(
          locale: Locale('zh', 'CN'),
          localizationsDelegates: [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: SoftwarePage(),
        ),
      );

      // 等待页面加载
      await tester.pumpAndSettle();

      // 验证 widgets_outlined 图标存在
      expect(find.byIcon(Icons.widgets_outlined), findsWidgets);
    });
  });
}
