// 单实例检测服务
// 使用 Windows 命名互斥体防止应用多次启动
// 避免多个托盘图标和资源冲突

import 'dart:async';
import 'dart:ffi';
import 'dart:io';

import 'package:ffi/ffi.dart';
import 'package:flutter/foundation.dart';

/// Win32 API 函数签名
typedef CreateMutexWNative = Int32 Function(
    Pointer<Void> lpMutexAttributes,
    Int32 bInitialOwner,
    Pointer<Utf16> lpName);
typedef CreateMutexWDart = int Function(
    Pointer<Void> lpMutexAttributes,
    int bInitialOwner,
    Pointer<Utf16> lpName);

typedef GetLastErrorNative = Uint32 Function();
typedef GetLastErrorDart = int Function();

typedef CloseHandleNative = Int32 Function(Int32 hObject);
typedef CloseHandleDart = int Function(int hObject);

typedef FindWindowWNative = Int32 Function(
    Pointer<Utf16> lpClassName,
    Pointer<Utf16> lpWindowName);
typedef FindWindowWDart = int Function(
    Pointer<Utf16> lpClassName,
    Pointer<Utf16> lpWindowName);

typedef SetForegroundWindowNative = Int32 Function(Int32 hWnd);
typedef SetForegroundWindowDart = int Function(int hWnd);

typedef ShowWindowNative = Int32 Function(Int32 hWnd, Int32 nCmdShow);
typedef ShowWindowDart = int Function(int hWnd, int nCmdShow);

typedef IsWindowVisibleNative = Int32 Function(Int32 hWnd);
typedef IsWindowVisibleDart = int Function(int hWnd);

typedef IsIconicNative = Int32 Function(Int32 hWnd);
typedef IsIconicDart = int Function(int hWnd);

typedef BringWindowToTopNative = Int32 Function(Int32 hWnd);
typedef BringWindowToTopDart = int Function(int hWnd);

typedef SetWindowPosNative = Int32 Function(
    Int32 hWnd, Int32 hWndInsertAfter, Int32 X, Int32 Y, Int32 cx, Int32 cy, Int32 uFlags);
typedef SetWindowPosDart = int Function(
    int hWnd, int hWndInsertAfter, int X, int Y, int cx, int cy, int uFlags);

typedef GetWindowLongPtrNative = Int32 Function(Int32 hWnd, Int32 nIndex);
typedef GetWindowLongPtrDart = int Function(int hWnd, int nIndex);

typedef SetWindowLongPtrNative = Int32 Function(Int32 hWnd, Int32 nIndex, Int32 dwNewLong);
typedef SetWindowLongPtrDart = int Function(int hWnd, int nIndex, int dwNewLong);

typedef CreateEventWNative = Int32 Function(
    Pointer<Void> lpEventAttributes, Int32 bManualReset, Int32 bInitialState, Pointer<Utf16> lpName);
typedef CreateEventWDart = int Function(
    Pointer<Void> lpEventAttributes, int bManualReset, int bInitialState, Pointer<Utf16> lpName);

typedef SetEventNative = Int32 Function(Int32 hEvent);
typedef SetEventDart = int Function(int hEvent);

typedef WaitForSingleObjectNative = Uint32 Function(Int32 hHandle, Uint32 dwMilliseconds);
typedef WaitForSingleObjectDart = int Function(int hHandle, int dwMilliseconds);

typedef ResetEventNative = Int32 Function(Int32 hEvent);
typedef ResetEventDart = int Function(int hEvent);

/// 错误码
const int errorAlreadyExists = 183;

/// ShowWindow 命令
const int swRestore = 9;
const int swShow = 5;
const int swShowNormal = 1;

/// SetWindowPos 标志
const int hwndTopmost = -1;
const int hwndNoTopmost = -2;
const int swpNosize = 0x0001;
const int swpNomove = 0x0002;
const int swpShowwindow = 0x0040;

/// GetWindowLongPtr / SetWindowLongPtr 索引
const int gwlExstyle = -20;

/// 扩展窗口样式
const int wsExAppwindow = 0x00040000;  // 强制显示在任务栏
const int wsExToolwindow = 0x00000080;  // 工具窗口（不显示在任务栏）

/// WaitForSingleObject 返回值
const int waitObject0 = 0x00000000;
const int waitTimeout = 0x00000102;

/// 单实例检测服务
class SingleInstanceService {
  SingleInstanceService._();
  
  static final SingleInstanceService instance = SingleInstanceService._();
  
  /// 互斥体句柄
  int _mutexHandle = 0;
  
  /// 显示窗口事件句柄
  int _showWindowEventHandle = 0;
  
  /// 互斥体名称（使用应用程序的唯一标识）
  static const String _mutexName = 'Global\\FlutterToolsCatMeow_SingleInstance';
  
  /// 显示窗口事件名称
  static const String _showWindowEventName = 'Global\\FlutterToolsCatMeow_ShowWindow';
  
  /// 窗口标题（用于查找已运行的实例窗口）
  static const String _windowTitle = '多秘工具箱';
  
  /// 事件监听器
  Timer? _eventListener;
  
  /// 显示窗口回调函数
  Future<void> Function()? _showWindowCallback;
  
  /// 设置显示窗口回调函数
  void setShowWindowCallback(Future<void> Function() callback) {
    _showWindowCallback = callback;
    debugPrint('[SingleInstance] 显示窗口回调已设置');
  }
  
  /// 检查是否已有实例在运行，如果没有则创建互斥体
  /// 返回 true 表示这是第一个实例，可以继续运行
  /// 返回 false 表示已有实例在运行
  bool checkAndLock() {
    if (!Platform.isWindows) return true;
    
    try {
      final kernel32 = DynamicLibrary.open('kernel32.dll');
      
      final createMutexW = kernel32.lookupFunction<CreateMutexWNative, CreateMutexWDart>('CreateMutexW');
      final getLastError = kernel32.lookupFunction<GetLastErrorNative, GetLastErrorDart>('GetLastError');
      
      final mutexNamePtr = _mutexName.toNativeUtf16();
      
      try {
        // 创建命名互斥体
        // bInitialOwner = 1 表示立即获取所有权
        _mutexHandle = createMutexW(nullptr, 1, mutexNamePtr);
        
        // 检查是否已经存在
        final error = getLastError();
        
        if (error == errorAlreadyExists) {
          debugPrint('[SingleInstance] 检测到已有实例在运行');
          
          // 触发显示窗口事件
          _triggerShowWindowEvent();
          
          // 清理互斥体句柄
          if (_mutexHandle != 0) {
            final closeHandle = kernel32.lookupFunction<CloseHandleNative, CloseHandleDart>('CloseHandle');
            closeHandle(_mutexHandle);
            _mutexHandle = 0;
          }
          
          return false;
        }
        
        debugPrint('[SingleInstance] 单实例锁定成功');
        
        // 创建显示窗口事件并开始监听
        _createShowWindowEvent();
        _startEventListener();
        
        return true;
      } finally {
        calloc.free(mutexNamePtr);
      }
    } catch (e) {
      debugPrint('[SingleInstance] 检测单实例失败: $e');
      // 出错时允许运行
      return true;
    }
  }
  
  /// 创建显示窗口事件
  void _createShowWindowEvent() {
    try {
      final kernel32 = DynamicLibrary.open('kernel32.dll');
      final createEventW = kernel32.lookupFunction<CreateEventWNative, CreateEventWDart>('CreateEventW');
      
      final eventNamePtr = _showWindowEventName.toNativeUtf16();
      
      try {
        // 创建命名事件（手动重置，初始状态为未触发）
        _showWindowEventHandle = createEventW(nullptr, 1, 0, eventNamePtr);
        
        if (_showWindowEventHandle != 0) {
          debugPrint('[SingleInstance] 显示窗口事件已创建');
        }
      } finally {
        calloc.free(eventNamePtr);
      }
    } catch (e) {
      debugPrint('[SingleInstance] 创建显示窗口事件失败: $e');
    }
  }
  
  /// 触发显示窗口事件（通知已运行的实例显示窗口）
  void _triggerShowWindowEvent() {
    try {
      final kernel32 = DynamicLibrary.open('kernel32.dll');
      final createEventW = kernel32.lookupFunction<CreateEventWNative, CreateEventWDart>('CreateEventW');
      final setEvent = kernel32.lookupFunction<SetEventNative, SetEventDart>('SetEvent');
      final closeHandle = kernel32.lookupFunction<CloseHandleNative, CloseHandleDart>('CloseHandle');
      
      final eventNamePtr = _showWindowEventName.toNativeUtf16();
      
      try {
        // 打开已存在的事件
        final eventHandle = createEventW(nullptr, 1, 0, eventNamePtr);
        
        if (eventHandle != 0) {
          // 触发事件
          setEvent(eventHandle);
          debugPrint('[SingleInstance] 已触发显示窗口事件');
          
          // 关闭句柄
          closeHandle(eventHandle);
        }
      } finally {
        calloc.free(eventNamePtr);
      }
    } catch (e) {
      debugPrint('[SingleInstance] 触发显示窗口事件失败: $e');
    }
  }
  
  /// 开始监听显示窗口事件
  void _startEventListener() {
    if (_showWindowEventHandle == 0) return;
    
    // 使用定时器定期检查事件状态
    _eventListener = Timer.periodic(const Duration(milliseconds: 500), (timer) {
      _checkShowWindowEvent();
    });
    
    debugPrint('[SingleInstance] 事件监听器已启动');
  }
  
  /// 检查显示窗口事件
  void _checkShowWindowEvent() {
    if (_showWindowEventHandle == 0) return;
    
    try {
      final kernel32 = DynamicLibrary.open('kernel32.dll');
      final waitForSingleObject = kernel32.lookupFunction<WaitForSingleObjectNative, WaitForSingleObjectDart>('WaitForSingleObject');
      final resetEvent = kernel32.lookupFunction<ResetEventNative, ResetEventDart>('ResetEvent');
      
      // 非阻塞检查事件状态（超时时间为 0）
      final result = waitForSingleObject(_showWindowEventHandle, 0);
      
      if (result == waitObject0) {
        // 事件被触发，显示窗口
        debugPrint('[SingleInstance] 检测到显示窗口事件');
        _showMainWindow();
        
        // 重置事件状态
        resetEvent(_showWindowEventHandle);
      }
    } catch (e) {
      debugPrint('[SingleInstance] 检查显示窗口事件失败: $e');
    }
  }
  
  /// 显示主窗口（使用回调函数）
  Future<void> _showMainWindow() async {
    try {
      debugPrint('[SingleInstance] 检测到显示窗口请求');
      
      if (_showWindowCallback != null) {
        await _showWindowCallback!();
        debugPrint('[SingleInstance] 窗口显示回调已执行');
      } else {
        debugPrint('[SingleInstance] 警告：显示窗口回调未设置');
      }
    } catch (e) {
      debugPrint('[SingleInstance] 显示主窗口失败: $e');
    }
  }
  
  /// 激活已存在的窗口
  /// 改进版：能够正确处理隐藏到托盘的窗口
  void _activateExistingWindow() {
    try {
      final user32 = DynamicLibrary.open('user32.dll');
      
      final findWindowW = user32.lookupFunction<FindWindowWNative, FindWindowWDart>('FindWindowW');
      final setForegroundWindow = user32.lookupFunction<SetForegroundWindowNative, SetForegroundWindowDart>('SetForegroundWindow');
      final showWindow = user32.lookupFunction<ShowWindowNative, ShowWindowDart>('ShowWindow');
      final isWindowVisible = user32.lookupFunction<IsWindowVisibleNative, IsWindowVisibleDart>('IsWindowVisible');
      final isIconic = user32.lookupFunction<IsIconicNative, IsIconicDart>('IsIconic');
      final bringWindowToTop = user32.lookupFunction<BringWindowToTopNative, BringWindowToTopDart>('BringWindowToTop');
      final setWindowPos = user32.lookupFunction<SetWindowPosNative, SetWindowPosDart>('SetWindowPos');
      final getWindowLongPtr = user32.lookupFunction<GetWindowLongPtrNative, GetWindowLongPtrDart>('GetWindowLongW');
      final setWindowLongPtr = user32.lookupFunction<SetWindowLongPtrNative, SetWindowLongPtrDart>('SetWindowLongW');
      
      final windowTitlePtr = _windowTitle.toNativeUtf16();
      
      try {
        // 查找窗口
        final hwnd = findWindowW(nullptr, windowTitlePtr);
        
        if (hwnd != 0) {
          debugPrint('[SingleInstance] 找到已存在的窗口: $hwnd');
          
          // 检查窗口状态
          final isVisible = isWindowVisible(hwnd) != 0;
          final isMinimized = isIconic(hwnd) != 0;
          
          debugPrint('[SingleInstance] 窗口状态 - 可见: $isVisible, 最小化: $isMinimized');
          
          // 1. 恢复任务栏显示（移除 WS_EX_TOOLWINDOW，添加 WS_EX_APPWINDOW）
          final exStyle = getWindowLongPtr(hwnd, gwlExstyle);
          final newExStyle = (exStyle & ~wsExToolwindow) | wsExAppwindow;
          setWindowLongPtr(hwnd, gwlExstyle, newExStyle);
          debugPrint('[SingleInstance] 已恢复任务栏显示');
          
          // 2. 如果窗口不可见（隐藏到托盘），先显示它
          if (!isVisible) {
            debugPrint('[SingleInstance] 窗口已隐藏，正在显示...');
            showWindow(hwnd, swShow);
            // 短暂延迟，确保窗口显示完成
            sleep(const Duration(milliseconds: 100));
          }
          
          // 3. 如果窗口最小化，恢复它
          if (isMinimized) {
            debugPrint('[SingleInstance] 窗口已最小化，正在恢复...');
            showWindow(hwnd, swRestore);
          } else {
            // 确保窗口正常显示
            showWindow(hwnd, swShowNormal);
          }
          
          // 4. 将窗口置于最顶层（临时）
          setWindowPos(hwnd, hwndTopmost, 0, 0, 0, 0, swpNomove | swpNosize | swpShowwindow);
          
          // 5. 将窗口带到前台
          bringWindowToTop(hwnd);
          setForegroundWindow(hwnd);
          
          // 6. 取消置顶状态（恢复正常层级）
          setWindowPos(hwnd, hwndNoTopmost, 0, 0, 0, 0, swpNomove | swpNosize | swpShowwindow);
          
          debugPrint('[SingleInstance] 窗口已成功激活');
        } else {
          debugPrint('[SingleInstance] 未找到窗口，可能窗口标题不匹配');
        }
      } finally {
        calloc.free(windowTitlePtr);
      }
    } catch (e) {
      debugPrint('[SingleInstance] 激活已存在窗口失败: $e');
    }
  }
  
  /// 释放互斥体
  void release() {
    if (!Platform.isWindows) return;
    
    try {
      // 停止事件监听器
      if (_eventListener != null) {
        _eventListener!.cancel();
        _eventListener = null;
        debugPrint('[SingleInstance] 事件监听器已停止');
      }
      
      // 关闭事件句柄
      if (_showWindowEventHandle != 0) {
        final kernel32 = DynamicLibrary.open('kernel32.dll');
        final closeHandle = kernel32.lookupFunction<CloseHandleNative, CloseHandleDart>('CloseHandle');
        closeHandle(_showWindowEventHandle);
        _showWindowEventHandle = 0;
        debugPrint('[SingleInstance] 显示窗口事件已关闭');
      }
      
      // 关闭互斥体
      if (_mutexHandle != 0) {
        final kernel32 = DynamicLibrary.open('kernel32.dll');
        final closeHandle = kernel32.lookupFunction<CloseHandleNative, CloseHandleDart>('CloseHandle');
        closeHandle(_mutexHandle);
        _mutexHandle = 0;
        debugPrint('[SingleInstance] 互斥体已释放');
      }
    } catch (e) {
      debugPrint('[SingleInstance] 释放资源失败: $e');
    }
  }
}
