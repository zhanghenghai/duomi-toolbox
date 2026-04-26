import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:encrypt/encrypt.dart' as encrypt;

// 密码条目模型
class PasswordEntry {
  final String id;
  final String title;
  final String username;
  final String password;
  final String category;
  final String notes;
  final DateTime createdAt;
  final DateTime? lastModified;
  bool isFavorite;

  PasswordEntry({
    required this.id,
    required this.title,
    required this.username,
    required this.password,
    required this.category,
    this.notes = '',
    required this.createdAt,
    this.lastModified,
    this.isFavorite = false,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'username': username,
        'password': password,
        'category': category,
        'notes': notes,
        'createdAt': createdAt.toIso8601String(),
        'lastModified': lastModified?.toIso8601String(),
        'isFavorite': isFavorite,
      };

  factory PasswordEntry.fromJson(Map<String, dynamic> json) => PasswordEntry(
        id: json['id'],
        title: json['title'],
        username: json['username'],
        password: json['password'],
        category: json['category'],
        notes: json['notes'] ?? '',
        createdAt: DateTime.parse(json['createdAt']),
        lastModified: json['lastModified'] != null
            ? DateTime.parse(json['lastModified'])
            : null,
        isFavorite: json['isFavorite'] ?? false,
      );
}

class PasswordManagerPage extends StatefulWidget {
  const PasswordManagerPage({super.key});

  @override
  State<PasswordManagerPage> createState() => _PasswordManagerPageState();
}

class _PasswordManagerPageState extends State<PasswordManagerPage> {
  bool _isUnlocked = false;
  bool _hasMasterPassword = false;
  final TextEditingController _masterPasswordController = TextEditingController();
  final TextEditingController _searchController = TextEditingController();

  List<PasswordEntry> _allPasswords = [];
  List<PasswordEntry> _filteredPasswords = [];
  String _selectedCategory = '全部';
  final List<String> _categories = ['全部', '社交', '工作', '购物', '金融', '娱乐', '其他'];

  @override
  void initState() {
    super.initState();
    _checkMasterPassword();
  }

  @override
  void dispose() {
    _masterPasswordController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  // 检查是否已设置主密码
  Future<void> _checkMasterPassword() async {
    final prefs = await SharedPreferences.getInstance();
    final hasPassword = prefs.getString('master_password_hash') != null;
    setState(() {
      _hasMasterPassword = hasPassword;
    });
  }

  // 设置主密码
  Future<void> _setMasterPassword(String password) async {
    final prefs = await SharedPreferences.getInstance();
    final hash = sha256.convert(utf8.encode(password)).toString();
    await prefs.setString('master_password_hash', hash);
    setState(() {
      _hasMasterPassword = true;
      _isUnlocked = true;
    });
    await _loadPasswords();
  }

  // 验证主密码
  Future<bool> _verifyMasterPassword(String password) async {
    final prefs = await SharedPreferences.getInstance();
    final savedHash = prefs.getString('master_password_hash');
    final inputHash = sha256.convert(utf8.encode(password)).toString();
    return savedHash == inputHash;
  }

  // 解锁
  Future<void> _unlock() async {
    final password = _masterPasswordController.text;
    if (password.isEmpty) {
      _showMessage('请输入主密码');
      return;
    }

    if (_hasMasterPassword) {
      final isValid = await _verifyMasterPassword(password);
      if (isValid) {
        setState(() {
          _isUnlocked = true;
        });
        await _loadPasswords();
      } else {
        _showMessage('主密码错误');
      }
    } else {
      if (password.length < 6) {
        _showMessage('主密码至少需要6个字符');
        return;
      }
      await _setMasterPassword(password);
    }
  }

  // 加载密码列表
  Future<void> _loadPasswords() async {
    final prefs = await SharedPreferences.getInstance();
    final encryptedData = prefs.getString('encrypted_passwords');
    
    if (encryptedData == null) {
      setState(() {
        _allPasswords = [];
        _filteredPasswords = [];
      });
      return;
    }

    try {
      final decrypted = _decrypt(encryptedData, _masterPasswordController.text);
      final List<dynamic> jsonList = jsonDecode(decrypted);
      final passwords = jsonList.map((json) => PasswordEntry.fromJson(json)).toList();
      
      setState(() {
        _allPasswords = passwords;
        _filterPasswords();
      });
    } catch (e) {
      _showMessage('加载密码失败');
    }
  }

  // 保存密码列表
  Future<void> _savePasswords() async {
    final prefs = await SharedPreferences.getInstance();
    final jsonList = _allPasswords.map((p) => p.toJson()).toList();
    final jsonString = jsonEncode(jsonList);
    final encrypted = _encrypt(jsonString, _masterPasswordController.text);
    await prefs.setString('encrypted_passwords', encrypted);
  }

  // 加密
  String _encrypt(String plainText, String password) {
    final key = encrypt.Key.fromUtf8(password.padRight(32, '0').substring(0, 32));
    final iv = encrypt.IV.fromLength(16);
    final encrypter = encrypt.Encrypter(encrypt.AES(key));
    final encrypted = encrypter.encrypt(plainText, iv: iv);
    return encrypted.base64;
  }

  // 解密
  String _decrypt(String encryptedText, String password) {
    final key = encrypt.Key.fromUtf8(password.padRight(32, '0').substring(0, 32));
    final iv = encrypt.IV.fromLength(16);
    final encrypter = encrypt.Encrypter(encrypt.AES(key));
    final decrypted = encrypter.decrypt64(encryptedText, iv: iv);
    return decrypted;
  }

  // 过滤密码
  void _filterPasswords() {
    final query = _searchController.text.toLowerCase();
    setState(() {
      _filteredPasswords = _allPasswords.where((p) {
        final matchesCategory = _selectedCategory == '全部' || p.category == _selectedCategory;
        final matchesSearch = query.isEmpty ||
            p.title.toLowerCase().contains(query) ||
            p.username.toLowerCase().contains(query);
        return matchesCategory && matchesSearch;
      }).toList();
      
      // 收藏的排在前面
      _filteredPasswords.sort((a, b) {
        if (a.isFavorite && !b.isFavorite) return -1;
        if (!a.isFavorite && b.isFavorite) return 1;
        return b.createdAt.compareTo(a.createdAt);
      });
    });
  }

  // 添加或编辑密码
  void _showPasswordDialog([PasswordEntry? entry]) {
    final isEdit = entry != null;
    final titleController = TextEditingController(text: entry?.title ?? '');
    final usernameController = TextEditingController(text: entry?.username ?? '');
    final passwordController = TextEditingController(text: entry?.password ?? '');
    final notesController = TextEditingController(text: entry?.notes ?? '');
    String selectedCategory = entry?.category ?? '社交';
    bool obscurePassword = true;

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(isEdit ? '编辑密码' : '添加密码'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: titleController,
                  decoration: const InputDecoration(
                    labelText: '网站/应用名称',
                    prefixIcon: Icon(Icons.web),
                  ),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: usernameController,
                  decoration: const InputDecoration(
                    labelText: '用户名/邮箱',
                    prefixIcon: Icon(Icons.person),
                  ),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: passwordController,
                  obscureText: obscurePassword,
                  decoration: InputDecoration(
                    labelText: '密码',
                    prefixIcon: const Icon(Icons.lock),
                    suffixIcon: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          icon: Icon(obscurePassword ? Icons.visibility : Icons.visibility_off),
                          onPressed: () {
                            setDialogState(() {
                              obscurePassword = !obscurePassword;
                            });
                          },
                        ),
                        IconButton(
                          icon: const Icon(Icons.auto_awesome),
                          onPressed: () {
                            final generated = _generatePassword();
                            passwordController.text = generated;
                          },
                          tooltip: '生成密码',
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                DropdownButtonFormField<String>(
                  value: selectedCategory,
                  decoration: const InputDecoration(
                    labelText: '分类',
                    prefixIcon: Icon(Icons.category),
                  ),
                  items: _categories.skip(1).map((cat) {
                    return DropdownMenuItem(value: cat, child: Text(cat));
                  }).toList(),
                  onChanged: (value) {
                    setDialogState(() {
                      selectedCategory = value!;
                    });
                  },
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: notesController,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: '备注',
                    prefixIcon: Icon(Icons.note),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('取消'),
            ),
            ElevatedButton(
              onPressed: () async {
                if (titleController.text.isEmpty || passwordController.text.isEmpty) {
                  _showMessage('请填写必填项');
                  return;
                }

                final newEntry = PasswordEntry(
                  id: entry?.id ?? DateTime.now().millisecondsSinceEpoch.toString(),
                  title: titleController.text,
                  username: usernameController.text,
                  password: passwordController.text,
                  category: selectedCategory,
                  notes: notesController.text,
                  createdAt: entry?.createdAt ?? DateTime.now(),
                  lastModified: DateTime.now(),
                  isFavorite: entry?.isFavorite ?? false,
                );

                setState(() {
                  if (isEdit) {
                    final index = _allPasswords.indexWhere((p) => p.id == entry.id);
                    _allPasswords[index] = newEntry;
                  } else {
                    _allPasswords.add(newEntry);
                  }
                  _filterPasswords();
                });

                await _savePasswords();
                Navigator.pop(context);
                _showMessage(isEdit ? '密码已更新' : '密码已添加');
              },
              child: Text(isEdit ? '保存' : '添加'),
            ),
          ],
        ),
      ),
    );
  }

  // 生成随机密码
  String _generatePassword() {
    const length = 16;
    const chars = 'abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789!@#\$%^&*';
    final random = DateTime.now().millisecondsSinceEpoch;
    return List.generate(length, (index) => chars[(random + index) % chars.length]).join();
  }

  // 删除密码
  void _deletePassword(PasswordEntry entry) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('确认删除'),
        content: Text('确定要删除 "${entry.title}" 吗？'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('取消'),
          ),
          ElevatedButton(
            onPressed: () async {
              setState(() {
                _allPasswords.removeWhere((p) => p.id == entry.id);
                _filterPasswords();
              });
              await _savePasswords();
              Navigator.pop(context);
              _showMessage('已删除');
            },
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('删除'),
          ),
        ],
      ),
    );
  }

  // 切换收藏
  Future<void> _toggleFavorite(PasswordEntry entry) async {
    setState(() {
      entry.isFavorite = !entry.isFavorite;
      _filterPasswords();
    });
    await _savePasswords();
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), duration: const Duration(seconds: 2)),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!_isUnlocked) {
      return _buildUnlockScreen();
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('密码管理器'),
        actions: [
          IconButton(
            icon: const Icon(Icons.lock),
            onPressed: () {
              setState(() {
                _isUnlocked = false;
                _masterPasswordController.clear();
              });
            },
            tooltip: '锁定',
          ),
        ],
      ),
      body: Row(
        children: [
          // 左侧分类栏
          Container(
            width: 200,
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surfaceVariant.withOpacity(0.3),
              border: Border(right: BorderSide(color: Colors.grey.shade300)),
            ),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: TextField(
                    controller: _searchController,
                    decoration: InputDecoration(
                      hintText: '搜索...',
                      prefixIcon: const Icon(Icons.search),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 12),
                    ),
                    onChanged: (_) => _filterPasswords(),
                  ),
                ),
                Expanded(
                  child: ListView.builder(
                    itemCount: _categories.length,
                    itemBuilder: (context, index) {
                      final category = _categories[index];
                      final count = category == '全部'
                          ? _allPasswords.length
                          : _allPasswords.where((p) => p.category == category).length;
                      final isSelected = _selectedCategory == category;

                      return ListTile(
                        leading: Icon(_getCategoryIcon(category)),
                        title: Text(category),
                        trailing: Text('$count'),
                        selected: isSelected,
                        onTap: () {
                          setState(() {
                            _selectedCategory = category;
                            _filterPasswords();
                          });
                        },
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
          // 右侧密码列表
          Expanded(
            child: _filteredPasswords.isEmpty
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.lock_outline, size: 64, color: Colors.grey.shade400),
                        const SizedBox(height: 16),
                        Text(
                          '暂无密码',
                          style: TextStyle(fontSize: 18, color: Colors.grey.shade600),
                        ),
                      ],
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: _filteredPasswords.length,
                    itemBuilder: (context, index) {
                      final entry = _filteredPasswords[index];
                      return _buildPasswordCard(entry);
                    },
                  ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _showPasswordDialog(),
        child: const Icon(Icons.add),
      ),
    );
  }

  Widget _buildUnlockScreen() {
    return Scaffold(
      appBar: AppBar(title: const Text('密码管理器')),
      body: Center(
        child: Container(
          constraints: const BoxConstraints(maxWidth: 400),
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.lock_outline, size: 80, color: Theme.of(context).primaryColor),
              const SizedBox(height: 24),
              Text(
                _hasMasterPassword ? '输入主密码解锁' : '设置主密码',
                style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              Text(
                _hasMasterPassword ? '请输入您的主密码以访问密码库' : '首次使用，请设置一个主密码（至少6位）',
                style: TextStyle(color: Colors.grey.shade600),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 32),
              TextField(
                controller: _masterPasswordController,
                obscureText: true,
                decoration: InputDecoration(
                  labelText: '主密码',
                  prefixIcon: const Icon(Icons.vpn_key),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                ),
                onSubmitted: (_) => _unlock(),
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton(
                  onPressed: _unlock,
                  child: Text(_hasMasterPassword ? '解锁' : '设置并解锁'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPasswordCard(PasswordEntry entry) {
    bool obscurePassword = true;

    return StatefulBuilder(
      builder: (context, setCardState) => Card(
        margin: const EdgeInsets.only(bottom: 12),
        child: ExpansionTile(
          leading: CircleAvatar(
            backgroundColor: _getCategoryColor(entry.category),
            child: Icon(_getCategoryIcon(entry.category), color: Colors.white),
          ),
          title: Row(
            children: [
              Expanded(child: Text(entry.title, style: const TextStyle(fontWeight: FontWeight.bold))),
              if (entry.isFavorite)
                const Icon(Icons.star, color: Colors.amber, size: 20),
            ],
          ),
          subtitle: Text(entry.username.isEmpty ? '无用户名' : entry.username),
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildInfoRow('用户名', entry.username, canCopy: true),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: _buildInfoRow(
                          '密码',
                          obscurePassword ? '••••••••' : entry.password,
                          canCopy: true,
                          actualValue: entry.password,
                        ),
                      ),
                      IconButton(
                        icon: Icon(obscurePassword ? Icons.visibility : Icons.visibility_off),
                        onPressed: () {
                          setCardState(() {
                            obscurePassword = !obscurePassword;
                          });
                        },
                      ),
                    ],
                  ),
                  if (entry.notes.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    _buildInfoRow('备注', entry.notes),
                  ],
                  const SizedBox(height: 12),
                  _buildInfoRow('分类', entry.category),
                  const Divider(height: 24),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      TextButton.icon(
                        icon: Icon(entry.isFavorite ? Icons.star : Icons.star_border),
                        label: Text(entry.isFavorite ? '取消收藏' : '收藏'),
                        onPressed: () => _toggleFavorite(entry),
                      ),
                      TextButton.icon(
                        icon: const Icon(Icons.edit),
                        label: const Text('编辑'),
                        onPressed: () => _showPasswordDialog(entry),
                      ),
                      TextButton.icon(
                        icon: const Icon(Icons.delete, color: Colors.red),
                        label: const Text('删除', style: TextStyle(color: Colors.red)),
                        onPressed: () => _deletePassword(entry),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInfoRow(String label, String value, {bool canCopy = false, String? actualValue}) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 80,
          child: Text(
            '$label:',
            style: TextStyle(color: Colors.grey.shade600, fontWeight: FontWeight.w500),
          ),
        ),
        Expanded(
          child: Text(value.isEmpty ? '无' : value),
        ),
        if (canCopy && value.isNotEmpty)
          IconButton(
            icon: const Icon(Icons.copy, size: 18),
            onPressed: () {
              Clipboard.setData(ClipboardData(text: actualValue ?? value));
              _showMessage('已复制到剪贴板');
            },
            tooltip: '复制',
          ),
      ],
    );
  }

  IconData _getCategoryIcon(String category) {
    switch (category) {
      case '全部':
        return Icons.apps;
      case '社交':
        return Icons.people;
      case '工作':
        return Icons.work;
      case '购物':
        return Icons.shopping_cart;
      case '金融':
        return Icons.account_balance;
      case '娱乐':
        return Icons.movie;
      default:
        return Icons.folder;
    }
  }

  Color _getCategoryColor(String category) {
    switch (category) {
      case '社交':
        return Colors.blue;
      case '工作':
        return Colors.orange;
      case '购物':
        return Colors.green;
      case '金融':
        return Colors.red;
      case '娱乐':
        return Colors.purple;
      default:
        return Colors.grey;
    }
  }
}
