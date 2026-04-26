// 部件菜单功能集成测试
// 验证完整的用户流程

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_tools/main.dart';
import 'package:flutter_tools/pages/widget_manager_page.dart';
import 'package:flutter_tools/pages/software_page.dart';

void main() {
  // 设置测试环境
  TestWidgetsFlutterBinding.ensureInitialized();

  group('部件菜单集成测试', () {
    testWidgets('完整流程：启动应用 -> 访问部件页面 -> 管理小部件', (WidgetTester tester) async {
      // 构建完整应用
      await tester.pumpWidget(const MyApp());
      await tester.pumpAndSettle();

      // 验证应用启动，默认显示"工具"页面
      expect(find.byType(SoftwarePage), findsOneWidget);

      // 点击"部件"导航目标
      await tester.tap(find.text('部件'));
      await tester.pumpAndSettle();

      // 验证导航到 WidgetManagerPage
      expect(find.byType(WidgetManagerPage), findsOneWidget);

      // 验证页面标题
      expect(find.text('桌面小部件'), findsOneWidget);

      // 验证小部件列表显示
      expect(find.text('全部小部件'), findsOneWidget);
    });

    testWidgets('在"部件"和"工具"页面之间切换', (WidgetTester tester) async {
      // 构建完整应用
      await tester.pumpWidget(const MyApp());
      await tester.pumpAndSettle();

      // 点击"部件"
      await tester.tap(find.text('部件'));
      await tester.pumpAndSettle();
      expect(find.byType(WidgetManagerPage), findsOneWidget);

      // 点击"工具"
      await tester.tap(find.text('工具'));
      await tester.pumpAndSettle();
      expect(find.byType(SoftwarePage), findsOneWidget);

      // 再次点击"部件"
      await tester.tap(find.text('部件'));
      await tester.pumpAndSettle();
      expect(find.byType(WidgetManagerPage), findsOneWidget);

      // 验证页面状态保持（使用 IndexedStack）
      expect(find.text('桌面小部件'), findsOneWidget);
    });

    testWidgets('从"工具"菜单访问小部件管理', (WidgetTester tester) async {
      // 构建完整应用
      await tester.pumpWidget(const MyApp());
      await tester.pumpAndSettle();

      // 默认在"工具"页面，验证"日常"标签
      expect(find.text('日常'), findsOneWidget);

      // 查找并点击"桌面小部件"卡片
      final widgetCard = find.text('桌面小部件');
      expect(widgetCard, findsOneWidget);

      await tester.tap(widgetCard);
      await tester.pumpAndSettle();

      // 验证导航到 WidgetManagerPage
      expect(find.byType(WidgetManagerPage), findsOneWidget);
    });

    testWidgets('验证导航状态一致性', (WidgetTester tester) async {
      // 构建完整应用
      await tester.pumpWidget(const MyApp());
      await tester.pumpAndSettle();

      // 从"部件"菜单访问
      await tester.tap(find.text('部件'));
      await tester.pumpAndSettle();

      // 验证"部件"导航目标被选中
      expect(find.byIcon(Icons.widgets), findsOneWidget);

      // 切换到"工具"
      await tester.tap(find.text('工具'));
      await tester.pumpAndSettle();

      // 验证"工具"导航目标被选中
      expect(find.byIcon(Icons.apps), findsOneWidget);

      // 从"工具"页面的"日常"标签访问小部件管理
      final widgetCard = find.text('桌面小部件');
      if (widgetCard.evaluate().isNotEmpty) {
        await tester.tap(widgetCard);
        await tester.pumpAndSettle();

        // 返回后，"工具"导航目标应该仍然被选中
        // （因为这是通过 Navigator.push 进行的模态导航）
        await tester.pageBack();
        await tester.pumpAndSettle();

        expect(find.byIcon(Icons.apps), findsOneWidget);
      }
    });

    testWidgets('验证小部件列表内容', (WidgetTester tester) async {
      // 构建完整应用
      await tester.pumpWidget(const MyApp());
      await tester.pumpAndSettle();

      // 导航到部件页面
      await tester.tap(find.text('部件'));
      await tester.pumpAndSettle();

      // 验证小部件列表中的项目
      expect(find.text('桌面时钟'), findsOneWidget);
      expect(find.text('系统监控'), findsOneWidget);
      expect(find.text('桌面便签'), findsOneWidget);
      expect(find.text('倒计时'), findsOneWidget);
      expect(find.text('快捷启动'), findsOneWidget);
      expect(find.text('天气小部件'), findsOneWidget);
    });
  });
}
