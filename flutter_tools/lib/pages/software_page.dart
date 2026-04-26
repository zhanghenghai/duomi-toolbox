import 'package:flutter/material.dart';
import 'package:flutter_tools/pages/what_to_eat_page.dart';
import 'package:flutter_tools/pages/note_page.dart';
import 'package:flutter_tools/pages/alarm_page.dart';
import 'package:flutter_tools/pages/pomodoro_page.dart';
import 'package:flutter_tools/pages/countdown_page.dart';
import 'package:flutter_tools/pages/decision_page.dart';
import 'package:flutter_tools/pages/anniversary_page.dart';
import 'package:flutter_tools/pages/time_screen_page.dart';
import 'package:flutter_tools/pages/weather_page.dart';
import 'package:flutter_tools/pages/calendar_page.dart';
import 'package:flutter_tools/pages/calculator_page.dart';
import 'package:flutter_tools/pages/translate_page.dart';
import 'package:flutter_tools/pages/integrator_page.dart';
import 'package:flutter_tools/pages/scoreboard_page.dart';
import 'package:flutter_tools/pages/unit_converter_page.dart';
import 'package:flutter_tools/pages/currency_converter_page.dart';
import 'package:flutter_tools/pages/mortgage_calculator_page.dart';
import 'package:flutter_tools/pages/time_calculator_page.dart';
import 'package:flutter_tools/pages/color_converter_page.dart';
import 'package:flutter_tools/pages/base_converter_page.dart';
import 'package:flutter_tools/pages/password_generator_page.dart';
import 'package:flutter_tools/pages/qrcode_tool_page.dart';
import 'package:flutter_tools/pages/formatter_page.dart';
import 'package:flutter_tools/pages/regex_tester_page.dart';
import 'package:flutter_tools/pages/base64_tool_page.dart';
import 'package:flutter_tools/pages/hash_calculator_page.dart';
import 'package:flutter_tools/pages/timestamp_converter_page.dart';
import 'package:flutter_tools/pages/url_encoder_page.dart';
import 'package:flutter_tools/pages/uuid_generator_page.dart';
import 'package:flutter_tools/pages/text_diff_page.dart';
import 'package:flutter_tools/pages/cron_generator_page.dart';
import 'package:flutter_tools/pages/ip_tool_page.dart';
import 'package:flutter_tools/pages/screenshot_tool_page.dart';
import 'package:flutter_tools/pages/pdf_info_page.dart';
import 'package:flutter_tools/pages/pdf_merge_page.dart';
import 'package:flutter_tools/pages/image_to_pdf_page.dart';
import 'package:flutter_tools/pages/markdown_editor_page.dart';
import 'package:flutter_tools/pages/text_formatter_page.dart';
import 'package:flutter_tools/pages/batch_rename_page.dart';
import 'package:flutter_tools/pages/chart_generator_page.dart';
import 'package:flutter_tools/pages/business_card_page.dart';
import 'package:flutter_tools/pages/color_scheme_page.dart';
import 'package:flutter_tools/pages/system_info_page.dart';
import 'package:flutter_tools/pages/port_scanner_page.dart';
import 'package:flutter_tools/pages/netstat_page.dart';
import 'package:flutter_tools/pages/ping_tool_page.dart';
import 'package:flutter_tools/pages/process_manager_page.dart';
import 'package:flutter_tools/pages/clipboard_history_page.dart';
import 'package:flutter_tools/pages/file_search_page.dart';
import 'package:flutter_tools/pages/image_browser_page.dart';
import 'package:flutter_tools/pages/image_color_picker_page.dart';
import 'package:flutter_tools/pages/image_compress_page.dart';
import 'package:flutter_tools/pages/image_convert_page.dart';
import 'package:flutter_tools/pages/image_info_page.dart';
import 'package:flutter_tools/pages/image_rename_page.dart';
import 'package:flutter_tools/pages/image_watermark_page.dart';
import 'package:flutter_tools/pages/image_crop_page.dart';
import 'package:flutter_tools/pages/image_rotate_page.dart';
import 'package:flutter_tools/pages/image_color_page.dart';
import 'package:flutter_tools/pages/gif_tool_page.dart';
import 'package:flutter_tools/pages/ico_generator_page.dart';
import 'package:flutter_tools/pages/image_to_base64_page.dart';
import 'package:flutter_tools/pages/base64_to_image_page.dart';
import 'package:flutter_tools/pages/eye_care_page.dart';
import 'package:flutter_tools/pages/accounting_page.dart';
import 'package:flutter_tools/pages/bmi_calculator_page.dart';
import 'package:flutter_tools/pages/widget_manager_page.dart';
import 'package:flutter_tools/pages/text_encryption_page.dart';
import 'package:flutter_tools/pages/api_tester_page.dart';
import 'package:flutter_tools/pages/password_manager_page.dart';
import 'package:flutter_tools/pages/water_reminder_page.dart';
import 'package:flutter_tools/pages/word_count_page.dart';
import 'package:flutter_tools/pages/kinship_calculator_page.dart';
import 'package:flutter_tools/pages/date_calculator_page.dart';

class SoftwarePage extends StatelessWidget {
  const SoftwarePage({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    const tabs = [
      Tab(text: '日常'),
      Tab(text: '计算'),
      Tab(text: '办公'),
      Tab(text: '系统'),
      Tab(text: '图片'),
      Tab(text: '开发'),
    ];

    return DefaultTabController(
      length: tabs.length,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('工具'),
          centerTitle: true,
          bottom: TabBar(
            isScrollable: true,
            tabs: tabs,
          ),
        ),
        body: TabBarView(
          children: tabs.map((t) => _CategoryGrid(title: t.text!)).toList(),
        ),
      ),
    );
  }
}

class _CategoryGrid extends StatelessWidget {
  const _CategoryGrid({required this.title});
  final String title;

  @override
  Widget build(BuildContext context) {
    List<_ToolItem> tools;
    if (title == '日常') {
      tools = const [
        _ToolItem(
          title: '吃什么',
          description: '随机推荐今天吃什么',
          icon: Icons.restaurant_outlined,
        ),
        _ToolItem(
          title: '天气',
          description: '查看今日天气情况',
          icon: Icons.wb_sunny_outlined,
        ),
        _ToolItem(
          title: '截图工具',
          description: '全屏截图、延时截图、标注编辑',
          icon: Icons.screenshot_outlined,
        ),
        _ToolItem(
          title: '日历',
          description: '查看日期和节假日',
          icon: Icons.calendar_today_outlined,
        ),
        _ToolItem(
          title: '翻译',
          description: '可配置翻译接口，支持多语种',
          icon: Icons.translate_outlined,
        ),
        _ToolItem(
          title: '闹钟',
          description: '设置定时提醒',
          icon: Icons.alarm_outlined,
        ),
        _ToolItem(
          title: '笔记',
          description: '快速记录想法',
          icon: Icons.note_outlined,
        ),
        _ToolItem(
          title: '番茄钟',
          description: '提高专注力的时间管理工具',
          icon: Icons.timer_outlined,
        ),
        _ToolItem(
          title: '倒计时',
          description: '自定义时间倒计时提醒',
          icon: Icons.hourglass_empty_outlined,
        ),
        _ToolItem(
          title: '做决定',
          description: '随机选择帮你做决定',
          icon: Icons.casino_outlined,
        ),
        _ToolItem(
          title: '纪念日',
          description: '记录重要的纪念日',
          icon: Icons.event_outlined,
        ),
        _ToolItem(
          title: '时间屏幕',
          description: '全屏显示当前时间',
          icon: Icons.access_time_outlined,
        ),
        _ToolItem(
          title: '记账',
          description: '简单收支记录管理',
          icon: Icons.account_balance_wallet_outlined,
        ),
        _ToolItem(
          title: '密码管理器',
          description: '安全存储和管理密码',
          icon: Icons.security_outlined,
        ),
        _ToolItem(
          title: '喝水提醒',
          description: '每日饮水记录和提醒',
          icon: Icons.water_drop_outlined,
        ),
      ];
    } else if (title == '计算') {
      // 计算工具
      tools = [
        const _ToolItem(
          title: '计算器',
          description: '简单计算工具',
          icon: Icons.calculate_outlined,
        ),
        const _ToolItem(
          title: '单位换算',
          description: '长度、重量、温度等单位转换',
          icon: Icons.straighten_outlined,
        ),
        const _ToolItem(
          title: '汇率转换',
          description: '常用货币汇率转换工具',
          icon: Icons.currency_exchange_outlined,
        ),
        const _ToolItem(
          title: '房贷计算',
          description: '等额本息/等额本金计算',
          icon: Icons.home_work_outlined,
        ),
        const _ToolItem(
          title: '时间计算',
          description: '时间差、加减计算',
          icon: Icons.schedule_outlined,
        ),
        const _ToolItem(
          title: '积分器',
          description: '数值积分计算工具',
          icon: Icons.timeline_outlined,
        ),
        const _ToolItem(
          title: '得分计数器',
          description: '两队比分统计，翻牌效果',
          icon: Icons.scoreboard_outlined,
        ),
        const _ToolItem(
          title: '进制转换',
          description: '二/八/十/十六进制互转',
          icon: Icons.code_outlined,
        ),
        const _ToolItem(
          title: 'BMI计算器',
          description: '身体质量指数计算与健康建议',
          icon: Icons.monitor_heart_outlined,
        ),
        const _ToolItem(
          title: '日期计算器',
          description: '日期相差、工作日、年龄计算',
          icon: Icons.calendar_month_outlined,
        ),
        const _ToolItem(
          title: '亲戚称呼',
          description: '亲戚关系称呼计算',
          icon: Icons.family_restroom_outlined,
        ),
      ];
    } else if (title == '办公') {
      // 办公工具
      tools = [
        const _ToolItem(
          title: 'PDF信息查看',
          description: '查看PDF文件详细信息',
          icon: Icons.info_outlined,
        ),
        const _ToolItem(
          title: 'PDF合并',
          description: '合并多个PDF文件',
          icon: Icons.merge_outlined,
        ),
        const _ToolItem(
          title: '图片转PDF',
          description: '将图片转换为PDF文件',
          icon: Icons.image_outlined,
        ),
        const _ToolItem(
          title: 'Markdown编辑器',
          description: '实时预览、导出HTML/PDF',
          icon: Icons.edit_note_outlined,
        ),
        const _ToolItem(
          title: '图表生成器',
          description: '柱状图、饼图、折线图',
          icon: Icons.insert_chart_outlined,
        ),
        const _ToolItem(
          title: '配色方案',
          description: '自动生成和谐配色方案',
          icon: Icons.palette_outlined,
        ),
        const _ToolItem(
          title: '名片生成器',
          description: '电子名片、二维码名片',
          icon: Icons.badge_outlined,
        ),
        const _ToolItem(
          title: '文本格式化',
          description: '大小写转换、去空格、排序去重',
          icon: Icons.text_format_outlined,
        ),
        const _ToolItem(
          title: '批量重命名',
          description: '文件批量重命名、添加序号',
          icon: Icons.drive_file_rename_outline,
        ),
      ];
    } else if (title == '开发') {
      // 开发工具
      tools = [
        const _ToolItem(
          title: '正则表达式测试器',
          description: '实时测试正则表达式匹配',
          icon: Icons.pattern_outlined,
        ),
        const _ToolItem(
          title: 'Base64编解码',
          description: '文本/文件Base64编码解码',
          icon: Icons.transform_outlined,
        ),
        const _ToolItem(
          title: '哈希计算器',
          description: 'MD5/SHA等哈希值计算',
          icon: Icons.tag_outlined,
        ),
        const _ToolItem(
          title: '时间戳转换器',
          description: 'Unix时间戳与日期转换',
          icon: Icons.access_time_outlined,
        ),
        const _ToolItem(
          title: 'URL编解码',
          description: 'URL编码解码和解析',
          icon: Icons.link_outlined,
        ),
        const _ToolItem(
          title: '密码生成器',
          description: '安全随机密码生成工具',
          icon: Icons.lock_outlined,
        ),
        const _ToolItem(
          title: '二维码工具',
          description: '生成文本/链接/WiFi二维码',
          icon: Icons.qr_code_2_outlined,
        ),
        const _ToolItem(
          title: 'JSON/XML格式化',
          description: 'JSON和XML格式化/压缩工具',
          icon: Icons.data_object_outlined,
        ),
        const _ToolItem(
          title: 'UUID生成器',
          description: 'UUID/GUID v1/v4/v5生成',
          icon: Icons.fingerprint_outlined,
        ),
        const _ToolItem(
          title: '文本差异对比',
          description: '左右对比和统一视图',
          icon: Icons.compare_arrows_outlined,
        ),
        const _ToolItem(
          title: 'Cron表达式生成器',
          description: '可视化生成Cron表达式',
          icon: Icons.schedule_outlined,
        ),
        const _ToolItem(
          title: '颜色转换',
          description: 'HEX/RGB/HSL 颜色格式转换',
          icon: Icons.palette_outlined,
        ),
        const _ToolItem(
          title: '文本加密/解密',
          description: 'AES/DES/3DES加密解密工具',
          icon: Icons.enhanced_encryption_outlined,
        ),
        const _ToolItem(
          title: 'API测试工具',
          description: 'HTTP请求测试，类似Postman',
          icon: Icons.api_outlined,
        ),
        const _ToolItem(
          title: '字数统计',
          description: '文本字符数、单词数、行数统计',
          icon: Icons.abc_outlined,
        ),
      ];
    } else if (title == '系统') {
      // 系统工具
      tools = [
        const _ToolItem(
          title: 'IP地址工具',
          description: '子网计算和本机IP查询',
          icon: Icons.router_outlined,
        ),
        const _ToolItem(
          title: '系统信息',
          description: 'CPU、内存、磁盘、环境变量',
          icon: Icons.computer_outlined,
        ),
        const _ToolItem(
          title: '网络测试',
          description: '测试网络连通性',
          icon: Icons.network_ping_outlined,
        ),
        const _ToolItem(
          title: '端口扫描器',
          description: '扫描指定IP的开放端口',
          icon: Icons.radar_outlined,
        ),
        const _ToolItem(
          title: '网络连接',
          description: '查看当前网络连接状态',
          icon: Icons.cable_outlined,
        ),
        const _ToolItem(
          title: '进程管理器',
          description: '查看运行中的进程和内存占用',
          icon: Icons.task_alt_outlined,
        ),
        const _ToolItem(
          title: '剪贴板历史',
          description: '记录复制过的内容',
          icon: Icons.content_paste_outlined,
        ),
        const _ToolItem(
          title: '文件搜索',
          description: '按文件名/扩展名搜索文件',
          icon: Icons.search_outlined,
        ),
      ];
    } else if (title == '图片') {
      // 图片工具
      tools = [
        const _ToolItem(
          title: '图片查看器',
          description: '浏览和查看图片',
          icon: Icons.image_outlined,
        ),
        const _ToolItem(
          title: '图片压缩',
          description: '批量压缩图片减小体积',
          icon: Icons.compress_outlined,
        ),
        const _ToolItem(
          title: '格式转换',
          description: 'JPG/PNG/BMP/GIF互转',
          icon: Icons.transform_outlined,
        ),
        const _ToolItem(
          title: '图片信息',
          description: '查看分辨率、大小等信息',
          icon: Icons.info_outline,
        ),
        const _ToolItem(
          title: '批量重命名',
          description: '批量修改图片文件名',
          icon: Icons.drive_file_rename_outline,
        ),
        const _ToolItem(
          title: '图片水印',
          description: '添加文字水印',
          icon: Icons.branding_watermark_outlined,
        ),
        const _ToolItem(
          title: '图片裁剪',
          description: '自由裁剪或固定比例裁剪',
          icon: Icons.crop,
        ),
        const _ToolItem(
          title: '图片旋转',
          description: '旋转和翻转图片',
          icon: Icons.rotate_90_degrees_ccw,
        ),
        const _ToolItem(
          title: '色彩调整',
          description: '亮度/对比度/饱和度调整',
          icon: Icons.color_lens_outlined,
        ),
        const _ToolItem(
          title: 'GIF工具',
          description: 'GIF拆帧与多图合成GIF',
          icon: Icons.gif,
        ),
        const _ToolItem(
          title: 'ICO生成器',
          description: '生成多尺寸ICO图标',
          icon: Icons.apps,
        ),
        const _ToolItem(
          title: '图片转Base64',
          description: '将图片编码为Base64',
          icon: Icons.image,
        ),
        const _ToolItem(
          title: 'Base64转图片',
          description: '将Base64解码为图片',
          icon: Icons.code,
        ),
        const _ToolItem(
          title: '图片取色器',
          description: '从图片中拾取颜色',
          icon: Icons.colorize,
        ),
      ];
    } else {
      tools = [];
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        int crossAxisCount = 2;
        if (width > 900) {
          crossAxisCount = 5;
        } else if (width > 700)
          crossAxisCount = 4;
        else if (width > 500) crossAxisCount = 3;

        return Padding(
          padding: const EdgeInsets.all(24),
          child: GridView.builder(
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: crossAxisCount,
              mainAxisSpacing: 20,
              crossAxisSpacing: 20,
              childAspectRatio: 3 / 2,
            ),
            itemCount: tools.length,
            itemBuilder: (context, index) {
              final item = tools[index];
              return _ToolCard(item: item);
            },
          ),
        );
      },
    );
  }
}

class _ToolItem {
  final String title;
  final String description;
  final IconData icon;
  const _ToolItem(
      {required this.title, required this.description, required this.icon});
}

class _ToolCard extends StatelessWidget {
  const _ToolCard({required this.item});
  final _ToolItem item;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    // Define color schemes for different tools
    final colorSchemes = [
      {
        'bg': Colors.blue.shade50,
        'primary': Colors.blue,
        'accent': Colors.blue.shade100
      },
      {
        'bg': Colors.green.shade50,
        'primary': Colors.green,
        'accent': Colors.green.shade100
      },
      {
        'bg': Colors.orange.shade50,
        'primary': Colors.orange,
        'accent': Colors.orange.shade100
      },
      {
        'bg': Colors.purple.shade50,
        'primary': Colors.purple,
        'accent': Colors.purple.shade100
      },
      {
        'bg': Colors.red.shade50,
        'primary': Colors.red,
        'accent': Colors.red.shade100
      },
      {
        'bg': Colors.teal.shade50,
        'primary': Colors.teal,
        'accent': Colors.teal.shade100
      },
    ];

    final colorIndex = item.title.hashCode % colorSchemes.length;
    final colors = colorSchemes[colorIndex];

    return Card(
      elevation: 2,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              colors['bg']!,
              colors['accent']!,
            ],
          ),
        ),
        child: InkWell(
          onTap: () {
            if (item.title == '桌面小部件') {
              Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => const WidgetManagerPage(),
              ));
            } else if (item.title == '吃什么') {
              Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => const WhatToEatPage(),
              ));
            } else if (item.title == '天气') {
              Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => const WeatherPage(),
              ));
            } else if (item.title == '截图工具') {
              Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => const ScreenshotToolPage(),
              ));
            } else if (item.title == 'PDF信息查看') {
              Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => const PdfInfoPage(),
              ));
            } else if (item.title == 'PDF合并') {
              Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => const PdfMergePage(),
              ));
            } else if (item.title == '图片转PDF') {
              Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => const ImageToPdfPage(),
              ));
            } else if (item.title == 'Markdown编辑器') {
              Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => const MarkdownEditorPage(),
              ));
            } else if (item.title == '图表生成器') {
              Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => const ChartGeneratorPage(),
              ));
            } else if (item.title == '配色方案') {
              Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => const ColorSchemePage(),
              ));
            } else if (item.title == '名片生成器') {
              Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => const BusinessCardPage(),
              ));
            } else if (item.title == '文本格式化') {
              Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => const TextFormatterPage(),
              ));
            } else if (item.title == '批量重命名') {
              Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => const BatchRenamePage(),
              ));
            } else if (item.title == '笔记') {
              Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => const NotePage(),
              ));
            } else if (item.title == '闹钟') {
              Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => const AlarmPage(),
              ));
            } else if (item.title == '番茄钟') {
              Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => const PomodoroPage(),
              ));
            } else if (item.title == '倒计时') {
              Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => const CountdownPage(),
              ));
            } else if (item.title == '做决定') {
              Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => const DecisionPage(),
              ));
            } else if (item.title == '纪念日') {
              Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => const AnniversaryPage(),
              ));
            } else if (item.title == '时间屏幕') {
              Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => const TimeScreenPage(),
              ));
            } else if (item.title == '日历') {
              Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => const CalendarPage(),
              ));
            } else if (item.title == '计算器') {
              Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => const CalculatorPage(),
              ));
            } else if (item.title == '翻译') {
              Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => const TranslatePage(),
              ));
            } else if (item.title == '积分器') {
              Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => const IntegratorPage(),
              ));
            } else if (item.title == '得分计数器') {
              Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => const ScoreboardPage(),
              ));
            } else if (item.title == '单位换算') {
              Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => const UnitConverterPage(),
              ));
            } else if (item.title == '汇率转换') {
              Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => const CurrencyConverterPage(),
              ));
            } else if (item.title == '房贷计算') {
              Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => const MortgageCalculatorPage(),
              ));
            } else if (item.title == '时间计算') {
              Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => const TimeCalculatorPage(),
              ));
            } else if (item.title == '颜色转换') {
              Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => const ColorConverterPage(),
              ));
            } else if (item.title == '进制转换') {
              Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => const BaseConverterPage(),
              ));
            } else if (item.title == '密码生成器') {
              Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => const PasswordGeneratorPage(),
              ));
            } else if (item.title == '二维码工具') {
              Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => const QRCodeToolPage(),
              ));
            } else if (item.title == 'JSON/XML格式化') {
              Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => const FormatterPage(),
              ));
            } else if (item.title == '正则表达式测试器') {
              Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => const RegexTesterPage(),
              ));
            } else if (item.title == 'Base64编解码') {
              Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => const Base64ToolPage(),
              ));
            } else if (item.title == '哈希计算器') {
              Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => const HashCalculatorPage(),
              ));
            } else if (item.title == '时间戳转换器') {
              Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => const TimestampConverterPage(),
              ));
            } else if (item.title == 'URL编解码') {
              Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => const UrlEncoderPage(),
              ));
            } else if (item.title == 'UUID生成器') {
              Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => const UuidGeneratorPage(),
              ));
            } else if (item.title == '文本差异对比') {
              Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => const TextDiffPage(),
              ));
            } else if (item.title == 'Cron表达式生成器') {
              Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => const CronGeneratorPage(),
              ));
            } else if (item.title == '文本加密/解密') {
              Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => const TextEncryptionPage(),
              ));
            } else if (item.title == 'API测试工具') {
              Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => const ApiTesterPage(),
              ));
            } else if (item.title == 'IP地址工具') {
              Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => const IpToolPage(),
              ));
            } else if (item.title == '系统信息') {
              Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => const SystemInfoPage(),
              ));
            } else if (item.title == '网络测试') {
              Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => const PingToolPage(),
              ));
            } else if (item.title == '端口扫描器') {
              Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => const PortScannerPage(),
              ));
            } else if (item.title == '网络连接') {
              Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => const NetstatPage(),
              ));
            } else if (item.title == '进程管理器') {
              Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => const ProcessManagerPage(),
              ));
            } else if (item.title == '剪贴板历史') {
              Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => const ClipboardHistoryPage(),
              ));
            } else if (item.title == '文件搜索') {
              Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => const FileSearchPage(),
              ));
            } else if (item.title == '图片查看器') {
              Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => const ImageBrowserPage(),
              ));
            } else if (item.title == '图片压缩') {
              Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => const ImageCompressPage(),
              ));
            } else if (item.title == '格式转换') {
              Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => const ImageConvertPage(),
              ));
            } else if (item.title == '图片信息') {
              Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => const ImageInfoPage(),
              ));
            } else if (item.title == '批量重命名') {
              Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => const ImageRenamePage(),
              ));
            } else if (item.title == '图片水印') {
              Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => const ImageWatermarkPage(),
              ));
            } else if (item.title == '图片裁剪') {
              Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => const ImageCropPage(),
              ));
            } else if (item.title == '图片旋转') {
              Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => const ImageRotatePage(),
              ));
            } else if (item.title == '色彩调整') {
              Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => const ImageColorPage(),
              ));
            } else if (item.title == 'GIF工具') {
              Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => const GifToolPage(),
              ));
            } else if (item.title == 'ICO生成器') {
              Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => const IcoGeneratorPage(),
              ));
            } else if (item.title == '图片取色器') {
              Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => const ImageColorPickerPage(),
              ));
            } else if (item.title == 'BMI计算器') {
              Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => const BmiCalculatorPage(),
              ));
            } else if (item.title == '密码管理器') {
              Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => const PasswordManagerPage(),
              ));
            } else if (item.title == '喝水提醒') {
              Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => const WaterReminderPage(),
              ));
            } else if (item.title == '日期计算器') {
              Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => const DateCalculatorPage(),
              ));
            } else if (item.title == '亲戚称呼') {
              Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => const KinshipCalculatorPage(),
              ));
            } else if (item.title == '字数统计') {
              Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => const WordCountPage(),
              ));
            }
          },
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: colors['primary']!.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(
                        item.icon,
                        color: colors['primary'],
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item.title,
                            style: theme.textTheme.titleSmall?.copyWith(
                              color: colors['primary'],
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            item.description,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.textTheme.bodySmall?.color
                                  ?.withOpacity(0.8),
                              fontSize: 11,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    )
                  ],
                ),
                const Spacer(),
                Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(8),
                    boxShadow: [
                      BoxShadow(
                        color: colors['primary']!.withOpacity(0.2),
                        blurRadius: 4,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: FilledButton.icon(
                    onPressed: () {
                      if (item.title == '桌面小部件') {
                        Navigator.of(context).push(MaterialPageRoute(
                          builder: (_) => const WidgetManagerPage(),
                        ));
                      } else if (item.title == '吃什么') {
                        Navigator.of(context).push(MaterialPageRoute(
                          builder: (_) => const WhatToEatPage(),
                        ));
                      } else if (item.title == '天气') {
                        Navigator.of(context).push(MaterialPageRoute(
                          builder: (_) => const WeatherPage(),
                        ));
                      } else if (item.title == '截图工具') {
                        Navigator.of(context).push(MaterialPageRoute(
                          builder: (_) => const ScreenshotToolPage(),
                        ));
                      } else if (item.title == 'PDF信息查看') {
                        Navigator.of(context).push(MaterialPageRoute(
                          builder: (_) => const PdfInfoPage(),
                        ));
                      } else if (item.title == 'PDF合并') {
                        Navigator.of(context).push(MaterialPageRoute(
                          builder: (_) => const PdfMergePage(),
                        ));
                      } else if (item.title == '图片转PDF') {
                        Navigator.of(context).push(MaterialPageRoute(
                          builder: (_) => const ImageToPdfPage(),
                        ));
                      } else if (item.title == 'Markdown编辑器') {
                        Navigator.of(context).push(MaterialPageRoute(
                          builder: (_) => const MarkdownEditorPage(),
                        ));
                      } else if (item.title == '图表生成器') {
                        Navigator.of(context).push(MaterialPageRoute(
                          builder: (_) => const ChartGeneratorPage(),
                        ));
                      } else if (item.title == '配色方案') {
                        Navigator.of(context).push(MaterialPageRoute(
                          builder: (_) => const ColorSchemePage(),
                        ));
                      } else if (item.title == '名片生成器') {
                        Navigator.of(context).push(MaterialPageRoute(
                          builder: (_) => const BusinessCardPage(),
                        ));
                      } else if (item.title == '文本格式化') {
                        Navigator.of(context).push(MaterialPageRoute(
                          builder: (_) => const TextFormatterPage(),
                        ));
                      } else if (item.title == '批量重命名') {
                        Navigator.of(context).push(MaterialPageRoute(
                          builder: (_) => const BatchRenamePage(),
                        ));
                      } else if (item.title == '笔记') {
                        Navigator.of(context).push(MaterialPageRoute(
                          builder: (_) => const NotePage(),
                        ));
                      } else if (item.title == '闹钟') {
                        Navigator.of(context).push(MaterialPageRoute(
                          builder: (_) => const AlarmPage(),
                        ));
                      } else if (item.title == '番茄钟') {
                        Navigator.of(context).push(MaterialPageRoute(
                          builder: (_) => const PomodoroPage(),
                        ));
                      } else if (item.title == '倒计时') {
                        Navigator.of(context).push(MaterialPageRoute(
                          builder: (_) => const CountdownPage(),
                        ));
                      } else if (item.title == '做决定') {
                        Navigator.of(context).push(MaterialPageRoute(
                          builder: (_) => const DecisionPage(),
                        ));
                      } else if (item.title == '纪念日') {
                        Navigator.of(context).push(MaterialPageRoute(
                          builder: (_) => const AnniversaryPage(),
                        ));
                      } else if (item.title == '时间屏幕') {
                        Navigator.of(context).push(MaterialPageRoute(
                          builder: (_) => const TimeScreenPage(),
                        ));
                      } else if (item.title == '记账') {
                        Navigator.of(context).push(MaterialPageRoute(
                          builder: (_) => const AccountingPage(),
                        ));
                      } else if (item.title == '密码管理器') {
                        Navigator.of(context).push(MaterialPageRoute(
                          builder: (_) => const PasswordManagerPage(),
                        ));
                      } else if (item.title == '喝水提醒') {
                        Navigator.of(context).push(MaterialPageRoute(
                          builder: (_) => const WaterReminderPage(),
                        ));
                      } else if (item.title == '日历') {
                        Navigator.of(context).push(MaterialPageRoute(
                          builder: (_) => const CalendarPage(),
                        ));
                      } else if (item.title == '计算器') {
                        Navigator.of(context).push(MaterialPageRoute(
                          builder: (_) => const CalculatorPage(),
                        ));
                      } else if (item.title == '翻译') {
                        Navigator.of(context).push(MaterialPageRoute(
                          builder: (_) => const TranslatePage(),
                        ));
                      } else if (item.title == '积分器') {
                        Navigator.of(context).push(MaterialPageRoute(
                          builder: (_) => const IntegratorPage(),
                        ));
                      } else if (item.title == '得分计数器') {
                        Navigator.of(context).push(MaterialPageRoute(
                          builder: (_) => const ScoreboardPage(),
                        ));
                      } else if (item.title == '单位换算') {
                        Navigator.of(context).push(MaterialPageRoute(
                          builder: (_) => const UnitConverterPage(),
                        ));
                      } else if (item.title == '汇率转换') {
                        Navigator.of(context).push(MaterialPageRoute(
                          builder: (_) => const CurrencyConverterPage(),
                        ));
                      } else if (item.title == '房贷计算') {
                        Navigator.of(context).push(MaterialPageRoute(
                          builder: (_) => const MortgageCalculatorPage(),
                        ));
                      } else if (item.title == '时间计算') {
                        Navigator.of(context).push(MaterialPageRoute(
                          builder: (_) => const TimeCalculatorPage(),
                        ));
                      } else if (item.title == '颜色转换') {
                        Navigator.of(context).push(MaterialPageRoute(
                          builder: (_) => const ColorConverterPage(),
                        ));
                      } else if (item.title == '进制转换') {
                        Navigator.of(context).push(MaterialPageRoute(
                          builder: (_) => const BaseConverterPage(),
                        ));
                      } else if (item.title == '密码生成器') {
                        Navigator.of(context).push(MaterialPageRoute(
                          builder: (_) => const PasswordGeneratorPage(),
                        ));
                      } else if (item.title == '二维码工具') {
                        Navigator.of(context).push(MaterialPageRoute(
                          builder: (_) => const QRCodeToolPage(),
                        ));
                      } else if (item.title == 'JSON/XML格式化') {
                        Navigator.of(context).push(MaterialPageRoute(
                          builder: (_) => const FormatterPage(),
                        ));
                      } else if (item.title == '正则表达式测试器') {
                        Navigator.of(context).push(MaterialPageRoute(
                          builder: (_) => const RegexTesterPage(),
                        ));
                      } else if (item.title == 'Base64编解码') {
                        Navigator.of(context).push(MaterialPageRoute(
                          builder: (_) => const Base64ToolPage(),
                        ));
                      } else if (item.title == '哈希计算器') {
                        Navigator.of(context).push(MaterialPageRoute(
                          builder: (_) => const HashCalculatorPage(),
                        ));
                      } else if (item.title == '时间戳转换器') {
                        Navigator.of(context).push(MaterialPageRoute(
                          builder: (_) => const TimestampConverterPage(),
                        ));
                      } else if (item.title == 'URL编解码') {
                        Navigator.of(context).push(MaterialPageRoute(
                          builder: (_) => const UrlEncoderPage(),
                        ));
                      } else if (item.title == 'UUID生成器') {
                        Navigator.of(context).push(MaterialPageRoute(
                          builder: (_) => const UuidGeneratorPage(),
                        ));
                      } else if (item.title == '文本差异对比') {
                        Navigator.of(context).push(MaterialPageRoute(
                          builder: (_) => const TextDiffPage(),
                        ));
                      } else if (item.title == 'Cron表达式生成器') {
                        Navigator.of(context).push(MaterialPageRoute(
                          builder: (_) => const CronGeneratorPage(),
                        ));
                      } else if (item.title == '文本加密/解密') {
                        Navigator.of(context).push(MaterialPageRoute(
                          builder: (_) => const TextEncryptionPage(),
                        ));
                      } else if (item.title == 'API测试工具') {
                        Navigator.of(context).push(MaterialPageRoute(
                          builder: (_) => const ApiTesterPage(),
                        ));
                      } else if (item.title == 'IP地址工具') {
                        Navigator.of(context).push(MaterialPageRoute(
                          builder: (_) => const IpToolPage(),
                        ));
                      } else if (item.title == '系统信息') {
                        Navigator.of(context).push(MaterialPageRoute(
                          builder: (_) => const SystemInfoPage(),
                        ));
                      } else if (item.title == '网络测试') {
                        Navigator.of(context).push(MaterialPageRoute(
                          builder: (_) => const PingToolPage(),
                        ));
                      } else if (item.title == '端口扫描器') {
                        Navigator.of(context).push(MaterialPageRoute(
                          builder: (_) => const PortScannerPage(),
                        ));
                      } else if (item.title == '网络连接') {
                        Navigator.of(context).push(MaterialPageRoute(
                          builder: (_) => const NetstatPage(),
                        ));
                      } else if (item.title == '进程管理器') {
                        Navigator.of(context).push(MaterialPageRoute(
                          builder: (_) => const ProcessManagerPage(),
                        ));
                      } else if (item.title == '剪贴板历史') {
                        Navigator.of(context).push(MaterialPageRoute(
                          builder: (_) => const ClipboardHistoryPage(),
                        ));
                      } else if (item.title == '文件搜索') {
                        Navigator.of(context).push(MaterialPageRoute(
                          builder: (_) => const FileSearchPage(),
                        ));
                      } else if (item.title == '图片查看器') {
                        Navigator.of(context).push(MaterialPageRoute(
                          builder: (_) => const ImageBrowserPage(),
                        ));
                      } else if (item.title == '图片压缩') {
                        Navigator.of(context).push(MaterialPageRoute(
                          builder: (_) => const ImageCompressPage(),
                        ));
                      } else if (item.title == '格式转换') {
                        Navigator.of(context).push(MaterialPageRoute(
                          builder: (_) => const ImageConvertPage(),
                        ));
                      } else if (item.title == '图片信息') {
                        Navigator.of(context).push(MaterialPageRoute(
                          builder: (_) => const ImageInfoPage(),
                        ));
                      } else if (item.title == '批量重命名') {
                        Navigator.of(context).push(MaterialPageRoute(
                          builder: (_) => const ImageRenamePage(),
                        ));
                      } else if (item.title == '图片水印') {
                        Navigator.of(context).push(MaterialPageRoute(
                          builder: (_) => const ImageWatermarkPage(),
                        ));
                      } else if (item.title == '图片裁剪') {
                        Navigator.of(context).push(MaterialPageRoute(
                          builder: (_) => const ImageCropPage(),
                        ));
                      } else if (item.title == '图片旋转') {
                        Navigator.of(context).push(MaterialPageRoute(
                          builder: (_) => const ImageRotatePage(),
                        ));
                      } else if (item.title == '色彩调整') {
                        Navigator.of(context).push(MaterialPageRoute(
                          builder: (_) => const ImageColorPage(),
                        ));
                      } else if (item.title == 'GIF工具') {
                        Navigator.of(context).push(MaterialPageRoute(
                          builder: (_) => const GifToolPage(),
                        ));
                      } else if (item.title == 'ICO生成器') {
                        Navigator.of(context).push(MaterialPageRoute(
                          builder: (_) => const IcoGeneratorPage(),
                        ));
                      } else if (item.title == '图片取色器') {
                        Navigator.of(context).push(MaterialPageRoute(
                          builder: (_) => const ImageColorPickerPage(),
                        ));
                      } else if (item.title == 'BMI计算器') {
                        Navigator.of(context).push(MaterialPageRoute(
                          builder: (_) => const BmiCalculatorPage(),
                        ));
                      } else if (item.title == '日期计算器') {
                        Navigator.of(context).push(MaterialPageRoute(
                          builder: (_) => const DateCalculatorPage(),
                        ));
                      } else if (item.title == '亲戚称呼') {
                        Navigator.of(context).push(MaterialPageRoute(
                          builder: (_) => const KinshipCalculatorPage(),
                        ));
                      } else if (item.title == '字数统计') {
                        Navigator.of(context).push(MaterialPageRoute(
                          builder: (_) => const WordCountPage(),
                        ));
                      }
                    },
                    icon: const Icon(Icons.open_in_new, size: 14),
                    label: const Text('打开', style: TextStyle(fontSize: 12)),
                    style: FilledButton.styleFrom(
                      backgroundColor: colors['primary'],
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 6),
                      visualDensity: VisualDensity.compact,
                      minimumSize: const Size(0, 28),
                    ),
                  ),
                )
              ],
            ),
          ),
        ),
      ),
    );
  }
}
