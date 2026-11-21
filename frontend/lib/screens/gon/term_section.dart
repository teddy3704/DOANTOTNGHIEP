import 'package:flutter/material.dart';

import '../../core/display_text.dart';
import '../../models/learning_health.dart';
import '../../models/student_terms.dart';
import '../../services/api_service.dart';
import '../../widgets/async_tab.dart';
import '../../widgets/learning_health_widgets.dart';
import '../../widgets/learning_widgets.dart';

/// HỌC KỲ: chọn học kỳ (mặc định học kỳ hiện tại), một dòng tổng, mỗi học phần một dòng có trạng thái và nhãn nguồn.
/// Học phần có lớp trên LMS chạm vào thì mở Điểm cần đạt của khóa đó.
class TermSection extends StatefulWidget {
  final ApiService api;
  final void Function(int lmsCourseId)? onOpenCourse;

  /// Each notification reloads the terms (parent pull-to-refresh).
  final Listenable? reload;
  const TermSection({
    super.key,
    required this.api,
    this.onOpenCourse,
    this.reload,
  });

  @override
  State<TermSection> createState() => _TermSectionState();
}

class _TermSectionState extends State<TermSection> {
  late Future<StudentTerms> _future = widget.api.getStudentTerms();
  String? _selected;

  @override
  void initState() {
    super.initState();
    widget.reload?.addListener(_reload);
  }

  @override
  void dispose() {
    widget.reload?.removeListener(_reload);
    super.dispose();
  }

  // ..ignore(): a fast failure before FutureBuilder listens is still shown by it, not reported as unhandled.
  void _reload() => setState(() {
    _future = widget.api.getStudentTerms()..ignore();
  });

  @override
  Widget build(BuildContext context) => FutureBuilder<StudentTerms>(
    future: _future,
    builder: (context, snap) {
      if (snap.connectionState != ConnectionState.done) {
        return const Padding(
          padding: EdgeInsets.all(16),
          child: Center(
            child: CircularProgressIndicator(key: Key('terms-loading')),
          ),
        );
      }
      if (snap.hasError) {
        return CourseLoadError(onRetry: _reload);
      }
      final data = snap.data!;
      if (data.terms.isEmpty) {
        return const EmptyState(
          'Chưa có học phần nào',
          subtitle:
              'Học phần sẽ hiện khi có bảng điểm Portal hoặc khi bạn được ghi danh vào lớp trên LMS.',
        );
      }
      final term = data.terms.firstWhere(
        (t) => t.key == _selected,
        orElse: () => data.defaultTerm!,
      );
      return _content(context, data, term);
    },
  );

  Widget _content(BuildContext context, StudentTerms data, StudyTerm term) {
    final theme = Theme.of(context);
    final s = term.summary;
    return Column(
      key: const Key('term-section'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!data.complete && data.note != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              data.note!,
              key: const Key('terms-incomplete'),
              style: theme.textTheme.bodySmall,
            ),
          ),
        SingleChildScrollView(
          key: const Key('term-chips'),
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final t in data.terms)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    key: Key('term-${t.key}'),
                    label: Text(t.current ? '${t.label} (hiện tại)' : t.label),
                    selected: t.key == term.key,
                    onSelected: (_) => setState(() => _selected = t.key),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Text(
          [
            '${s.courses} học phần',
            // No credit count at all is "unknown", never "0 tín chỉ".
            if (s.credits > 0 || s.lmsOnly < s.courses) '${s.credits} tín chỉ',
            if (s.inProgress > 0) '${s.inProgress} đang học',
            if (s.gpa4 != null) 'GPA học kỳ ${_vn(s.gpa4)} / 4',
          ].join(' · '),
          key: const Key('term-summary'),
          style: theme.textTheme.titleSmall,
        ),
        if (s.lmsOnly > 0)
          Text(
            '${s.lmsOnly} lớp trên LMS chưa có số tín chỉ (không có trong bảng điểm Portal).',
            style: theme.textTheme.bodySmall,
          ),
        const SizedBox(height: 4),
        for (final c in term.courses) _row(context, c),
      ],
    );
  }

  static String _vn(double? v) =>
      v == null ? '—' : v.toStringAsFixed(2).replaceAll('.', ',');

  String _status(TermCourse c) => switch (c.status) {
    TermCourseStatus.inProgress => 'Đang học',
    TermCourseStatus.lmsOnly => 'Có lớp trên LMS',
    TermCourseStatus.lmsNoGrades => 'Lớp của khoa khác',
    TermCourseStatus.failed =>
      'Không đạt${c.letter != null ? ' (${c.letter})' : ''}',
    TermCourseStatus.notGpa =>
      'Không tính GPA${c.score10 != null ? ' · ${_vn(c.score10)} / 10' : ''}',
    TermCourseStatus.scored =>
      '${_vn(c.score10)} / 10 · ${c.letter ?? ''} · ${_vn(c.score4)} / 4',
  };

  static const noGradesLabel = 'Có lớp trên LMS, chưa có điểm trong dữ liệu';

  String _source(TermCourse c) => c.lmsNoGrades
      ? noGradesLabel
      : switch (c.source) {
          TermSource.both => 'Có lớp trên LMS',
          TermSource.portalOnly => 'Chỉ có trên Portal',
          TermSource.lmsOnly =>
            c.notInPortal
                ? 'Chưa có trong bảng điểm Portal'
                : 'Chỉ có trên LMS',
        };

  Widget _row(BuildContext context, TermCourse c) {
    final theme = Theme.of(context);
    final warn = c.level == HealthLevel.red || c.level == HealthLevel.yellow;
    final (bg, _) = healthColors(context, c.level);
    final open = c.hasLms && widget.onOpenCourse != null;
    return Card(
      key: Key('term-course-${c.code ?? c.lmsCourseId ?? c.name}'),
      margin: const EdgeInsets.symmetric(vertical: 3),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: open ? () => widget.onOpenCourse!(c.lmsCourseId!) : null,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
          child: Row(
            children: [
              if (warn)
                Padding(
                  padding: const EdgeInsets.only(right: 10),
                  child: CircleAvatar(radius: 6, backgroundColor: bg),
                ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      [
                        if (c.code != null) c.code!,
                        DemoDisplayNames.course(c.name),
                      ].join(' · '),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleSmall,
                    ),
                    Text(
                      [
                        if (c.credits != null) '${c.credits} tín chỉ',
                        _status(c),
                      ].join(' · '),
                      style: theme.textTheme.bodySmall,
                    ),
                    Text(
                      _source(c),
                      key: Key(
                        'term-source-${c.code ?? c.lmsCourseId ?? c.name}',
                      ),
                      style: theme.textTheme.labelSmall,
                    ),
                    if (c.termFromStartDate)
                      Text(
                        'Học kỳ suy từ ngày bắt đầu',
                        key: Key(
                          'term-guessed-${c.code ?? c.lmsCourseId ?? c.name}',
                        ),
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                          fontStyle: FontStyle.italic,
                        ),
                      ),
                    if (warn && c.reason != null)
                      Text(
                        'Mức ${c.level!.label}: ${c.reason}',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall,
                      ),
                  ],
                ),
              ),
              if (open) const Icon(Icons.chevron_right),
            ],
          ),
        ),
      ),
    );
  }
}
