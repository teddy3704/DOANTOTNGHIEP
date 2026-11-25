import 'package:flutter/material.dart';

import '../../core/display_text.dart';
import '../../models/class_comparison.dart';
import '../../models/teaching.dart';
import '../../services/api_exception.dart';
import '../../services/api_service.dart';
import '../../widgets/learning_widgets.dart';

/// 23/11 (E): "So sánh tiến độ các lớp" — the classes of one scope (term, subject) as a phone list,
/// not a wide table. Classes are only ranked against classes with the same data coverage:
/// đủ dữ liệu (≥ minCoverage % of students have a figure) · ít dữ liệu · chưa có dữ liệu (no number).
class ClassComparisonScreen extends StatefulWidget {
  final ApiService api;

  /// Opens a class (the class workspace of "Lớp tôi dạy").
  final void Function(TeachingClass c)? onOpenClass;
  const ClassComparisonScreen({super.key, required this.api, this.onOpenClass});

  @override
  State<ClassComparisonScreen> createState() => _ClassComparisonScreenState();
}

class _ClassComparisonScreenState extends State<ClassComparisonScreen> {
  ClassComparison? _data;
  Object? _error;
  bool _loading = true;
  String? _term;
  String? _subject;
  int _seq = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final seq = ++_seq;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      var d = await widget.api.getClassComparison(
        term: _term,
        subject: _subject,
      );
      // First open: the newest term (the list is newest first), not every term mixed together.
      if (_term == null && d.terms.isNotEmpty) {
        _term = d.terms.first.key;
        d = await widget.api.getClassComparison(term: _term, subject: _subject);
      }
      if (!mounted || seq != _seq) return;
      setState(() {
        _data = d;
        _loading = false;
      });
    } catch (e) {
      if (!mounted || seq != _seq) return;
      setState(() {
        _error = e;
        _loading = false;
      });
    }
  }

  String _date(DateTime d) => '${d.day}/${d.month}/${d.year}';

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('So sánh tiến độ các lớp')),
    body: RefreshIndicator(onRefresh: _load, child: _body(context)),
  );

  Widget _body(BuildContext context) {
    final theme = Theme.of(context);
    final d = _data;
    if (d == null) {
      if (_loading) return const Center(child: CircularProgressIndicator());
      return ListView(
        children: [
          EmptyState(
            _error == null ? 'Chưa tải được dữ liệu' : apiErrorMessage(_error!),
            icon: Icons.cloud_off,
          ),
          Center(
            child: OutlinedButton.icon(
              key: const Key('compare-retry'),
              onPressed: _load,
              icon: const Icon(Icons.refresh),
              label: const Text('Thử lại'),
            ),
          ),
        ],
      );
    }
    // 25/11: chỉ xếp hạng trong MỘT môn có mã. "Chưa có mã môn" gom nhiều môn khác nhau (thấy trên emulator:
    // Đồ án tốt nghiệp, Bảo trì máy tính… bị xếp chung) nên không xếp hạng.
    const noCode = '_nocode';
    final ranked = _subject != null && _subject != 'all' && _subject != noCode;
    return ListView(
      key: const PageStorageKey('class-comparison'),
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 24),
      children: [
        // 25/11: hai ô xếp dọc — đặt cạnh nhau trên điện thoại bị cắt mất tên học kỳ/môn và số lớp.
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              width: double.infinity,
              child: DropdownButtonFormField<String>(
                key: const Key('compare-term'),
                initialValue: _term ?? 'all',
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Học kỳ',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
                items: [
                  const DropdownMenuItem(
                    value: 'all',
                    child: Text('Tất cả học kỳ'),
                  ),
                  for (final t in d.terms)
                    DropdownMenuItem(
                      value: t.key,
                      child: Text(
                        '${t.label} (${t.classes})',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                onChanged: (v) {
                  _term = v;
                  _subject = null;
                  _load();
                },
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: DropdownButtonFormField<String>(
                key: ValueKey('compare-subject-$_term'),
                initialValue: _subject ?? 'all',
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Môn',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
                items: [
                  const DropdownMenuItem(
                    value: 'all',
                    child: Text('Tất cả môn'),
                  ),
                  for (final s in d.subjects)
                    DropdownMenuItem(
                      value: s.key,
                      child: Text(
                        '${s.label} (${s.classes})',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                onChanged: (v) {
                  _subject = v;
                  _load();
                },
              ),
            ),
          ],
        ),
        if (_loading) const LinearProgressIndicator(),
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 8, 4, 0),
          child: Text(
            [
              '${d.total} lớp',
              if (d.dataAsOf != null)
                'dữ liệu LMS (bản xuất) đến ${_date(d.dataAsOf!)}',
            ].join(' · '),
            key: const Key('compare-meta'),
            style: theme.textTheme.bodySmall,
          ),
        ),
        Card(
          margin: const EdgeInsets.symmetric(vertical: 8),
          child: ExpansionTile(
            key: const PageStorageKey('compare-basis'),
            title: const Text('Cách tính'),
            childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            expandedCrossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(d.basis),
              const SizedBox(height: 6),
              Text(
                'Chỉ xếp hạng các lớp có từ ${d.minCoverage}% sinh viên có số liệu; '
                'lớp ít hơn được xếp riêng.',
              ),
            ],
          ),
        ),
        if (d.total == 0)
          const EmptyState('Không có lớp nào trong phạm vi này'),
        if (d.comparable.isNotEmpty) ...[
          // 23/11: chỉ xếp hạng trong cùng một môn (khác môn thì số hoạt động, cách chấm khác nhau).
          SectionHeader(
            ranked
                ? 'Đủ dữ liệu để so sánh (${d.comparable.length})'
                : _subject == noCode
                ? 'Đủ dữ liệu (${d.comparable.length}) · lớp chưa có mã môn, không xếp hạng'
                : 'Đủ dữ liệu (${d.comparable.length}) · chọn một môn để xếp hạng',
          ),
          for (var i = 0; i < d.comparable.length; i++)
            _row(context, d.comparable[i], rank: ranked ? i + 1 : null),
        ],
        if (d.lowCoverage.isNotEmpty) ...[
          SectionHeader(
            'Ít dữ liệu, dưới ${d.minCoverage}% SV (${d.lowCoverage.length})',
          ),
          for (final r in d.lowCoverage) _row(context, r),
        ],
        if (d.noData.isNotEmpty)
          Card(
            margin: const EdgeInsets.only(top: 12),
            child: ExpansionTile(
              key: const PageStorageKey('compare-nodata'),
              title: Text('Chưa có dữ liệu tiến độ (${d.noData.length})'),
              children: [
                for (final r in d.noData)
                  ListTile(
                    dense: true,
                    title: Text(
                      r.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    subtitle: Text('${r.reasonLabel} · ${r.roster} SV'),
                    onTap: widget.onOpenClass == null
                        ? null
                        : () => widget.onOpenClass!(_cls(r)),
                  ),
              ],
            ),
          ),
      ],
    );
  }

  TeachingClass _cls(ClassProgressRow r) => TeachingClass(
    courseId: r.courseId,
    name: r.name,
    code: r.code,
    termLabel: r.termLabel,
    termEstimated: r.termEstimated,
    dataScope: r.dataScope,
    studentCount: r.roster,
  );

  Widget _row(BuildContext context, ClassProgressRow r, {int? rank}) {
    final theme = Theme.of(context);
    final avg = r.averageProgress ?? 0;
    return Card(
      key: Key('compare-row-${r.courseId}'),
      margin: const EdgeInsets.symmetric(vertical: 4),
      child: InkWell(
        onTap: widget.onOpenClass == null
            ? null
            : () => widget.onOpenClass!(_cls(r)),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (rank != null)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: Text('$rank.', style: theme.textTheme.titleSmall),
                    ),
                  Expanded(
                    child: Tooltip(
                      message: r.name,
                      child: Text(
                        r.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleSmall,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    formatPercentageVi(r.averageProgress),
                    key: Key('compare-avg-${r.courseId}'),
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              // The percentage is read from the text above; the bar is decoration.
              ExcludeSemantics(
                child: LinearProgressIndicator(
                  value: (avg / 100).clamp(0.0, 1.0),
                  minHeight: 6,
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                '${r.withProgress}/${r.roster} SV có số liệu · '
                '${r.trackedActivities} hoạt động có chấm điểm',
                key: Key('compare-denominator-${r.courseId}'),
                style: theme.textTheme.bodySmall,
              ),
              Text(
                'Xong tất cả: ${r.allDone} SV · từ 50% trở lên: ${r.atLeastHalf} · '
                'dưới 50%: ${r.belowHalf}'
                '${r.termEstimated ? ' · học kỳ ước theo ngày bắt đầu' : ''}',
                style: theme.textTheme.bodySmall,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
