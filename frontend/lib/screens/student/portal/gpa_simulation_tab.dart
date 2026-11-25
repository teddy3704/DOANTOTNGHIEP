import 'package:flutter/material.dart';
import '../../../core/app_features.dart';
import '../../../core/data_profile.dart';

import '../../../core/gpa_simulator.dart';
import '../../../models/portal.dart';
import '../../../services/api_service.dart';
import '../../../widgets/learning_widgets.dart';
import '../../../widgets/portal_widgets.dart';

/// V3-P3: cumulative GPA projection and graduation-band targets, bridging N1 forecasts.
class GpaSimulationTab extends StatelessWidget {
  final ApiService api;

  /// Nằm trong tab GPA dự kiến, dưới phần Học kỳ (cùng một danh sách cuộn).
  final bool embedded;
  final Listenable? reload;
  const GpaSimulationTab({
    super.key,
    required this.api,
    this.embedded = false,
    this.reload,
  });

  @override
  Widget build(BuildContext context) => PortalView<GpaSimulation>(
    embedded: embedded,
    reload: reload,
    load: (refresh) => api.getGpaSimulation(refresh: refresh),
    builder: (context, s, refresh) => embedded
        ? GpaSimulationView(sim: s, embedded: true)
        : RefreshIndicator(
            onRefresh: refresh,
            child: GpaSimulationView(sim: s),
          ),
  );
}

class GpaSimulationView extends StatefulWidget {
  final GpaSimulation sim;
  final bool embedded;
  const GpaSimulationView({
    super.key,
    required this.sim,
    this.embedded = false,
  });

  @override
  State<GpaSimulationView> createState() => _GpaSimulationViewState();
}

/// Stable identity of a simulated course: code (or name) plus retake flag, with an occurrence suffix for
/// duplicates. Choices are keyed by it, never by list position, so refresh/reorder/removal cannot move a
/// chosen grade to another course.
List<String> simCourseKeys(List<SimCourse> courses) {
  final seen = <String, int>{};
  return [
    for (final c in courses)
      () {
        final base =
            '${(c.code?.trim().isNotEmpty ?? false) ? c.code!.trim() : 'name:${c.name.trim()}'}'
            '${c.improvement ? '|retake' : ''}';
        final n = seen[base] = (seen[base] ?? 0) + 1;
        return n == 1 ? base : '$base#$n';
      }(),
  ];
}

class _GpaSimulationViewState extends State<GpaSimulationView> {
  late GpaSimulator _engine;
  late List<String> _keys;

  /// course key → chosen letter. Untouched courses follow the latest LMS forecast.
  final Map<String, String> _chosenByKey = {};

  /// Courses the student changed (including cleared); kept across refreshes.
  final Set<String> _touched = {};

  /// Course of each key in the current data (to explain what changed after a refresh).
  Map<String, SimCourse> _courseByKey = {};

  /// What a refresh did to the student's own assumptions (removed course, changed credits,
  /// grade no longer on the scale). Shown until dismissed; never silent.
  final List<String> _notices = [];

  @override
  void initState() {
    super.initState();
    _sync();
  }

  @override
  void didUpdateWidget(covariant GpaSimulationView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.sim, widget.sim)) _sync();
  }

  void _sync() {
    final s = widget.sim;
    _engine = GpaSimulator.of(s);
    _keys = simCourseKeys(s.courses);
    final previous = Map.of(_chosenByKey);
    final oldCourses = _courseByKey;
    _courseByKey = {
      for (var i = 0; i < s.courses.length; i++) _keys[i]: s.courses[i],
    };
    final letters = {for (final g in s.conversion) g.letter};
    _chosenByKey.clear();
    for (var i = 0; i < s.courses.length; i++) {
      final key = _keys[i];
      final course = s.courses[i];
      var value = _touched.contains(key)
          ? previous[key]
          : course.forecastLetter;
      final old = oldCourses[key];
      if (_touched.contains(key) && value != null) {
        if (letters.isNotEmpty && !letters.contains(value)) {
          _notices.add(
            '${course.name}: điểm $value không còn trong thang quy đổi, đã bỏ giả định.',
          );
          value = null;
        } else if (old != null && old.credits != course.credits) {
          _notices.add(
            '${course.name}: số tín chỉ đổi từ ${old.credits} thành ${course.credits}; '
            'giữ điểm $value đã chọn và tính lại.',
          );
        }
      }
      if (value != null) _chosenByKey[key] = value;
    }
    for (final key in _touched.difference(_courseByKey.keys.toSet())) {
      final chosen = previous[key];
      if (chosen == null) continue;
      _notices.add(
        '${oldCourses[key]?.name ?? 'Một học phần'}: không còn trong danh sách học phần, '
        'đã bỏ giả định $chosen.',
      );
    }
    _touched.retainAll(_keys);
  }

  /// Index view of the choices for the current list (computed, never stored).
  Map<int, String> get _chosen => {
    for (var i = 0; i < _keys.length; i++)
      if (_chosenByKey[_keys[i]] != null) i: _chosenByKey[_keys[i]]!,
  };

  String _sentence(SimulationResult r) {
    final s = widget.sim;
    final lms = s.courses
        .asMap()
        .entries
        .where(
          (e) =>
              e.value.forecastLetter != null &&
              _chosen[e.key] == e.value.forecastLetter,
        )
        .length;
    final target = r.targets.firstWhere(
      (t) => t.status == TargetStatus.feasible,
      orElse: () => r.targets.isEmpty
          ? const TargetResult(GradeBand('', 0), null, TargetStatus.notFeasible)
          : r.targets.last,
    );
    final buffer = StringBuffer();
    if (_chosen.isEmpty) {
      buffer.write('GPA tích lũy hiện tại ${vn(s.gpa4)}');
    } else if (lms == _chosen.length) {
      buffer.write(
        'Nếu giữ phong độ hiện tại ở $lms học phần đang học trên LMS, GPA tích lũy dự kiến ${vn(r.projectedGpa)}',
      );
    } else {
      buffer.write(
        'Với điểm đã chọn, GPA tích lũy dự kiến ${vn(r.projectedGpa)}',
      );
    }
    if (target.band.name.isNotEmpty &&
        target.needed != null &&
        r.remainingCredits > 0) {
      buffer.write(
        '; để đạt ${target.band.name} cần trung bình ${vn(target.needed)} ở ${r.remainingCredits} ${DataProfile.isReal ? 'tín chỉ đang học' : 'tín chỉ còn lại'}',
      );
    }
    buffer.write('.');
    return buffer.toString();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.sim;
    final chosen = _chosen;
    final r = _engine.simulate(
      [
        for (final e in chosen.entries)
          if (!s.courses[e.key].improvement)
            (s.courses[e.key].credits, e.value),
      ],
      improvements: [
        for (final e in chosen.entries)
          if (s.courses[e.key].improvement)
            (
              s.courses[e.key].credits,
              e.value,
              s.courses[e.key].previousScore4 ?? 0,
            ),
      ],
    );
    final t = Theme.of(context).textTheme;
    final children = <Widget>[
      if (_notices.isNotEmpty)
        Card(
          key: const Key('gpa-assumption-notices'),
          color: Theme.of(context).colorScheme.tertiaryContainer,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 8, 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Dữ liệu vừa cập nhật làm thay đổi giả định của bạn',
                  style: t.titleSmall,
                ),
                for (final n in _notices)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text('• $n'),
                  ),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    key: const Key('gpa-notices-ok'),
                    onPressed: () => setState(_notices.clear),
                    child: const Text('Đã hiểu'),
                  ),
                ),
              ],
            ),
          ),
        ),
      Card(
        color: Theme.of(context).colorScheme.primaryContainer,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 24,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  PortalStat('GPA hiện tại', '${vn(s.gpa4)} / 4'),
                  PortalStat('GPA dự kiến', '${vn(r.projectedGpa)} / 4'),
                  if (s.gpa4 != null && r.projectedGpa != null)
                    PortalStat(
                      'Thay đổi',
                      '${r.projectedGpa! - s.gpa4! >= 0 ? '+' : '−'}${vn((r.projectedGpa! - s.gpa4!).abs())}',
                    ),
                  // 14/11 (emulator review): a bare "Trung bình" chip read like a button; say what it is.
                  if (r.band != null)
                    Text(
                      'Xếp loại dự kiến: ${r.band!}',
                      key: const Key('gpa-projected-band'),
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                _sentence(r),
                key: const Key('gpa-sentence'),
                style: t.bodyLarge,
              ),
            ],
          ),
        ),
      ),
      DataUntilText(s.dataUntil),
      const SectionHeader('Mục tiêu xếp loại'),
      Card(
        child: Column(
          children: [for (final target in r.targets) _TargetRow(target)],
        ),
      ),
      SectionHeader(
        'Nếu tôi được… (${s.courses.length} học phần)',
        action: _chosen.isEmpty ? null : 'Xóa giả định',
        onAction: _chosen.isEmpty
            ? null
            : () => setState(() {
                _touched.addAll(_keys);
                _chosenByKey.clear();
              }),
      ),
      if (s.courses.isEmpty) const EmptyState('Không còn học phần nào'),
      for (var i = 0; i < s.courses.length; i++)
        _CoursePicker(
          course: s.courses[i],
          letters: [for (final g in s.conversion) g.letter],
          value: _chosenByKey[_keys[i]],
          onChanged: (v) => setState(() {
            _touched.add(_keys[i]);
            if (v == null) {
              _chosenByKey.remove(_keys[i]);
            } else {
              _chosenByKey[_keys[i]] = v;
            }
          }),
        ),
      _method(s, r),
    ];
    return widget.embedded
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: children,
          )
        : ListView(padding: const EdgeInsets.all(16), children: children);
  }

  /// TINH-GON 3.2: từng bước của GPA dự kiến với chính số đang chọn.
  Widget _method(GpaSimulation s, SimulationResult r) {
    final gpa = s.gpa4;
    final lines = <String>[];
    if (gpa != null && s.credits > 0) {
      final points = gpa * s.credits;
      lines.add(
        '1. Hiện tại: GPA ${vn(gpa)} × ${s.credits} tín chỉ tích lũy = ${vn(points)} điểm tín chỉ.',
      );
      var sum = points;
      var credits = s.credits;
      var step = 2;
      for (final e in _chosen.entries) {
        final c = s.courses[e.key];
        final s4 = _engine.score4(e.value);
        if (s4 == null) continue;
        if (c.improvement) {
          final old = c.previousScore4 ?? 0;
          if (s4 > old) {
            sum += c.credits * (s4 - old);
            lines.add(
              '$step. ${c.name} (học cải thiện, ${c.credits} tín chỉ): điểm ${e.value} = ${vn(s4)} cao hơn điểm cũ ${vn(old)} nên thay điểm cũ, cộng ${c.credits} × (${vn(s4)} − ${vn(old)}) = ${vn(c.credits * (s4 - old))}, không cộng thêm tín chỉ.',
            );
          } else {
            lines.add(
              '$step. ${c.name} (học cải thiện): điểm ${e.value} không cao hơn điểm cũ ${vn(old)} nên giữ điểm cũ.',
            );
          }
        } else if (c.credits > 0 && s4 > 0) {
          sum += c.credits * s4;
          credits += c.credits;
          lines.add(
            '$step. ${c.name}: ${c.credits} tín chỉ × ${vn(s4)} (${e.value}) = ${vn(c.credits * s4)}.',
          );
        } else if (c.credits > 0) {
          lines.add(
            '$step. ${c.name}: điểm ${e.value} không đạt nên không vào GPA tích lũy (như Portal).',
          );
        }
        step++;
      }
      lines.add(
        '$step. GPA dự kiến = ${vn(sum)} ÷ $credits tín chỉ = ${vn(r.projectedGpa)}.',
      );
    } else {
      lines.add('Chưa có GPA tích lũy để tính.');
    }
    lines.add(
      'Học phần không tính GPA (giáo dục thể chất, quốc phòng) không vào cả tử số lẫn mẫu số. '
      'Học nhiều lần thì lấy lần có điểm cao nhất.',
    );
    return Card(
      key: const Key('gpa-method'),
      child: ExpansionTile(
        title: const Text('Cách tính GPA dự kiến'),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        expandedCrossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final l in lines)
            Padding(padding: const EdgeInsets.only(bottom: 6), child: Text(l)),
        ],
      ),
    );
  }
}

class _TargetRow extends StatelessWidget {
  final TargetResult t;
  const _TargetRow(this.t);

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final (label, color, icon) = switch (t.status) {
      TargetStatus.achieved => (
        'Đã chắc',
        Colors.green.shade700,
        Icons.verified,
      ),
      TargetStatus.feasible => ('Khả thi', scheme.primary, Icons.trending_up),
      TargetStatus.notFeasible => (
        'Không còn khả thi',
        scheme.outline,
        Icons.block,
      ),
    };
    return ListTile(
      leading: Icon(icon, color: color),
      title: Text('${t.band.name} (≥ ${vn(t.band.min, 1)})'),
      subtitle: Text(label, style: TextStyle(color: color)),
      // 14/11: a target that is no longer feasible shows no number (it was "cần 13,32", above the 4-point scale).
      trailing: t.needed == null || t.status != TargetStatus.feasible
          ? null
          : Text(
              'cần ${vn(t.needed)} / 4',
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
    );
  }
}

class _CoursePicker extends StatelessWidget {
  final SimCourse course;
  final List<String> letters;
  final String? value;
  final ValueChanged<String?> onChanged;

  const _CoursePicker({
    required this.course,
    required this.letters,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final lms = course.lmsCourseName != null;
    final details = [
      course.improvement
          ? 'Học cải thiện ${course.credits} tín chỉ (thay điểm cũ ${vn(course.previousScore4)} / 4 nếu cao hơn)'
          : '${course.credits} tín chỉ',
      if (lms) 'LMS: ${course.lmsCourseName}',
      if (course.forecastPercent != null)
        'điểm hiện có ${vn(course.forecastPercent, 1)}%',
      if (!lms && course.status == ProgramStatus.inProgress) 'Đang học',
    ].join(' · ');
    // GỌN 5: bản gọn chọn điểm bằng nút (một lần bấm), bản đầy đủ giữ danh sách thả xuống.
    if (AppFeatures.compact) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(course.name, style: Theme.of(context).textTheme.titleSmall),
              Text(details, style: Theme.of(context).textTheme.bodySmall),
              const SizedBox(height: 6),
              Wrap(
                key: Key('pick-${course.code}'),
                spacing: 6,
                runSpacing: 4,
                children: [
                  for (final l in letters)
                    ChoiceChip(
                      key: Key('pick-${course.code}-$l'),
                      label: Text(l),
                      selected: value == l,
                      onSelected: (on) => onChanged(on ? l : null),
                    ),
                ],
              ),
            ],
          ),
        ),
      );
    }
    return Card(
      child: ListTile(
        leading: Icon(
          lms ? Icons.school : Icons.menu_book_outlined,
          color: lms ? Theme.of(context).colorScheme.primary : null,
        ),
        title: Text(course.name),
        subtitle: Text(details),
        trailing: DropdownButton<String?>(
          key: Key('pick-${course.code}'),
          value: value,
          hint: const Text('—'),
          underline: const SizedBox.shrink(),
          items: [
            const DropdownMenuItem<String?>(value: null, child: Text('—')),
            for (final l in letters) DropdownMenuItem(value: l, child: Text(l)),
          ],
          onChanged: onChanged,
        ),
      ),
    );
  }
}
