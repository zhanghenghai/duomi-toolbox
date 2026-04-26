import 'package:flutter/material.dart';

class KinshipCalculatorPage extends StatefulWidget {
  const KinshipCalculatorPage({super.key});

  @override
  State<KinshipCalculatorPage> createState() => _KinshipCalculatorPageState();
}

class _KinshipCalculatorPageState extends State<KinshipCalculatorPage> {
  // 关系选择
  String? _myGender;
  String? _relationType; // 1: 长辈, 2: 同辈, 3: 晚辈
  String? _specificRelation; // 具体关系
  
  // 结果
  String _result = '';

  final Map<String, List<Map<String, dynamic>>> _relations = {
    '父系长辈': [
      {'name': '爷爷', 'generation': '2'},
      {'name': '奶奶', 'generation': '2'},
      {'name': '外公', 'generation': '2'},
      {'name': '外婆', 'generation': '2'},
      {'name': '伯父', 'generation': '1'},
      {'name': '伯母', 'generation': '1'},
      {'name': '叔叔', 'generation': '1'},
      {'name': '婶婶', 'generation': '1'},
      {'name': '姑姑', 'generation': '1'},
      {'name': '姑父', 'generation': '1'},
      {'name': '舅舅', 'generation': '1'},
      {'name': '舅妈', 'generation': '1'},
    ],
    '母系长辈': [
      {'name': '爷爷', 'generation': '2'},
      {'name': '奶奶', 'generation': '2'},
      {'name': '外公', 'generation': '2'},
      {'name': '外婆', 'generation': '2'},
    ],
    '同辈': [
      {'name': '哥哥', 'generation': '0'},
      {'name': '姐姐', 'generation': '0'},
      {'name': '弟弟', 'generation': '0'},
      {'name': '妹妹', 'generation': '0'},
      {'name': '表哥', 'generation': '0'},
      {'name': '表姐', 'generation': '0'},
      {'name': '表弟', 'generation': '0'},
      {'name': '表妹', 'generation': '0'},
      {'name': '堂哥', 'generation': '0'},
      {'name': '堂姐', 'generation': '0'},
      {'name': '堂弟', 'generation': '0'},
      {'name': '堂妹', 'generation': '0'},
    ],
    '晚辈': [
      {'name': '儿子', 'generation': '-1'},
      {'name': '女儿', 'generation': '-1'},
      {'name': '侄子', 'generation': '-1'},
      {'name': '侄女', 'generation': '-1'},
      {'name': '外甥', 'generation': '-1'},
      {'name': '外甥女', 'generation': '-1'},
      {'name': '孙子', 'generation': '-2'},
      {'name': '孙女', 'generation': '-2'},
      {'name': '外孙', 'generation': '-2'},
      {'name': '外孙女', 'generation': '-2'},
    ],
  };

  void _calculateRelation() {
    if (_myGender == null || _specificRelation == null) {
      setState(() => _result = '请选择您的性别和亲戚关系');
      return;
    }

    String relation = _specificRelation!;
    final isMale = _myGender == '男';
    
    // 根据性别转换称呼
    if (!isMale) {
      // 女性
      switch (relation) {
        case '哥哥':
        case '表哥':
        case '堂哥':
          relation = '嫂子'; // 哥哥的老婆
          break;
        case '弟弟':
        case '表弟':
        case '堂弟':
          relation = '弟妹'; // 弟弟的老婆
          break;
        case '伯父':
          relation = '伯母';
          break;
        case '叔叔':
          relation = '婶婶';
          break;
        case '姑姑':
          relation = '姑父'; // 姑姑的老公
          break;
        case '舅舅':
          relation = '舅妈';
          break;
        case '爷爷':
        case '外公':
          // 奶奶/外婆的老公不能直接叫
          break;
      }
    }

    setState(() {
      if (isMale) {
        _result = '您是男性，与 $relation 的关系为：$relation';
      } else {
        if (relation != _specificRelation) {
          _result = '您是女性，与 ${_specificRelation} 的关系为：$relation（配偶）';
        } else {
          _result = '您是女性，与 $relation 的关系为：$relation';
        }
      }
    });
  }

  void _reverseCalculate() {
    // 反向计算：输入关系，显示如何称呼
    if (_specificRelation == null) return;
    
    final relation = _specificRelation!;
    String hint = '';
    
    if (['爷爷', '外公'].contains(relation)) {
      hint = '称呼：${relation == '爷爷' ? '爷爷' : '外公'}\n父亲的父亲为爷爷，母亲的父亲为外公';
    } else if (['奶奶', '外婆'].contains(relation)) {
      hint = '称呼：${relation == '奶奶' ? '奶奶' : '外婆'}\n父亲的母亲为奶奶，母亲的母亲为外婆';
    } else if (['伯父', '叔叔', '舅舅'].contains(relation)) {
      hint = '称呼：${relation}（父亲或母亲的哥哥/弟弟）';
    } else if (['哥哥', '弟弟', '姐姐', '妹妹'].contains(relation)) {
      hint = '称呼：${relation}（同一父母）';
    } else if (['儿子', '女儿'].contains(relation)) {
      hint = '称呼：${relation}（自己生的）';
    } else if (['孙子', '孙女', '外孙', '外孙女'].contains(relation)) {
      hint = '称呼：${relation}（儿女的孩子）';
    } else if (['侄子', '侄女', '外甥', '外甥女'].contains(relation)) {
      hint = '称呼：${relation}（兄弟姐妹的孩子）';
    }
    
    if (hint.isNotEmpty) {
      setState(() => _result = hint);
    }
  }

  Widget _buildRelationSelector() {
    final List<String> categories = _relations.keys.toList();
    
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          '选择亲戚关系类型',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: categories.map((category) {
            return ChoiceChip(
              label: Text(category),
              selected: _relationType == category,
              onSelected: (selected) {
                setState(() {
                  _relationType = selected ? category : null;
                  _specificRelation = null;
                  _result = '';
                });
              },
            );
          }).toList(),
        ),
        if (_relationType != null) ...[
          const SizedBox(height: 20),
          const Text(
            '选择具体关系',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: (_relations[_relationType]!).map((rel) {
              return ChoiceChip(
                label: Text(rel['name']),
                selected: _specificRelation == rel['name'],
                onSelected: (selected) {
                  setState(() {
                    _specificRelation = selected ? rel['name'] : null;
                    _result = '';
                  });
                },
              );
            }).toList(),
          ),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('亲戚称呼计算'),
        centerTitle: true,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 性别选择
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.person),
                        const SizedBox(width: 8),
                        Text(
                          '您的性别',
                          style: theme.textTheme.titleMedium,
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: RadioListTile<String>(
                            title: const Text('男'),
                            value: '男',
                            groupValue: _myGender,
                            onChanged: (value) {
                              setState(() {
                                _myGender = value;
                                _result = '';
                              });
                            },
                          ),
                        ),
                        Expanded(
                          child: RadioListTile<String>(
                            title: const Text('女'),
                            value: '女',
                            groupValue: _myGender,
                            onChanged: (value) {
                              setState(() {
                                _myGender = value;
                                _result = '';
                              });
                            },
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 24),
            
            // 关系选择
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: _buildRelationSelector(),
              ),
            ),
            const SizedBox(height: 24),
            
            // 计算按钮
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    onPressed: _calculateRelation,
                    icon: const Icon(Icons.calculate),
                    label: const Text('计算称呼'),
                  ),
                ),
                const SizedBox(width: 12),
                OutlinedButton.icon(
                  onPressed: _reverseCalculate,
                  icon: const Icon(Icons.help_outline),
                  label: const Text('如何称呼'),
                ),
              ],
            ),
            const SizedBox(height: 24),
            
            // 结果显示
            if (_result.isNotEmpty)
              Card(
                color: theme.colorScheme.primaryContainer,
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    children: [
                      const Icon(
                        Icons.calculate,
                        size: 48,
                        color: Colors.white,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        _result,
                        style: theme.textTheme.titleMedium?.copyWith(
                          color: theme.colorScheme.onPrimaryContainer,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),
              ),
            
            const SizedBox(height: 24),
            
            // 常见关系表
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.table_chart),
                        const SizedBox(width: 8),
                        Text(
                          '亲戚关系对照表',
                          style: theme.textTheme.titleMedium,
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    _buildRelationTable(),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRelationTable() {
    return DefaultTabController(
      length: 3,
      child: Column(
        children: [
          const TabBar(
            tabs: [
              Tab(text: '父系'),
              Tab(text: '母系'),
              Tab(text: '兄弟姐妹'),
            ],
          ),
          SizedBox(
            height: 300,
            child: TabBarView(
              children: [
                _buildTableContent([
                  ['关系', '称呼'],
                  ['父亲', '爸爸'],
                  ['母亲', '妈妈'],
                  ['爷爷', '父亲的爸爸'],
                  ['奶奶', '父亲的妈妈'],
                  ['外公', '母亲的爸爸'],
                  ['外婆', '母亲的妈妈'],
                  ['伯父', '父亲的哥哥'],
                  ['叔叔', '父亲的弟弟'],
                  ['姑姑', '父亲的姐姐/妹妹'],
                  ['舅舅', '母亲的哥哥/弟弟'],
                ]),
                _buildTableContent([
                  ['关系', '称呼'],
                  ['外公', '母亲的爸爸'],
                  ['外婆', '母亲的妈妈'],
                  ['舅舅', '母亲的哥哥/弟弟'],
                  ['舅妈', '舅舅的妻子'],
                ]),
                _buildTableContent([
                  ['关系', '称呼'],
                  ['哥哥', '同父母且年长'],
                  ['姐姐', '同父母且年长'],
                  ['弟弟', '同父母且年幼'],
                  ['妹妹', '同父母且年幼'],
                  ['表哥', '舅舅/姑姑的儿子'],
                  ['表姐', '舅舅/姑姑的女儿'],
                  ['堂哥', '叔叔/伯伯的儿子'],
                  ['堂姐', '叔叔/伯伯的女儿'],
                ]),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTableContent(List<List<String>> data) {
    return ListView(
      children: data.map((row) {
        return Row(
          children: row.map((cell) {
            return Expanded(
              child: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  border: Border(
                    bottom: BorderSide(color: Colors.grey.shade300),
                  ),
                ),
                child: Text(cell, textAlign: TextAlign.center),
              ),
            );
          }).toList(),
        );
      }).toList(),
    );
  }
}
