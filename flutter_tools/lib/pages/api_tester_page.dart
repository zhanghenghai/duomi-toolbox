import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:file_picker/file_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';
import 'dart:io';

class ApiTesterPage extends StatefulWidget {
  const ApiTesterPage({super.key});

  @override
  State<ApiTesterPage> createState() => _ApiTesterPageState();
}

class _ApiTesterPageState extends State<ApiTesterPage> {
  final TextEditingController _urlController = TextEditingController();
  final TextEditingController _bodyController = TextEditingController();
  final TextEditingController _bearerTokenController = TextEditingController();
  final TextEditingController _basicAuthUserController = TextEditingController();
  final TextEditingController _basicAuthPassController = TextEditingController();
  final TextEditingController _requestNameController = TextEditingController();
  
  String _selectedMethod = 'GET';
  String _selectedBodyType = 'JSON';
  String _selectedAuthType = 'None';
  final List<Map<String, String>> _headers = [];
  final List<Map<String, dynamic>> _formData = [];
  final List<Map<String, dynamic>> _files = [];
  
  String _responseStatus = '';
  int _responseTime = 0;
  String _responseBody = '';
  Map<String, String> _responseHeaders = {};
  bool _isLoading = false;
  
  final List<Map<String, dynamic>> _history = [];
  final List<Map<String, dynamic>> _savedRequests = [];
  
  final List<String> _methods = ['GET', 'POST', 'PUT', 'DELETE'];
  final List<String> _bodyTypes = ['JSON', 'Raw Text', 'Form Data', 'File Upload'];
  final List<String> _authTypes = ['None', 'Bearer Token', 'Basic Auth'];

  @override
  void initState() {
    super.initState();
    // 添加默认的 Content-Type header
    _headers.add({'key': 'Content-Type', 'value': 'application/json'});
    _loadSavedRequests();
  }

  @override
  void dispose() {
    _urlController.dispose();
    _bodyController.dispose();
    _bearerTokenController.dispose();
    _basicAuthUserController.dispose();
    _basicAuthPassController.dispose();
    _requestNameController.dispose();
    super.dispose();
  }

  void _addHeader() {
    setState(() {
      _headers.add({'key': '', 'value': ''});
    });
  }

  void _removeHeader(int index) {
    setState(() {
      _headers.removeAt(index);
    });
  }

  void _addFormField() {
    setState(() {
      _formData.add({'key': '', 'value': ''});
    });
  }

  void _removeFormField(int index) {
    setState(() {
      _formData.removeAt(index);
    });
  }

  Future<void> _pickFile() async {
    FilePickerResult? result = await FilePicker.platform.pickFiles(
      allowMultiple: true,
    );

    if (result != null) {
      setState(() {
        for (var file in result.files) {
          _files.add({
            'name': file.name,
            'path': file.path,
            'size': file.size,
          });
        }
      });
    }
  }

  void _removeFile(int index) {
    setState(() {
      _files.removeAt(index);
    });
  }

  Future<void> _loadSavedRequests() async {
    final prefs = await SharedPreferences.getInstance();
    final savedJson = prefs.getString('saved_api_requests');
    if (savedJson != null) {
      setState(() {
        _savedRequests.clear();
        _savedRequests.addAll(List<Map<String, dynamic>>.from(json.decode(savedJson)));
      });
    }
  }

  Future<void> _saveRequest() async {
    if (_urlController.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('请先输入 URL')),
      );
      return;
    }

    await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('保存请求'),
        content: TextField(
          controller: _requestNameController,
          decoration: const InputDecoration(
            labelText: '请求名称',
            hintText: '例如：获取用户列表',
          ),
          autofocus: true,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () async {
              if (_requestNameController.text.isEmpty) {
                return;
              }

              final request = {
                'name': _requestNameController.text,
                'method': _selectedMethod,
                'url': _urlController.text,
                'headers': _headers,
                'body': _bodyController.text,
                'bodyType': _selectedBodyType,
                'authType': _selectedAuthType,
                'bearerToken': _bearerTokenController.text,
                'basicAuthUser': _basicAuthUserController.text,
                'basicAuthPass': _basicAuthPassController.text,
                'timestamp': DateTime.now().toIso8601String(),
              };

              setState(() {
                _savedRequests.add(request);
              });

              final prefs = await SharedPreferences.getInstance();
              await prefs.setString('saved_api_requests', json.encode(_savedRequests));

              _requestNameController.clear();
              Navigator.pop(context);

              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('请求已保存')),
              );
            },
            child: const Text('保存'),
          ),
        ],
      ),
    );
  }

  Future<void> _deleteSavedRequest(int index) async {
    setState(() {
      _savedRequests.removeAt(index);
    });

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('saved_api_requests', json.encode(_savedRequests));

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('已删除')),
    );
  }

  void _loadSavedRequest(Map<String, dynamic> request) {
    setState(() {
      _selectedMethod = request['method'] ?? 'GET';
      _urlController.text = request['url'] ?? '';
      _bodyController.text = request['body'] ?? '';
      _selectedBodyType = request['bodyType'] ?? 'JSON';
      _selectedAuthType = request['authType'] ?? 'None';
      _bearerTokenController.text = request['bearerToken'] ?? '';
      _basicAuthUserController.text = request['basicAuthUser'] ?? '';
      _basicAuthPassController.text = request['basicAuthPass'] ?? '';
      
      _headers.clear();
      if (request['headers'] != null) {
        _headers.addAll(List<Map<String, String>>.from(
          (request['headers'] as List).map((h) => Map<String, String>.from(h))
        ));
      }
    });
  }

  void _showSavedRequests() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('已保存的请求'),
        content: SizedBox(
          width: 500,
          height: 400,
          child: _savedRequests.isEmpty
              ? const Center(child: Text('暂无保存的请求'))
              : ListView.builder(
                  itemCount: _savedRequests.length,
                  itemBuilder: (context, index) {
                    final request = _savedRequests[index];
                    return Card(
                      child: ListTile(
                        leading: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: _getMethodColor(request['method']),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            request['method'],
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        title: Text(request['name']),
                        subtitle: Text(
                          request['url'],
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        trailing: IconButton(
                          icon: const Icon(Icons.delete_outline),
                          onPressed: () {
                            _deleteSavedRequest(index);
                            Navigator.pop(context);
                            _showSavedRequests();
                          },
                        ),
                        onTap: () {
                          _loadSavedRequest(request);
                          Navigator.pop(context);
                        },
                      ),
                    );
                  },
                ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('关闭'),
          ),
        ],
      ),
    );
  }

  Future<void> _sendRequest() async {
    if (_urlController.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('请输入 URL')),
      );
      return;
    }

    setState(() {
      _isLoading = true;
      _responseStatus = '';
      _responseBody = '';
      _responseHeaders = {};
    });

    final startTime = DateTime.now();

    try {
      final url = Uri.parse(_urlController.text);
      final headers = <String, String>{};
      
      // 添加自定义 Headers
      for (var header in _headers) {
        if (header['key']!.isNotEmpty) {
          headers[header['key']!] = header['value']!;
        }
      }

      // 添加认证
      if (_selectedAuthType == 'Bearer Token' && _bearerTokenController.text.isNotEmpty) {
        headers['Authorization'] = 'Bearer ${_bearerTokenController.text}';
      } else if (_selectedAuthType == 'Basic Auth' && 
                 _basicAuthUserController.text.isNotEmpty) {
        final credentials = base64.encode(
          utf8.encode('${_basicAuthUserController.text}:${_basicAuthPassController.text}')
        );
        headers['Authorization'] = 'Basic $credentials';
      }

      http.Response response;

      // 文件上传
      if (_selectedBodyType == 'File Upload' && _files.isNotEmpty) {
        var request = http.MultipartRequest(_selectedMethod, url);
        request.headers.addAll(headers);
        
        for (var file in _files) {
          if (file['path'] != null) {
            request.files.add(
              await http.MultipartFile.fromPath('file', file['path']),
            );
          }
        }
        
        var streamedResponse = await request.send();
        response = await http.Response.fromStream(streamedResponse);
      }
      // Form Data
      else if (_selectedBodyType == 'Form Data') {
        var request = http.MultipartRequest(_selectedMethod, url);
        request.headers.addAll(headers);
        
        for (var field in _formData) {
          if (field['key']!.isNotEmpty) {
            request.fields[field['key']!] = field['value']!;
          }
        }
        
        var streamedResponse = await request.send();
        response = await http.Response.fromStream(streamedResponse);
      }
      // 普通请求
      else {
        switch (_selectedMethod) {
          case 'GET':
            response = await http.get(url, headers: headers);
            break;
          case 'POST':
            response = await http.post(
              url,
              headers: headers,
              body: _bodyController.text,
            );
            break;
          case 'PUT':
            response = await http.put(
              url,
              headers: headers,
              body: _bodyController.text,
            );
            break;
          case 'DELETE':
            response = await http.delete(
              url,
              headers: headers,
              body: _bodyController.text,
            );
            break;
          default:
            response = await http.get(url, headers: headers);
        }
      }

      final endTime = DateTime.now();
      final duration = endTime.difference(startTime).inMilliseconds;

      setState(() {
        _responseStatus = '${response.statusCode} ${response.reasonPhrase}';
        _responseTime = duration;
        _responseBody = response.body;
        _responseHeaders = response.headers;
        _isLoading = false;
      });

      // 添加到历史记录
      _addToHistory(response.statusCode, duration);
    } catch (e) {
      setState(() {
        _responseStatus = 'Error';
        _responseBody = 'Request failed: $e';
        _isLoading = false;
      });
    }
  }

  void _addToHistory(int statusCode, int duration) {
    setState(() {
      if (_history.length >= 20) {
        _history.removeAt(0);
      }
      _history.add({
        'method': _selectedMethod,
        'url': _urlController.text,
        'status': statusCode,
        'time': duration,
        'timestamp': DateTime.now(),
      });
    });
  }

  void _loadFromHistory(Map<String, dynamic> item) {
    setState(() {
      _selectedMethod = item['method'];
      _urlController.text = item['url'];
    });
  }

  String _formatJson(String jsonStr) {
    try {
      final jsonObj = json.decode(jsonStr);
      return const JsonEncoder.withIndent('  ').convert(jsonObj);
    } catch (e) {
      return jsonStr;
    }
  }

  void _copyToClipboard(String text) {
    Clipboard.setData(ClipboardData(text: text));
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('已复制到剪贴板'), duration: Duration(seconds: 1)),
    );
  }

  Color _getStatusColor(int statusCode) {
    if (statusCode >= 200 && statusCode < 300) {
      return Colors.green;
    } else if (statusCode >= 300 && statusCode < 400) {
      return Colors.blue;
    } else if (statusCode >= 400 && statusCode < 500) {
      return Colors.orange;
    } else {
      return Colors.red;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('API 测试工具'),
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.help_outline),
            tooltip: '帮助',
            onPressed: () {
              showDialog(
                context: context,
                builder: (context) => AlertDialog(
                  title: const Text('使用说明'),
                  content: const SingleChildScrollView(
                    child: Text(
                      '1. 输入 API 的 URL 地址\n'
                      '2. 选择 HTTP 方法（GET/POST/PUT/DELETE）\n'
                      '3. 添加请求头（Headers）\n'
                      '4. 输入请求体（Body）- POST/PUT/DELETE\n'
                      '5. 点击"发送请求"按钮\n'
                      '6. 查看响应结果\n\n'
                      '提示:\n'
                      '- 支持 JSON 格式化显示\n'
                      '- 可以查看响应时间和状态码\n'
                      '- 历史记录保存最近 20 条请求',
                    ),
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('关闭'),
                    ),
                  ],
                ),
              );
            },
          ),
        ],
      ),
      body: Column(
        children: [
          // URL 输入区
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainerHighest,
              border: Border(
                bottom: BorderSide(color: theme.colorScheme.outlineVariant),
              ),
            ),
            child: Row(
              children: [
                // HTTP 方法选择
                Container(
                  width: 120,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  decoration: BoxDecoration(
                    border: Border.all(color: theme.colorScheme.outline),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<String>(
                      value: _selectedMethod,
                      isExpanded: true,
                      items: _methods.map((method) {
                        return DropdownMenuItem(
                          value: method,
                          child: Text(
                            method,
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: _getMethodColor(method),
                            ),
                          ),
                        );
                      }).toList(),
                      onChanged: (value) {
                        setState(() {
                          _selectedMethod = value!;
                        });
                      },
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                // URL 输入框
                Expanded(
                  child: TextField(
                    controller: _urlController,
                    decoration: InputDecoration(
                      hintText: 'https://api.example.com/endpoint',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                // 保存按钮
                OutlinedButton.icon(
                  onPressed: _saveRequest,
                  icon: const Icon(Icons.bookmark_outline),
                  label: const Text('保存'),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                  ),
                ),
                const SizedBox(width: 8),
                // 已保存请求按钮
                OutlinedButton.icon(
                  onPressed: _showSavedRequests,
                  icon: const Icon(Icons.folder_outlined),
                  label: Text('已保存 (${_savedRequests.length})'),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                  ),
                ),
                const SizedBox(width: 12),
                // 发送按钮
                FilledButton.icon(
                  onPressed: _isLoading ? null : _sendRequest,
                  icon: _isLoading
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.send),
                  label: Text(_isLoading ? '发送中...' : '发送请求'),
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
                  ),
                ),
              ],
            ),
          ),

          // 主内容区
          Expanded(
            child: Row(
              children: [
                // 左侧：请求配置
                Expanded(
                  flex: 2,
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // 认证区域
                        Card(
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('认证 (Authentication)', style: theme.textTheme.titleMedium),
                                const SizedBox(height: 12),
                                DropdownButtonFormField<String>(
                                  value: _selectedAuthType,
                                  decoration: const InputDecoration(
                                    labelText: '认证类型',
                                    border: OutlineInputBorder(),
                                    isDense: true,
                                  ),
                                  items: _authTypes.map((type) {
                                    return DropdownMenuItem(
                                      value: type,
                                      child: Text(type),
                                    );
                                  }).toList(),
                                  onChanged: (value) {
                                    setState(() {
                                      _selectedAuthType = value!;
                                    });
                                  },
                                ),
                                if (_selectedAuthType == 'Bearer Token') ...[
                                  const SizedBox(height: 12),
                                  TextField(
                                    controller: _bearerTokenController,
                                    decoration: const InputDecoration(
                                      labelText: 'Token',
                                      hintText: '输入 Bearer Token',
                                      border: OutlineInputBorder(),
                                      isDense: true,
                                    ),
                                  ),
                                ],
                                if (_selectedAuthType == 'Basic Auth') ...[
                                  const SizedBox(height: 12),
                                  TextField(
                                    controller: _basicAuthUserController,
                                    decoration: const InputDecoration(
                                      labelText: '用户名',
                                      border: OutlineInputBorder(),
                                      isDense: true,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  TextField(
                                    controller: _basicAuthPassController,
                                    decoration: const InputDecoration(
                                      labelText: '密码',
                                      border: OutlineInputBorder(),
                                      isDense: true,
                                    ),
                                    obscureText: true,
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                        
                        // Headers 区域
                        Card(
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text('请求头 (Headers)', style: theme.textTheme.titleMedium),
                                    TextButton.icon(
                                      onPressed: _addHeader,
                                      icon: const Icon(Icons.add, size: 18),
                                      label: const Text('添加'),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 12),
                                ..._headers.asMap().entries.map((entry) {
                                  final index = entry.key;
                                  final header = entry.value;
                                  return Padding(
                                    padding: const EdgeInsets.only(bottom: 8),
                                    child: Row(
                                      children: [
                                        Expanded(
                                          child: TextField(
                                            decoration: const InputDecoration(
                                              hintText: 'Key',
                                              border: OutlineInputBorder(),
                                              isDense: true,
                                            ),
                                            controller: TextEditingController(text: header['key']),
                                            onChanged: (value) {
                                              _headers[index]['key'] = value;
                                            },
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: TextField(
                                            decoration: const InputDecoration(
                                              hintText: 'Value',
                                              border: OutlineInputBorder(),
                                              isDense: true,
                                            ),
                                            controller: TextEditingController(text: header['value']),
                                            onChanged: (value) {
                                              _headers[index]['value'] = value;
                                            },
                                          ),
                                        ),
                                        IconButton(
                                          icon: const Icon(Icons.delete_outline),
                                          onPressed: () => _removeHeader(index),
                                        ),
                                      ],
                                    ),
                                  );
                                }).toList(),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),

                        // Body 区域
                        if (_selectedMethod != 'GET')
                          Card(
                            child: Padding(
                              padding: const EdgeInsets.all(16),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: [
                                      Text('请求体 (Body)', style: theme.textTheme.titleMedium),
                                      SegmentedButton<String>(
                                        segments: _bodyTypes.map((type) {
                                          return ButtonSegment(
                                            value: type,
                                            label: Text(type, style: const TextStyle(fontSize: 12)),
                                          );
                                        }).toList(),
                                        selected: {_selectedBodyType},
                                        onSelectionChanged: (Set<String> selected) {
                                          setState(() {
                                            _selectedBodyType = selected.first;
                                          });
                                        },
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 12),
                                  // JSON 和 Raw Text
                                  if (_selectedBodyType == 'JSON' || _selectedBodyType == 'Raw Text')
                                    TextField(
                                      controller: _bodyController,
                                      decoration: InputDecoration(
                                        hintText: _selectedBodyType == 'JSON'
                                            ? '{\n  "key": "value"\n}'
                                            : '输入请求体内容...',
                                        border: const OutlineInputBorder(),
                                      ),
                                      maxLines: 15,
                                      style: const TextStyle(fontFamily: 'monospace'),
                                    ),
                                  // Form Data
                                  if (_selectedBodyType == 'Form Data') ...[
                                    Row(
                                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                      children: [
                                        const Text('表单字段'),
                                        TextButton.icon(
                                          onPressed: _addFormField,
                                          icon: const Icon(Icons.add, size: 18),
                                          label: const Text('添加字段'),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 8),
                                    ..._formData.asMap().entries.map((entry) {
                                      final index = entry.key;
                                      final field = entry.value;
                                      return Padding(
                                        padding: const EdgeInsets.only(bottom: 8),
                                        child: Row(
                                          children: [
                                            Expanded(
                                              child: TextField(
                                                decoration: const InputDecoration(
                                                  hintText: 'Key',
                                                  border: OutlineInputBorder(),
                                                  isDense: true,
                                                ),
                                                controller: TextEditingController(text: field['key']),
                                                onChanged: (value) {
                                                  _formData[index]['key'] = value;
                                                },
                                              ),
                                            ),
                                            const SizedBox(width: 8),
                                            Expanded(
                                              child: TextField(
                                                decoration: const InputDecoration(
                                                  hintText: 'Value',
                                                  border: OutlineInputBorder(),
                                                  isDense: true,
                                                ),
                                                controller: TextEditingController(text: field['value']),
                                                onChanged: (value) {
                                                  _formData[index]['value'] = value;
                                                },
                                              ),
                                            ),
                                            IconButton(
                                              icon: const Icon(Icons.delete_outline),
                                              onPressed: () => _removeFormField(index),
                                            ),
                                          ],
                                        ),
                                      );
                                    }).toList(),
                                  ],
                                  // File Upload
                                  if (_selectedBodyType == 'File Upload') ...[
                                    Row(
                                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                      children: [
                                        const Text('文件列表'),
                                        FilledButton.icon(
                                          onPressed: _pickFile,
                                          icon: const Icon(Icons.upload_file, size: 18),
                                          label: const Text('选择文件'),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 12),
                                    if (_files.isEmpty)
                                      Container(
                                        padding: const EdgeInsets.all(32),
                                        decoration: BoxDecoration(
                                          border: Border.all(color: theme.colorScheme.outline),
                                          borderRadius: BorderRadius.circular(8),
                                        ),
                                        child: Center(
                                          child: Column(
                                            children: [
                                              Icon(Icons.cloud_upload_outlined, 
                                                size: 48, 
                                                color: theme.colorScheme.primary.withOpacity(0.5)
                                              ),
                                              const SizedBox(height: 8),
                                              Text(
                                                '点击上方按钮选择文件',
                                                style: theme.textTheme.bodyMedium?.copyWith(
                                                  color: theme.colorScheme.onSurface.withOpacity(0.6),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      )
                                    else
                                      ..._files.asMap().entries.map((entry) {
                                        final index = entry.key;
                                        final file = entry.value;
                                        return Card(
                                          margin: const EdgeInsets.only(bottom: 8),
                                          child: ListTile(
                                            dense: true,
                                            leading: const Icon(Icons.insert_drive_file),
                                            title: Text(file['name']),
                                            subtitle: Text('${(file['size'] / 1024).toStringAsFixed(2)} KB'),
                                            trailing: IconButton(
                                              icon: const Icon(Icons.delete_outline),
                                              onPressed: () => _removeFile(index),
                                            ),
                                          ),
                                        );
                                      }).toList(),
                                  ],
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),

                // 右侧：响应显示
                Expanded(
                  flex: 3,
                  child: Container(
                    decoration: BoxDecoration(
                      border: Border(
                        left: BorderSide(color: theme.colorScheme.outlineVariant),
                      ),
                    ),
                    child: Column(
                      children: [
                        // 响应状态栏
                        if (_responseStatus.isNotEmpty)
                          Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: theme.colorScheme.surfaceContainerHighest,
                              border: Border(
                                bottom: BorderSide(color: theme.colorScheme.outlineVariant),
                              ),
                            ),
                            child: Row(
                              children: [
                                Text('状态:', style: theme.textTheme.bodyMedium),
                                const SizedBox(width: 8),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: _getStatusColor(int.tryParse(_responseStatus.split(' ')[0]) ?? 0),
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                  child: Text(
                                    _responseStatus,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 24),
                                Text('时间:', style: theme.textTheme.bodyMedium),
                                const SizedBox(width: 8),
                                Text(
                                  '$_responseTime ms',
                                  style: theme.textTheme.bodyMedium?.copyWith(
                                    fontWeight: FontWeight.bold,
                                    color: theme.colorScheme.primary,
                                  ),
                                ),
                                const Spacer(),
                                IconButton(
                                  icon: const Icon(Icons.copy),
                                  onPressed: () => _copyToClipboard(_responseBody),
                                  tooltip: '复制响应',
                                ),
                              ],
                            ),
                          ),

                        // 响应内容
                        Expanded(
                          child: DefaultTabController(
                            length: 2,
                            child: Column(
                              children: [
                                TabBar(
                                  tabs: const [
                                    Tab(text: 'Body'),
                                    Tab(text: 'Headers'),
                                  ],
                                ),
                                Expanded(
                                  child: TabBarView(
                                    children: [
                                      // Body Tab
                                      _responseBody.isEmpty
                                          ? Center(
                                              child: Text(
                                                '响应内容将显示在这里',
                                                style: theme.textTheme.bodyLarge?.copyWith(
                                                  color: theme.colorScheme.onSurface.withOpacity(0.6),
                                                ),
                                              ),
                                            )
                                          : SingleChildScrollView(
                                              padding: const EdgeInsets.all(16),
                                              child: SelectableText(
                                                _formatJson(_responseBody),
                                                style: const TextStyle(
                                                  fontFamily: 'monospace',
                                                  fontSize: 13,
                                                ),
                                              ),
                                            ),
                                      // Headers Tab
                                      _responseHeaders.isEmpty
                                          ? Center(
                                              child: Text(
                                                '响应头将显示在这里',
                                                style: theme.textTheme.bodyLarge?.copyWith(
                                                  color: theme.colorScheme.onSurface.withOpacity(0.6),
                                                ),
                                              ),
                                            )
                                          : ListView.builder(
                                              padding: const EdgeInsets.all(16),
                                              itemCount: _responseHeaders.length,
                                              itemBuilder: (context, index) {
                                                final key = _responseHeaders.keys.elementAt(index);
                                                final value = _responseHeaders[key];
                                                return Padding(
                                                  padding: const EdgeInsets.only(bottom: 8),
                                                  child: Row(
                                                    crossAxisAlignment: CrossAxisAlignment.start,
                                                    children: [
                                                      SizedBox(
                                                        width: 200,
                                                        child: Text(
                                                          key,
                                                          style: const TextStyle(
                                                            fontWeight: FontWeight.bold,
                                                            fontFamily: 'monospace',
                                                          ),
                                                        ),
                                                      ),
                                                      Expanded(
                                                        child: Text(
                                                          value ?? '',
                                                          style: const TextStyle(fontFamily: 'monospace'),
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                );
                                              },
                                            ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                // 历史记录侧边栏
                Container(
                  width: 300,
                  decoration: BoxDecoration(
                    border: Border(
                      left: BorderSide(color: theme.colorScheme.outlineVariant),
                    ),
                  ),
                  child: Column(
                    children: [
                      Padding(
                        padding: const EdgeInsets.all(16),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text('历史记录', style: theme.textTheme.titleMedium),
                            TextButton(
                              onPressed: _history.isEmpty
                                  ? null
                                  : () {
                                      setState(() {
                                        _history.clear();
                                      });
                                    },
                              child: const Text('清空'),
                            ),
                          ],
                        ),
                      ),
                      Expanded(
                        child: _history.isEmpty
                            ? Center(
                                child: Text(
                                  '暂无历史记录',
                                  style: theme.textTheme.bodyLarge?.copyWith(
                                    color: theme.colorScheme.onSurface.withOpacity(0.6),
                                  ),
                                ),
                              )
                            : ListView.builder(
                                padding: const EdgeInsets.symmetric(horizontal: 8),
                                itemCount: _history.length,
                                reverse: true,
                                itemBuilder: (context, index) {
                                  final item = _history[_history.length - 1 - index];
                                  return Card(
                                    margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                    child: ListTile(
                                      dense: true,
                                      leading: Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                        decoration: BoxDecoration(
                                          color: _getMethodColor(item['method']),
                                          borderRadius: BorderRadius.circular(4),
                                        ),
                                        child: Text(
                                          item['method'],
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontSize: 10,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ),
                                      title: Text(
                                        item['url'],
                                        style: const TextStyle(fontSize: 12),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      subtitle: Text(
                                        '${item['status']} • ${item['time']}ms',
                                        style: const TextStyle(fontSize: 11),
                                      ),
                                      onTap: () => _loadFromHistory(item),
                                    ),
                                  );
                                },
                              ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Color _getMethodColor(String method) {
    switch (method) {
      case 'GET':
        return Colors.blue;
      case 'POST':
        return Colors.green;
      case 'PUT':
        return Colors.orange;
      case 'DELETE':
        return Colors.red;
      default:
        return Colors.grey;
    }
  }
}
