import 'package:flutter/material.dart';

import '../models/student_course.dart';
import '../models/student_course_detail.dart';
import '../models/study_plan.dart';
import '../services/api_exception.dart';
import '../services/api_service.dart';

/// 23/11 (D3): add a task to the plan, add a personal study item, or edit an item (day, minutes,
/// title of a personal item, note). Returns the saved item, or null when closed without saving.
///
/// Days offered = the week the plan screen shows (today + 6), so an added item is always visible.
/// Errors stay inside the sheet next to what was typed; nothing typed is lost on a failed save.
Future<PlanItem?> showPlanItemSheet(
  BuildContext context, {
  required ApiService api,
  StudentTask? task,
  PlanItem? editing,
  DateTime? initialDate,
  DateTime? today,
}) => showModalBottomSheet<PlanItem>(
  context: context,
  isScrollControlled: true,
  showDragHandle: true,
  builder: (_) => _PlanItemSheet(
    api: api,
    task: task,
    editing: editing,
    initialDate: initialDate,
    today: today ?? DateTime.now(),
  ),
);

/// Plan source type of an LMS task, or null when it cannot be linked (no id / other type).
String? planSourceType(StudentTask t) => t.sourceId == null
    ? null
    : t.isAssignment
    ? 'assign'
    : t.type == 'quiz'
    ? 'quiz'
    : null;

const planMinuteOptions = [15, 30, 45, 60, 90, 120];

String planDayLabel(DateTime d, DateTime today) {
  final day = DateTime(d.year, d.month, d.day);
  final t = DateTime(today.year, today.month, today.day);
  final diff = day.difference(t).inDays;
  const weekdays = ['T2', 'T3', 'T4', 'T5', 'T6', 'T7', 'CN'];
  final dm = '${d.day}/${d.month}';
  if (diff == 0) return 'Hôm nay $dm';
  if (diff == 1) return 'Ngày mai $dm';
  return '${weekdays[d.weekday - 1]} $dm';
}

class _PlanItemSheet extends StatefulWidget {
  final ApiService api;
  final StudentTask? task;
  final PlanItem? editing;
  final DateTime? initialDate;
  final DateTime today;
  const _PlanItemSheet({
    required this.api,
    required this.today,
    this.task,
    this.editing,
    this.initialDate,
  });

  @override
  State<_PlanItemSheet> createState() => _PlanItemSheetState();
}

class _PlanItemSheetState extends State<_PlanItemSheet> {
  late final List<DateTime> _days = [
    for (var i = 0; i < 7; i++)
      DateTime(widget.today.year, widget.today.month, widget.today.day + i),
  ];
  late DateTime _day;
  late int _minutes;
  late final _title = TextEditingController(text: widget.editing?.title);
  late final _note = TextEditingController(text: widget.editing?.note);
  List<StudentCourse>? _courses;
  Object? _coursesError;
  int? _courseId;
  bool _saving = false;
  String? _error;

  bool get _custom =>
      widget.task == null &&
      (widget.editing == null || widget.editing!.personal);

  @override
  void initState() {
    super.initState();
    final start = widget.editing?.date ?? widget.initialDate ?? _days.first;
    _day = _days.firstWhere((d) => _same(d, start), orElse: () => _days.first);
    _minutes =
        widget.editing?.minutes ??
        (widget.task?.type == 'quiz' ? 45 : (widget.task != null ? 60 : 30));
    _courseId = widget.editing?.courseId;
    if (_custom && widget.editing == null) _loadCourses();
  }

  @override
  void dispose() {
    _title.dispose();
    _note.dispose();
    super.dispose();
  }

  static bool _same(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  Future<void> _loadCourses() async {
    setState(() => _coursesError = null);
    try {
      final c = await widget.api.getStudentCourses();
      if (mounted) setState(() => _courses = c);
    } catch (e) {
      if (mounted) setState(() => _coursesError = e);
    }
  }

  Future<void> _save({bool allowAnotherDay = false}) async {
    if (_custom && _title.text.trim().isEmpty) {
      setState(() => _error = 'Hãy nhập nội dung cần học.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    final note = _note.text.trim();
    try {
      final PlanItem saved;
      final editing = widget.editing;
      if (editing != null) {
        saved = await widget.api.updatePlanItem(
          editing.id,
          date: _day,
          minutes: _minutes,
          title: editing.personal ? _title.text.trim() : null,
          note: note,
        );
      } else if (widget.task != null) {
        saved = await widget.api.addPlanItem(
          date: _day,
          minutes: _minutes,
          sourceType: planSourceType(widget.task!)!,
          sourceId: widget.task!.sourceId,
          note: note.isEmpty ? null : note,
          allowAnotherDay: allowAnotherDay,
        );
      } else {
        saved = await widget.api.addPlanItem(
          date: _day,
          minutes: _minutes,
          sourceType: 'custom',
          title: _title.text.trim(),
          courseId: _courseId,
          note: note.isEmpty ? null : note,
        );
      }
      if (mounted) Navigator.pop(context, saved);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      if (e.code == 'PLAN_ALREADY_PLANNED' && !allowAnotherDay) {
        final days = (e.details['days'] as List? ?? const [])
            .map((d) => DateTime.tryParse('$d'))
            .whereType<DateTime>()
            .map((d) => planDayLabel(d, widget.today))
            .join(', ');
        final again = await showDialog<bool>(
          context: context,
          builder: (c) => AlertDialog(
            title: const Text('Việc này đã có trong kế hoạch'),
            content: Text(
              'Đã lên kế hoạch: $days. Thêm một buổi nữa vào '
              '${planDayLabel(_day, widget.today)}?',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(c, false),
                child: const Text('Không thêm'),
              ),
              FilledButton(
                key: const Key('plan-add-another'),
                onPressed: () => Navigator.pop(c, true),
                child: const Text('Thêm buổi nữa'),
              ),
            ],
          ),
        );
        if (again == true && mounted) await _save(allowAnotherDay: true);
        return;
      }
      setState(() => _error = e.message);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = apiErrorMessage(e);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final task = widget.task;
    final editing = widget.editing;
    final due = task?.deadline ?? editing?.lms?.due;
    // 23/11: việc đã quá hạn → mọi ngày đều "sau hạn"; nói đúng tình trạng thay vì cảnh báo từng ngày.
    // 24/11: hạn trước ngày mở lớp (hạn cũ chưa cập nhật) → không cảnh báo "quá hạn".
    final dueUnclear = task?.isDueUnclear ?? editing?.lms?.dueUnclear ?? false;
    final overdue = !dueUnclear && due != null && due.isBefore(widget.today);
    final afterDue =
        due != null &&
        !dueUnclear &&
        !overdue &&
        DateTime(
          _day.year,
          _day.month,
          _day.day,
        ).isAfter(DateTime(due.year, due.month, due.day));
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      editing != null
                          ? 'Sửa việc trong kế hoạch'
                          : task != null
                          ? 'Thêm vào kế hoạch'
                          : 'Thêm việc học của bạn',
                      style: theme.textTheme.titleLarge,
                    ),
                    const SizedBox(height: 12),
                    if (_custom)
                      TextField(
                        key: const Key('plan-title'),
                        controller: _title,
                        maxLength: 255,
                        textCapitalization: TextCapitalization.sentences,
                        decoration: const InputDecoration(
                          labelText: 'Học gì?',
                          hintText: 'Ví dụ: Ôn chương 3, làm lại bài tập mẫu',
                          border: OutlineInputBorder(),
                        ),
                      )
                    else
                      Text(
                        task?.title ?? editing!.title,
                        key: const Key('plan-task-title'),
                        style: theme.textTheme.titleMedium,
                      ),
                    if (task?.courseName != null)
                      Text(task!.courseName!, style: theme.textTheme.bodySmall),
                    if (due != null)
                      Text(
                        'Hạn trên LMS: ${formatDeadline(due)}',
                        style: theme.textTheme.bodySmall,
                      ),
                    if (_custom && editing == null) ...[
                      const SizedBox(height: 8),
                      if (_courses == null && _coursesError != null)
                        Row(
                          children: [
                            const Expanded(
                              child: Text(
                                'Chưa tải được học phần (không bắt buộc).',
                              ),
                            ),
                            TextButton(
                              onPressed: _loadCourses,
                              child: const Text('Thử lại'),
                            ),
                          ],
                        )
                      else if (_courses == null)
                        const LinearProgressIndicator(
                          semanticsLabel: 'Đang tải học phần',
                        )
                      else if (_courses!.isNotEmpty)
                        DropdownButtonFormField<int?>(
                          key: const Key('plan-course'),
                          initialValue: _courseId,
                          isExpanded: true,
                          decoration: const InputDecoration(
                            labelText: 'Học phần (không bắt buộc)',
                            border: OutlineInputBorder(),
                          ),
                          items: [
                            const DropdownMenuItem<int?>(
                              value: null,
                              child: Text('Không gắn học phần'),
                            ),
                            for (final c in _courses!)
                              DropdownMenuItem<int?>(
                                value: c.courseId,
                                child: Text(
                                  c.courseName,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                          ],
                          onChanged: (v) => setState(() => _courseId = v),
                        ),
                    ],
                    const SizedBox(height: 16),
                    Text('Ngày học', style: theme.textTheme.titleSmall),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final d in _days)
                          ChoiceChip(
                            key: Key('plan-day-${d.day}'),
                            label: Text(planDayLabel(d, widget.today)),
                            selected: _same(d, _day),
                            onSelected: (_) => setState(() => _day = d),
                          ),
                      ],
                    ),
                    if (overdue || afterDue)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Row(
                          children: [
                            Icon(
                              Icons.warning_amber_rounded,
                              size: 18,
                              color: theme.colorScheme.error,
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                overdue
                                    ? 'Việc này đã quá hạn trên LMS. Vẫn có thể xếp lịch để hoàn thành.'
                                    : 'Ngày này sau hạn nộp trên LMS.',
                              ),
                            ),
                          ],
                        ),
                      ),
                    const SizedBox(height: 16),
                    Text('Thời lượng', style: theme.textTheme.titleSmall),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final m in {
                          ...planMinuteOptions,
                          _minutes,
                        }.toList()..sort())
                          ChoiceChip(
                            key: Key('plan-min-$m'),
                            label: Text('$m phút'),
                            selected: _minutes == m,
                            onSelected: (_) => setState(() => _minutes = m),
                          ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    TextField(
                      key: const Key('plan-note'),
                      controller: _note,
                      maxLength: 500,
                      maxLines: 2,
                      decoration: const InputDecoration(
                        labelText: 'Ghi chú (không bắt buộc)',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    if (_error != null)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Text(
                          _error!,
                          key: const Key('plan-sheet-error'),
                          style: TextStyle(color: theme.colorScheme.error),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            // Always visible, also with the keyboard open.
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: FilledButton(
                key: const Key('plan-sheet-save'),
                onPressed: _saving ? null : () => _save(),
                child: Text(
                  _saving
                      ? 'Đang lưu…'
                      : editing != null
                      ? 'Lưu thay đổi'
                      : 'Thêm vào kế hoạch',
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
