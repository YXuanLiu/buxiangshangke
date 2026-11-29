import 'package:flutter/material.dart';
import '../state/app_controller.dart';
import '../widgets/dynamic_background.dart';

/// 空教室一键查询页（覆盖北校区、南校区、鼓山校区真实楼栋编码与节次筛选）
class EmptyClassroomScreen extends StatefulWidget {
  final AppController controller;

  const EmptyClassroomScreen({super.key, required this.controller});

  @override
  State<EmptyClassroomScreen> createState() => _EmptyClassroomScreenState();
}

class _EmptyClassroomScreenState extends State<EmptyClassroomScreen> {
  static const Map<String, String> _campuses = {
    '1': '北校区（旗山）',
    '5': '南校区',
    '2': '鼓山校区',
  };

  static const Map<String, List<(String code, String name)>> _buildingsByCampus = {
    '1': [
      ('', '全部教学楼'),
      ('1001', '博学1#'),
      ('1002', '博学2#'),
      ('1003', '博学3#'),
      ('1004', '博学4#'),
      ('1005', '博学5#'),
      ('1006', '博学6#'),
      ('1007', '博学7#'),
      ('1008', '至真C'),
      ('1009', '厚德B'),
      ('1010', '逸夫A'),
      ('1011', '至诚C'),
      ('1012', '思源B'),
      ('1014', '自强B'),
    ],
    '5': [
      ('', '全部教学楼'),
      ('5001', '博雅1#'),
      ('5002', '博雅2#'),
      ('5003', '博雅3#'),
      ('5004', '教学实验楼'),
      ('5005', '至勤D'),
      ('5006', '田家炳楼'),
    ],
    '2': [
      ('', '全部教学楼'),
      ('GS02', '第二实验楼'),
    ],
  };

  String _campusId = '1';
  String _buildingCode = '';
  late int _week;
  late int _weekday;
  final Set<int> _selectedPeriods = {1, 2};

  bool _loading = false;
  List<Map<String, String>>? _results;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _week = widget.controller.currentWeek;
    _weekday = now.weekday;
    // 根据当前时间智能预设节次
    final h = now.hour;
    if (h >= 12 && h < 18) {
      _selectedPeriods
        ..clear()
        ..addAll([5, 6]);
    } else if (h >= 18) {
      _selectedPeriods
        ..clear()
        ..addAll([9, 10]);
    }
  }

  Future<void> _search() async {
    if (!widget.controller.hasCredentials) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('请先在“我的”页面登录教务账号后再查空教室')),
      );
      return;
    }
    setState(() => _loading = true);
    try {
      final list = await widget.controller.syncEngine.queryEmptyClassrooms(
        username: widget.controller.username,
        password: widget.controller.password,
        xnm: widget.controller.profile.currentXnm,
        xqm: widget.controller.profile.currentXqm,
        xqhId: _campusId,
        lh: _buildingCode,
        week: _week,
        weekday: _weekday,
        periods: _selectedPeriods.toList()..sort(),
      );
      if (mounted) setState(() => _results = list);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final cardAlpha = widget.controller.themeSettings.cardOpacity;
    final buildings = _buildingsByCampus[_campusId] ?? const [('', '全部教学楼')];
    const weekDays = ['周一', '周二', '周三', '周四', '周五', '周六', '周日'];

    return DynamicBackgroundScaffold(
      settings: widget.controller.themeSettings,
      child: Scaffold(
        appBar: AppBar(title: const Text('空闲教室查询')),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 36),
          children: [
            GlassCard(
              opacityOverride: cardAlpha,
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          initialValue: _campusId,
                          decoration: const InputDecoration(labelText: '校区'),
                          items: _campuses.entries
                              .map(
                                (e) => DropdownMenuItem(
                                  value: e.key,
                                  child: Text(
                                    e.value,
                                    style: const TextStyle(fontSize: 13.5),
                                  ),
                                ),
                              )
                              .toList(),
                          onChanged: (v) {
                            if (v == null) return;
                            setState(() {
                              _campusId = v;
                              _buildingCode = '';
                            });
                          },
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          key: ValueKey(_campusId),
                          initialValue: _buildingCode,
                          decoration: const InputDecoration(labelText: '教学楼'),
                          items: buildings
                              .map(
                                (b) => DropdownMenuItem(
                                  value: b.$1,
                                  child: Text(
                                    b.$2,
                                    style: const TextStyle(fontSize: 13.5),
                                  ),
                                ),
                              )
                              .toList(),
                          onChanged: (v) {
                            if (v != null) setState(() => _buildingCode = v);
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: DropdownButtonFormField<int>(
                          initialValue: _week,
                          decoration: const InputDecoration(labelText: '教学周'),
                          items: List.generate(
                            widget.controller.profile.totalWeeks,
                            (i) => DropdownMenuItem(
                              value: i + 1,
                              child: Text('第 ${i + 1} 周'),
                            ),
                          ),
                          onChanged: (v) {
                            if (v != null) setState(() => _week = v);
                          },
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: DropdownButtonFormField<int>(
                          initialValue: _weekday,
                          decoration: const InputDecoration(labelText: '星期'),
                          items: List.generate(
                            7,
                            (i) => DropdownMenuItem(
                              value: i + 1,
                              child: Text(weekDays[i]),
                            ),
                          ),
                          onChanged: (v) {
                            if (v != null) setState(() => _weekday = v);
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      const Text(
                        '空闲节次：',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const Spacer(),
                      TextButton(
                        onPressed: () => setState(
                          () => _selectedPeriods
                            ..clear()
                            ..addAll([1, 2, 3, 4]),
                        ),
                        style: TextButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                        ),
                        child: const Text('上午', style: TextStyle(fontSize: 12)),
                      ),
                      TextButton(
                        onPressed: () => setState(
                          () => _selectedPeriods
                            ..clear()
                            ..addAll([5, 6, 7, 8]),
                        ),
                        style: TextButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                        ),
                        child: const Text('下午', style: TextStyle(fontSize: 12)),
                      ),
                      TextButton(
                        onPressed: () => setState(
                          () => _selectedPeriods
                            ..clear()
                            ..addAll([9, 10, 11]),
                        ),
                        style: TextButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                        ),
                        child: const Text('晚上', style: TextStyle(fontSize: 12)),
                      ),
                    ],
                  ),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: List.generate(11, (idx) {
                      final p = idx + 1;
                      final sel = _selectedPeriods.contains(p);
                      return FilterChip(
                        selected: sel,
                        showCheckmark: false,
                        visualDensity: VisualDensity.compact,
                        label: Text('$p节', style: const TextStyle(fontSize: 11.5)),
                        onSelected: (v) {
                          setState(() {
                            if (v) {
                              _selectedPeriods.add(p);
                            } else if (_selectedPeriods.length > 1) {
                              _selectedPeriods.remove(p);
                            }
                          });
                        },
                      );
                    }),
                  ),
                  const SizedBox(height: 14),
                  FilledButton.icon(
                    onPressed: _loading ? null : _search,
                    icon: _loading
                        ? const SizedBox(
                            width: 17,
                            height: 17,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.search_rounded),
                    label: Text(_loading ? '正在查询教务空闲场地...' : '查询空闲自习室'),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 14),

            if (_results != null) ...[
              Padding(
                padding: const EdgeInsets.only(bottom: 8, left: 4),
                child: Text(
                  '共找到 ${_results!.length} 间空闲教室',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: scheme.primary,
                  ),
                ),
              ),
              if (_results!.isEmpty)
                GlassCard(
                  opacityOverride: cardAlpha,
                  padding: const EdgeInsets.all(24),
                  child: const Center(child: Text('该时段所选教学楼暂无空闲教室')),
                )
              else
                ..._results!.map((room) {
                  return GlassCard(
                    opacityOverride: cardAlpha,
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 15,
                      vertical: 12,
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.meeting_room_outlined,
                          color: scheme.primary,
                          size: 20,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                room['name'] ?? '',
                                style: TextStyle(
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w700,
                                  color: scheme.onSurface,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                [
                                  if ((room['building'] ?? '').isNotEmpty)
                                    room['building']!,
                                  if ((room['type'] ?? '').isNotEmpty)
                                    room['type']!,
                                ].join(' · '),
                                style: TextStyle(
                                  fontSize: 11.5,
                                  color: scheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if ((room['seats'] ?? '').isNotEmpty)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: scheme.primary.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              '${room['seats']} 座',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: scheme.primary,
                              ),
                            ),
                          ),
                      ],
                    ),
                  );
                }),
            ],
          ],
        ),
      ),
    );
  }
}
