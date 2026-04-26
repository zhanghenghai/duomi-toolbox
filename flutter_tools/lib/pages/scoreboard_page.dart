import 'package:flutter/material.dart';

class ScoreboardPage extends StatefulWidget {
  const ScoreboardPage({super.key});

  @override
  State<ScoreboardPage> createState() => _ScoreboardPageState();
}

class _ScoreboardPageState extends State<ScoreboardPage> {
  int _teamAScore = 0;
  int _teamBScore = 0;
  String _teamAName = '主队';
  String _teamBName = '客队';
  bool _isHorizontal = false; // false=竖向, true=横向

  void _incrementScore(bool isTeamA, int points) {
    setState(() {
      if (isTeamA) {
        _teamAScore += points;
        if (_teamAScore < 0) _teamAScore = 0;
      } else {
        _teamBScore += points;
        if (_teamBScore < 0) _teamBScore = 0;
      }
    });
  }

  void _resetScores() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('重置比分'),
        content: const Text('确定要重置比分吗？'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () {
              setState(() {
                _teamAScore = 0;
                _teamBScore = 0;
              });
              Navigator.pop(context);
            },
            child: const Text('确定'),
          ),
        ],
      ),
    );
  }

  void _editTeamName(bool isTeamA) {
    final controller = TextEditingController(
      text: isTeamA ? _teamAName : _teamBName,
    );
    
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('编辑${isTeamA ? "主队" : "客队"}名称'),
        content: TextField(
          controller: controller,
          decoration: const InputDecoration(
            border: OutlineInputBorder(),
            hintText: '请输入队伍名称',
          ),
          autofocus: true,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () {
              setState(() {
                if (isTeamA) {
                  _teamAName = controller.text.isEmpty ? '主队' : controller.text;
                } else {
                  _teamBName = controller.text.isEmpty ? '客队' : controller.text;
                }
              });
              Navigator.pop(context);
            },
            child: const Text('确定'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    
    return Scaffold(
      appBar: AppBar(
        title: const Text('得分计数器'),
        centerTitle: true,
        actions: [
          IconButton(
            icon: Icon(_isHorizontal ? Icons.view_agenda : Icons.view_day),
            onPressed: () {
              setState(() {
                _isHorizontal = !_isHorizontal;
              });
            },
            tooltip: _isHorizontal ? '切换到竖向' : '切换到横向',
          ),
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _resetScores,
            tooltip: '重置比分',
          ),
        ],
      ),
      body: _isHorizontal ? _buildHorizontalLayout(theme) : _buildVerticalLayout(theme),
    );
  }

  // 竖向布局（上下）
  Widget _buildVerticalLayout(ThemeData theme) {
    return Column(
      children: [
        // 主队区域
        Expanded(
          child: _TeamScoreCard(
            teamName: _teamAName,
            score: _teamAScore,
            color: Colors.blue,
            onEditName: () => _editTeamName(true),
            onAddPoint: (points) => _incrementScore(true, points),
          ),
        ),
        
        // 分隔线和比分对比
        Container(
          height: 60,
          decoration: BoxDecoration(
            color: theme.colorScheme.surface,
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.1),
                blurRadius: 10,
                offset: const Offset(0, -2),
              ),
              BoxShadow(
                color: Colors.black.withOpacity(0.1),
                blurRadius: 10,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Center(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  _teamAScore.toString(),
                  style: theme.textTheme.displayMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: Colors.blue,
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Text(
                    ':',
                    style: theme.textTheme.displayMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: theme.colorScheme.onSurface,
                    ),
                  ),
                ),
                Text(
                  _teamBScore.toString(),
                  style: theme.textTheme.displayMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: Colors.red,
                  ),
                ),
              ],
            ),
          ),
        ),
        
        // 客队区域
        Expanded(
          child: _TeamScoreCard(
            teamName: _teamBName,
            score: _teamBScore,
            color: Colors.red,
            onEditName: () => _editTeamName(false),
            onAddPoint: (points) => _incrementScore(false, points),
          ),
        ),
      ],
    );
  }

  // 横向布局（左右）
  Widget _buildHorizontalLayout(ThemeData theme) {
    return Row(
      children: [
        // 主队区域
        Expanded(
          child: _TeamScoreCard(
            teamName: _teamAName,
            score: _teamAScore,
            color: Colors.blue,
            onEditName: () => _editTeamName(true),
            onAddPoint: (points) => _incrementScore(true, points),
          ),
        ),
        
        // 分隔线和比分对比
        Container(
          width: 80,
          decoration: BoxDecoration(
            color: theme.colorScheme.surface,
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.1),
                blurRadius: 10,
                offset: const Offset(-2, 0),
              ),
              BoxShadow(
                color: Colors.black.withOpacity(0.1),
                blurRadius: 10,
                offset: const Offset(2, 0),
              ),
            ],
          ),
          child: Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  _teamAScore.toString(),
                  style: theme.textTheme.displayMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: Colors.blue,
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Text(
                    ':',
                    style: theme.textTheme.displayMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: theme.colorScheme.onSurface,
                    ),
                  ),
                ),
                Text(
                  _teamBScore.toString(),
                  style: theme.textTheme.displayMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: Colors.red,
                  ),
                ),
              ],
            ),
          ),
        ),
        
        // 客队区域
        Expanded(
          child: _TeamScoreCard(
            teamName: _teamBName,
            score: _teamBScore,
            color: Colors.red,
            onEditName: () => _editTeamName(false),
            onAddPoint: (points) => _incrementScore(false, points),
          ),
        ),
      ],
    );
  }
}

class _TeamScoreCard extends StatelessWidget {
  final String teamName;
  final int score;
  final Color color;
  final VoidCallback onEditName;
  final Function(int) onAddPoint;

  const _TeamScoreCard({
    required this.teamName,
    required this.score,
    required this.color,
    required this.onEditName,
    required this.onAddPoint,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            color.withOpacity(0.1),
            color.withOpacity(0.05),
          ],
        ),
      ),
      child: Center(
        child: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                // 队伍名称
                InkWell(
                  onTap: onEditName,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          teamName,
                          style: theme.textTheme.headlineMedium?.copyWith(
                            color: color,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Icon(Icons.edit, color: color, size: 20),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                
                // 得分显示（带翻牌动画）
                _FlipScore(score: score, color: color),
                
                const SizedBox(height: 16),
                
                // 操作按钮
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 12,
                    runSpacing: 12,
                    children: [
                      // -1 按钮
                      _ScoreButton(
                        label: '-1',
                        color: color.withOpacity(0.7),
                        onPressed: () => onAddPoint(-1),
                      ),
                      // +1 按钮
                      _ScoreButton(
                        label: '+1',
                        color: color,
                        onPressed: () => onAddPoint(1),
                        isLarge: true,
                      ),
                      // +2 按钮
                      _ScoreButton(
                        label: '+2',
                        color: color,
                        onPressed: () => onAddPoint(2),
                      ),
                      // +3 按钮
                      _ScoreButton(
                        label: '+3',
                        color: color,
                        onPressed: () => onAddPoint(3),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _FlipScore extends StatelessWidget {
  final int score;
  final Color color;

  const _FlipScore({
    required this.score,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final scoreStr = score.toString().padLeft(3, '0');
    
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: scoreStr.split('').map((digit) {
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: _FlipDigit(digit: digit, color: color),
        );
      }).toList(),
    );
  }
}

class _FlipDigit extends StatelessWidget {
  final String digit;
  final Color color;

  const _FlipDigit({
    required this.digit,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 300),
      transitionBuilder: (child, animation) {
        return ScaleTransition(
          scale: animation,
          child: child,
        );
      },
      child: Container(
        key: ValueKey(digit),
        width: 60,
        height: 90,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(12),
          boxShadow: [
            BoxShadow(
              color: color.withOpacity(0.3),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Center(
          child: Text(
            digit,
            style: const TextStyle(
              fontSize: 56,
              fontWeight: FontWeight.bold,
              color: Colors.white,
              fontFamily: 'monospace',
            ),
          ),
        ),
      ),
    );
  }
}

class _ScoreButton extends StatelessWidget {
  final String label;
  final Color color;
  final VoidCallback onPressed;
  final bool isLarge;

  const _ScoreButton({
    required this.label,
    required this.color,
    required this.onPressed,
    this.isLarge = false,
  });

  @override
  Widget build(BuildContext context) {
    final size = isLarge ? 70.0 : 56.0;
    final fontSize = isLarge ? 24.0 : 20.0;
    
    return Material(
      color: color,
      borderRadius: BorderRadius.circular(isLarge ? 40 : 32),
      elevation: isLarge ? 6 : 4,
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(isLarge ? 40 : 32),
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(isLarge ? 40 : 32),
          ),
          child: Center(
            child: Text(
              label,
              style: TextStyle(
                color: Colors.white,
                fontSize: fontSize,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
