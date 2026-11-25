import 'package:flutter/material.dart';

import '../../models/study_plan.dart';
import '../../services/api_exception.dart';
import '../../services/api_service.dart';
import '../../core/date_time_text.dart';
import '../../widgets/learning_widgets.dart';
import '../../widgets/moodle_button.dart';
import '../../widgets/plan_item_sheet.dart';
import 'focus_timer_screen.dart';

const _weekdays = ['T2', 'T3', 'T4', 'T5', 'T6', 'T7', 'CN'];

String _weekday(DateTime d) => _weekdays[d.weekday - 1];
String _dm(DateTime d) => '${d.day}/${d.month}';
bool _sameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

/// V2-N6 "Kế hoạch tuần": 7-day strip, daily list with check-off, minutes used vs budget.
class StudyPlanScreen extends StatefulWidget {
  final ApiService api;

  /// Day to open on (e.g. the day an item was just added to); default today.
  final DateTime? initialDate;
  const StudyPlanScreen({super.key, required this.api, this.initialDate});

  @override
  State<StudyPlanScreen> createState() => _StudyPlanScreenState();
}

class _StudyPlanScreenState extends State<StudyPlanScreen> {
  StudyPlanWeek? _week;
  Object? _error;
  bool _busy = false;
  int _budget = 60;
  DateTime? _selected;
  bool _changed = false;

  @override
  void initState() {
    super.initState();
    _selected = widget.initialDate;
    _load();
  }

  /// Adds a personal item, or edits [editing]; the plan reloads and shows that day.
  Future<void> _edit({PlanItem? editing}) async {
    final week = _week;
    if (week == null) return;
    final saved = await showPlanItemSheet(
      context,
      api: widget.api,
      editing: editing,
      initialDate: _selected ?? week.today,
      today: week.today,
    );
    if (saved == null || !mounted) return;
    _changed = true;
    setState(() => _selected = saved.date);
    _snack(editing == null ? 'Đã thêm vào kế hoạch' : 'Đã lưu thay đổi');
    await _load();
  }

  Future<void> _delete(PlanItem item) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Xóa khỏi kế hoạch?'),
        content: Text(item.title),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Giữ lại'),
          ),
          FilledButton(
            key: const Key('plan-delete-ok'),
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Xóa'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    try {
      await widget.api.deletePlanItem(item.id);
      if (!mounted) return;
      _changed = true;
      _snack('Đã xóa khỏi kế hoạch');
      await _load();
    } catch (e) {
      if (mounted) _snack('Chưa xóa được. ${apiErrorMessage(e)}');
    }
  }

  /// Replaces the message on screen (a queued one would appear seconds after the action).
  void _snack(String text) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));

  Future<void> _load() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      var w = await widget.api.getStudyPlan();
      if (!mounted) return;
      // A reload must not hide a choice that is still being saved.
      for (final e in _wanted.entries) {
        final item = w.itemById(e.key);
        if (item != null) w = w.replace(item.withStatus(e.value));
      }
      setState(() {
        // 23/11: chỉ lấy mức máy chủ suy ra ở lần tải đầu; tải lại không đổi lựa chọn của người dùng.
        if (_week == null) _budget = w.dailyMinutes;
        _week = w;
        _selected ??= w.today;
      });
    } catch (e) {
      if (mounted) setState(() => _error = e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _generate() async {
    setState(() => _busy = true);
    try {
      final w = await widget.api.generateStudyPlan(_budget);
      if (!mounted) return;
      setState(() {
        _week = w;
        _selected = w.today;
        _changed = true;
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(apiErrorMessage(e))));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Latest status the student chose per item, not yet confirmed by the server.
  final _wanted = <int, PlanStatus>{};

  /// Last server-confirmed version of an item with a pending change (what a failure falls back to).
  final _confirmed = <int, PlanItem>{};

  /// Items with a save running. One request per item at a time: a newer choice is sent after the
  /// running one answers, so responses can never arrive out of order and overwrite a newer choice.
  final _saving = <int>{};

  void _setStatus(PlanItem item, PlanStatus status) {
    final week = _week;
    if (week == null) return;
    // The item on screen is server-confirmed unless a change is already pending.
    _confirmed.putIfAbsent(item.id, () => item);
    _wanted[item.id] = status;
    setState(() => _week = week.replace(item.withStatus(status)));
    if (_saving.add(item.id)) _drain(item.id);
  }

  Future<void> _drain(int id) async {
    try {
      while (true) {
        final want = _wanted[id]!;
        final saved = await widget.api.setPlanItemStatus(id, want);
        if (!mounted) return;
        _confirmed[id] = saved;
        _changed = true;
        if (_wanted[id] == want) {
          _wanted.remove(id);
          _confirmed.remove(id);
          setState(() {
            _week = _week!.replace(saved);
            _saving.remove(id);
          });
          return;
        }
        // The student changed it again while this was saving: send the newer choice.
      }
    } catch (e) {
      if (!mounted) return;
      final back = _confirmed.remove(id);
      _wanted.remove(id);
      setState(() {
        if (back != null) _week = _week!.replace(back);
        _saving.remove(id);
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          key: const Key('plan-save-failed'),
          content: Text(
            'Chưa lưu được "${back?.title ?? 'việc học'}": đang hiện trạng thái '
            'đã lưu trước đó. ${apiErrorMessage(e)}',
          ),
        ),
      );
    }
  }

  Future<void> _focus(int? planItemId) async {
    final changed = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) =>
            FocusTimerScreen(api: widget.api, initialPlanItemId: planItemId),
      ),
    );
    if (changed == true && mounted) {
      _changed = true;
      await _load();
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: false,
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop) Navigator.pop(context, _changed);
    },
    child: Scaffold(
      appBar: AppBar(
        title: const Text('Kế hoạch tuần'),
        actions: [
          IconButton(
            key: const Key('plan-focus'),
            tooltip: 'Học tập trung',
            icon: const Icon(Icons.timer_outlined),
            onPressed: () => _focus(null),
          ),
        ],
      ),
      body: _body(),
      floatingActionButton: _week?.personalItems == true
          ? FloatingActionButton.extended(
              key: const Key('plan-add'),
              onPressed: _busy ? null : () => _edit(),
              icon: const Icon(Icons.add),
              label: const Text('Thêm việc học'),
            )
          : null,
    ),
  );

  Widget _body() {
    final week = _week;
    if (week == null) {
      if (_busy) return const Center(child: CircularProgressIndicator());
      return ListView(
        children: [
          EmptyState(
            _error == null
                ? 'Chưa tải được kế hoạch'
                : apiErrorMessage(_error!),
            icon: Icons.cloud_off,
          ),
          Center(
            child: OutlinedButton.icon(
              onPressed: _load,
              icon: const Icon(Icons.refresh),
              label: const Text('Thử lại'),
            ),
          ),
        ],
      );
    }
    final day = week.dayOf(_selected ?? week.today) ?? week.days.first;
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            'Thời gian học mỗi ngày (phút)',
            style: Theme.of(context).textTheme.titleSmall,
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: SegmentedButton<int>(
                  key: const Key('plan-budget'),
                  showSelectedIcon: false,
                  segments: [
                    for (final m in const [30, 60, 90, 120])
                      ButtonSegment(value: m, label: Text('$m')),
                  ],
                  selected: {_budget},
                  onSelectionChanged: (s) => setState(() => _budget = s.first),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          FilledButton.icon(
            key: const Key('plan-generate'),
            onPressed: _busy ? null : _generate,
            icon: const Icon(Icons.auto_awesome),
            label: Text(
              week.isEmpty
                  ? 'Lập kế hoạch $_budget phút/ngày'
                  : 'Lập lại kế hoạch $_budget phút/ngày',
            ),
          ),
          if (week.overloaded.isNotEmpty)
            _OverloadCard(week.overloaded, week.today),
          const SizedBox(height: 12),
          // 23/11: 7 ngày vừa chiều ngang khi đủ chỗ (trước: ngày CN bị cắt, phải vuốt mới thấy).
          LayoutBuilder(
            builder: (context, box) {
              final slot = box.maxWidth / week.days.length;
              final fits = slot >= 44;
              final chips = [
                for (final d in week.days)
                  _DayChip(
                    day: d,
                    budget: week.dailyMinutes,
                    width: fits ? slot - 6 : 56,
                    selected: _sameDay(d.date, day.date),
                    today: _sameDay(d.date, week.today),
                    onTap: () => setState(() => _selected = d.date),
                  ),
              ];
              return SizedBox(
                height: 32 + MediaQuery.textScalerOf(context).scale(76),
                child: fits
                    ? Row(children: chips)
                    : ListView(
                        scrollDirection: Axis.horizontal,
                        children: chips,
                      ),
              );
            },
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: Text(
                  '${_sameDay(day.date, week.today) ? 'Hôm nay' : _weekday(day.date)}, ${_dm(day.date)}',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  'Đã học ${day.doneMinutes}/${day.plannedMinutes} phút',
                  key: const Key('plan-day-minutes'),
                  textAlign: TextAlign.end,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          LinearProgressIndicator(
            value: day.plannedMinutes == 0
                ? 0
                : (day.doneMinutes / day.plannedMinutes).clamp(0, 1).toDouble(),
            minHeight: 8,
            borderRadius: BorderRadius.circular(4),
          ),
          const SizedBox(height: 8),
          if (day.items.isEmpty)
            EmptyState(
              week.isEmpty ? 'Chưa có kế hoạch' : 'Ngày trống',
              icon: Icons.event_available,
            ),
          for (final item in day.items)
            Card(
              // 23/11: nút ⋮ tách khỏi ô đánh dấu để trình đọc màn hình chạm được menu (trước: bị gộp).
              child: Row(
                children: [
                  Expanded(
                    child: CheckboxListTile(
                      key: Key('plan-item-${item.id}'),
                      value: item.status == PlanStatus.done,
                      onChanged: item.status == PlanStatus.skipped
                          ? null
                          : (v) => _setStatus(
                              item,
                              v == true ? PlanStatus.done : PlanStatus.planned,
                            ),
                      title: Text(
                        item.title,
                        style: item.status == PlanStatus.planned
                            ? null
                            : const TextStyle(
                                decoration: TextDecoration.lineThrough,
                              ),
                      ),
                      subtitle: Text(
                        [
                          '${item.typeLabel} · ${item.minutes} phút'
                              '${item.manual ? ' · Bạn thêm' : ''}'
                              '${_saving.contains(item.id) ? ' · Đang lưu…' : ''}',
                          if (item.status == PlanStatus.done) 'Đã học',
                          // Trạng thái trên LMS nói riêng: "đã học" trong kế hoạch ≠ đã nộp/làm bài.
                          if (item.lms?.done == true)
                            item.sourceType == 'quiz'
                                ? 'Đã làm bài trên LMS'
                                : 'Đã nộp bài trên LMS'
                          else if (item.lms?.due != null)
                            '${item.sourceType == 'quiz' ? 'Chưa làm' : 'Chưa nộp'} trên LMS · hạn ${formatDeadline(item.lms!.due)}',
                          if (item.lmsMissing)
                            'Không còn trong danh sách việc LMS',
                          if (item.note != null) item.note!,
                        ].join('\n'),
                      ),
                      controlAffinity: ListTileControlAffinity.leading,
                    ),
                  ),
                  PopupMenuButton<String>(
                    tooltip: 'Tùy chọn',
                    onSelected: (v) => switch (v) {
                      'focus' => _focus(item.id),
                      'edit' => _edit(editing: item),
                      'delete' => _delete(item),
                      'lms' => openMoodle(
                        context,
                        item.lms?.moodlePath,
                        item.lms?.courseModuleId,
                      ),
                      _ => _setStatus(item, PlanStatus.values.byName(v)),
                    },
                    itemBuilder: (_) => [
                      if (item.status == PlanStatus.planned)
                        const PopupMenuItem(
                          value: 'focus',
                          child: Text('Học tập trung'),
                        ),
                      if (item.status == PlanStatus.planned &&
                          week.personalItems)
                        PopupMenuItem(
                          key: Key('plan-edit-${item.id}'),
                          value: 'edit',
                          child: const Text('Đổi ngày, thời lượng'),
                        ),
                      if (moodleActivityUri(
                            item.lms?.moodlePath,
                            item.lms?.courseModuleId,
                          ) !=
                          null)
                        const PopupMenuItem(
                          value: 'lms',
                          child: Text('Mở trên LMS'),
                        ),
                      if (item.manual && week.personalItems)
                        PopupMenuItem(
                          key: Key('plan-delete-${item.id}'),
                          value: 'delete',
                          child: const Text('Xóa khỏi kế hoạch'),
                        ),
                      if (item.status != PlanStatus.skipped)
                        const PopupMenuItem(
                          value: 'skipped',
                          child: Text('Bỏ qua'),
                        )
                      else
                        const PopupMenuItem(
                          value: 'planned',
                          child: Text('Khôi phục'),
                        ),
                    ],
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _DayChip extends StatelessWidget {
  final PlanDay day;
  final int budget;
  final bool selected;
  final bool today;
  final VoidCallback onTap;
  final double width;

  const _DayChip({
    required this.day,
    required this.budget,
    required this.selected,
    required this.today,
    required this.onTap,
    this.width = 56,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final fill = budget == 0
        ? 0.0
        : (day.plannedMinutes / budget).clamp(0, 1).toDouble();
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: Semantics(
        button: true,
        selected: selected,
        label:
            '${_weekday(day.date)} ${_dm(day.date)}${today ? ', hôm nay' : ''}, '
            '${day.plannedMinutes} phút trong kế hoạch',
        // Thao tác chạm phải khai báo ở đây: excludeSemantics bỏ cả hành động của InkWell bên trong.
        onTap: onTap,
        excludeSemantics: true,
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: Container(
            width: width,
            padding: const EdgeInsets.symmetric(vertical: 8),
            decoration: BoxDecoration(
              color: selected
                  ? scheme.primaryContainer
                  : scheme.surfaceContainerLow,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: today ? scheme.primary : scheme.outlineVariant,
                width: today ? 2 : 1,
              ),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              // 23/11: ô hẹp (7 ngày vừa màn) + chữ lớn: thu nhỏ chữ thay vì xuống dòng/tràn.
              children: [
                for (final (text, style) in [
                  (
                    _weekday(day.date),
                    const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  (_dm(day.date), Theme.of(context).textTheme.bodySmall),
                ])
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(text, style: style),
                  ),
                const SizedBox(height: 6),
                SizedBox(
                  width: (width - 16).clamp(20, 36).toDouble(),
                  child: LinearProgressIndicator(value: fill, minHeight: 4),
                ),
                const SizedBox(height: 4),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    '${day.plannedMinutes}′',
                    style: Theme.of(context).textTheme.labelSmall,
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

class _OverloadCard extends StatelessWidget {
  final List<OverloadItem> items;
  final DateTime today;
  const _OverloadCard(this.items, this.today);

  /// Past-due work that does not fit is not "late because of overload": it is already overdue.
  static String _title(List<OverloadItem> items, DateTime today) {
    final start = DateTime(today.year, today.month, today.day);
    final overdue = items
        .where((i) => i.due != null && i.due!.isBefore(start))
        .length;
    if (overdue == items.length) {
      return 'Chưa xếp vào kế hoạch: $overdue việc đã quá hạn';
    }
    if (overdue == 0) {
      return 'Quá tải: ${items.length} việc không kịp trước hạn';
    }
    return 'Quá tải: ${items.length - overdue} việc không kịp trước hạn, $overdue việc đã quá hạn';
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      key: const Key('plan-overload'),
      color: scheme.errorContainer,
      margin: const EdgeInsets.only(top: 12),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              _title(items, today),
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: scheme.onErrorContainer,
              ),
            ),
            const SizedBox(height: 4),
            for (final o in items.take(5))
              Text(
                '• ${o.title}${o.due == null ? '' : ' (hạn ${_dm(o.due!)})'}',
                style: TextStyle(color: scheme.onErrorContainer),
              ),
            if (items.length > 5)
              Text(
                'và ${items.length - 5} việc khác',
                style: TextStyle(color: scheme.onErrorContainer),
              ),
          ],
        ),
      ),
    );
  }
}

/// Dashboard card "Hôm nay: 3 việc · 105 phút"; opens the plan. Hidden when the plan cannot load.
class TodayPlanCard extends StatefulWidget {
  final ApiService api;
  const TodayPlanCard({super.key, required this.api});

  @override
  State<TodayPlanCard> createState() => _TodayPlanCardState();
}

class _TodayPlanCardState extends State<TodayPlanCard> {
  late Future<StudyPlanWeek?> _future = _load();

  @override
  void initState() {
    super.initState();
    widget.api.studyDataVersion.addListener(_reload);
  }

  @override
  void dispose() {
    widget.api.studyDataVersion.removeListener(_reload);
    super.dispose();
  }

  void _reload() {
    if (!mounted) return;
    setState(() {
      _future = _load();
    });
  }

  Future<StudyPlanWeek?> _load() async {
    try {
      return await widget.api.getStudyPlan();
    } catch (e) {
      debugPrint('Today plan card: $e');
      return null;
    }
  }

  Future<void> _open() async {
    final changed = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => StudyPlanScreen(api: widget.api)),
    );
    if (changed == true && mounted) {
      setState(() {
        _future = _load();
      });
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<StudyPlanWeek?>(
    future: _future,
    builder: (context, snap) {
      final w = snap.data;
      if (w == null) return const SizedBox.shrink();
      final today = w.dayOf(w.today);
      final open =
          today?.items.where((i) => i.status == PlanStatus.planned).toList() ??
          const [];
      final minutes = open.fold<int>(0, (s, i) => s + i.minutes);
      return Card(
        key: const Key('today-plan-card'),
        child: ListTile(
          leading: const Icon(Icons.event_note),
          title: Text(
            w.isEmpty
                ? 'Lập kế hoạch học tuần'
                : open.isEmpty
                ? 'Hôm nay: đã xong kế hoạch'
                : 'Hôm nay: ${open.length} việc · $minutes phút',
          ),
          trailing: const Icon(Icons.chevron_right),
          onTap: _open,
        ),
      );
    },
  );
}
