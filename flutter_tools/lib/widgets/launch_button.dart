import 'package:flutter/material.dart';

/// 启动类型枚举
/// 
/// 定义不同的系统工具启动方式
enum LaunchType {
  /// 启动exe进程
  process,
  /// 打开URI协议（如ms-settings:）
  uri,
  /// 打开URL（使用默认浏览器）
  url,
}

/// 快捷启动按钮数据模型
/// 
/// 用于定义快捷启动小部件中的按钮信息
class LaunchButton {
  /// 唯一标识符
  final String id;
  
  /// 按钮标签文本
  final String label;
  
  /// 按钮图标
  final IconData icon;
  
  /// 按钮主题颜色
  final Color color;
  
  /// 启动类型
  final LaunchType type;
  
  /// 启动命令
  /// 根据type不同，可以是exe文件名、URI协议或URL
  final String command;
  
  /// 备用命令（可选）
  /// 当主命令启动失败时尝试的备用命令
  final String? fallback;

  const LaunchButton({
    required this.id,
    required this.label,
    required this.icon,
    required this.color,
    required this.type,
    required this.command,
    this.fallback,
  });

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is LaunchButton &&
          runtimeType == other.runtimeType &&
          id == other.id &&
          label == other.label &&
          type == other.type &&
          command == other.command;

  @override
  int get hashCode => id.hashCode ^ label.hashCode ^ type.hashCode ^ command.hashCode;

  @override
  String toString() {
    return 'LaunchButton{id: $id, label: $label, type: $type, command: $command}';
  }
}
