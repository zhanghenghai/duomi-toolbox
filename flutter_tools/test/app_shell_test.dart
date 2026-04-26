// AppShell 导航功能的 Widget 测试
// 验证"部件"菜单的添加和导航行为

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_tools/app_shell.dart';
import 'package:flutter_tools/pages/widget_manager_page.dart';
import 'package:flutter_tools/pages/software_page.dart';

void main() {
  // 设置测试环境
  TestWidgetsFlutterBinding.ensureInitialized();

  group('AppShell 导航栏渲染测试', () {
    testWidgets('应该显示"部件"导航目标', (WidgetTester tester) async {
      // 构建 AppShell
      await tester.pumpWidget(
        const MaterialApp(
          locale: Locale('zh', 'CN'),
          localizationsDelegates: [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          supportedLocales: [
            Locale('zh', 'CN'),
            Locale('en', 'US'),
          ],
          home: AppShell(),
        ),
      );

      // 验证"部件"导航目标存在
      expect(find.text('部件'), findsOneWidget);
      
      // 验证"部件"图标存在
      expect(find.byIcon(Icons.widgets_outlined), findsOneWidget);
    });

    testWidgets('"部件"导航目标应该位于"工具"之前', (WidgetTester tester) async {
      // 构建 AppShell
      await tester.pumpWidget(
        const MaterialApp(
          locale: Locale('zh', 'CN'),
          localizationsDelegates: [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: AppShell(),
        ),
      );

      // 查找所有导航目标的文本
      final widgetText = find.text('部件');
      final toolsText = find.text('工具');

      // 验证两者都存在
      expect(widgetText, findsOneWidget);
      expect(toolsText, findsOneWidget);

      // 获取它们在屏幕上的位置
      final widgetPosition = tester.getTopLeft(widgetText);
      final toolsPosition = tester.getTopLeft(toolsText);

      // 验证"部件"在"工具"上方（y 坐标更小）
      expect(widgetPosition.dy, lessThan(toolsPosition.dy));
    });

    testWidgets('"部件"导航目标应该使用 widgets 图标', (WidgetTester tester) async {
      // 构建 AppShell
      await tester.pumpWidget(
        const MaterialApp(
          locale: Locale('zh', 'CN'),
          localizationsDelegates: [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: AppShell(),
        ),
      );

      // 验证未选中时使用 widgets_outlined 图标
      expect(find.byIcon(Icons.widgets_outlined), findsOneWidget);
      
      // 点击"部件"导航目标
      await tester.tap(find.text('部件'));
      await tester.pumpAndSettle();

      // 验证选中后使用 widgets 图标
      expect(find.byIcon(Icons.widgets), findsOneWidget);
    });

    testWidgets('应该显示所有四个导航目标', (WidgetTester tester) async {
      // 构建 AppShell
      await tester.pumpWidget(
        const MaterialApp(
          locale: Locale('zh', 'CN'),
          localizationsDelegates: [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: AppShell(),
        ),
      );

      // 验证所有导航目标都存在
      expect(find.text('部件'), findsOneWidget);
      expect(find.text('工具'), findsOneWidget);
      expect(find.text('设置'), findsOneWidget);
      expect(find.text('关于'), findsOneWidget);
    });
  });
}

  group('AppShell 导航行为测试', () {
    testWidgets('点击"部件"导航目标应该显示 WidgetManagerPage', (WidgetTester tester) async {
      // 构建 AppShell
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('zh', 'CN'),
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: const AppShell(),
        ),
      );

      // 点击"部件"导航目标
      await tester.tap(find.text('部件'));
      await tester.pumpAndSettle();

      // 验证 WidgetManagerPage 被显示
      expect(find.byType(WidgetManagerPage), findsOneWidget);
    });

    testWidgets('选中"部件"时应该高亮显示该导航目标', (WidgetTester tester) async {
      // 构建 AppShell
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('zh', 'CN'),
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: const AppShell(),
        ),
      );

      // 点击"部件"导航目标
      await tester.tap(find.text('部件'));
      await tester.pumpAndSettle();

      // 验证选中图标显示
      expect(find.byIcon(Icons.widgets), findsOneWidget);
      expect(find.byIcon(Icons.widgets_outlined), findsNothing);
    });

    testWidgets('在不同页面之间切换时 selectedIndex 应该正确更新', (WidgetTester tester) async {
      // 构建 AppShell
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('zh', 'CN'),
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: const AppShell(),
        ),
      );

      // 默认应该显示"工具"页面（索引 1）
      expect(find.byType(SoftwarePage), findsOneWidget);

      // 点击"部件"导航目标
      await tester.tap(find.text('部件'));
      await tester.pumpAndSettle();

      // 验证显示 WidgetManagerPage
      expect(find.byType(WidgetManagerPage), findsOneWidget);

      // 点击"设置"导航目标
      await tester.tap(find.text('设置'));
      await tester.pumpAndSettle();

      // 验证页面切换（通过检查导航目标的选中状态）
      expect(find.byIcon(Icons.settings), findsOneWidget);

      // 再次点击"部件"
      await tester.tap(find.text('部件'));
      await tester.pumpAndSettle();

      // 验证回到 WidgetManagerPage
      expect(find.byType(WidgetManagerPage), findsOneWidget);
    });

    testWidgets('应用启动时默认显示"工具"页面', (WidgetTester tester) async {
      // 构建 AppShell
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('zh', 'CN'),
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: const AppShell(),
        ),
      );

      // 验证默认显示 SoftwarePage
      expect(find.byType(SoftwarePage), findsOneWidget);
      
      // 验证"工具"导航目标被选中
      expect(find.byIcon(Icons.apps), findsOneWidget);
    });
  });
}
