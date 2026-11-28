import 'dart:async';

import 'package:flutter/material.dart';
import '../../widgets/lms_activity_widgets.dart';

import '../../core/app_settings.dart';
import '../../core/display_text.dart';
import '../../models/teacher_course.dart';
import '../../models/teaching.dart';
import '../../services/api_exception.dart';
import '../../services/api_service.dart';
import 'class_comparison_gon.dart';
import '../../widgets/learning_widgets.dart';
import '../search_screen.dart';
import '../teacher/teacher_course_detail_screen.dart';
import '../teacher/teacher_monitoring_screens.dart';
import 'attendance_gon.dart';
import 'notification_bell.dart';
import 'teacher_gon.dart' show TeacherAccountButton;

/// 21/11 — "Lớp tôi dạy": điểm vào chính của giảng viên.
/// Nhóm thu gọn (học kỳ hoặc mã môn) → chạm mới tải lớp của nhóm (phân trang ở máy chủ) → chi tiết lớp.
/// Số tổng là của CẢ tập đã lọc (máy chủ tính), không phải các dòng đang hiện.
class ClassesTab extends StatefulWidget {
  final ApiService api;
  final UnreadCounter unread;

  /// Lớp đang chọn chung giữa Lớp tôi dạy / Cần hỗ trợ / Dự báo / Phân tích (chỉ trong phiên của giảng viên này).
  final ValueNotifier<int?>? scope;

  /// Mở một tab của shell (1 Cần hỗ trợ, 2 Dự báo, 3 Phân tích) với lớp đang xem làm phạm vi.
  final void Function(int tab)? onOpenTab;
  const ClassesTab({
    super.key,
    required this.api,
    required this.unread,
    this.scope,
    this.onOpenTab,
  });

  static const pageSize = 30;
  static const debounce = Duration(milliseconds: 350);

  @override
  State<ClassesTab> createState() => _ClassesTabState();
}

class _GroupState {
  final List<TeachingClass> items = [];
  int total = 0;
  bool loading = false;
  Object? error;
}

class _ClassesTabState extends State<ClassesTab> {
  final _search = TextEditingController();
  Timer? _debounce;
  String _query = '';
  String _groupBy = 'term';
  String? _term;
  ClassSummary? _summary;
  Object? _error;
  bool _loading = true;
  int _seq = 0;
  final Map<String, _GroupState> _open = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  /// Tải lại tổng quan; phản hồi của một lần tải cũ hơn (đổi bộ lọc nhanh) bị bỏ.
  Future<void> _load() async {
    final seq = ++_seq;
    setState(() {
      _loading = true;
      _error = null;
      _open.clear();
    });
    try {
      final s = await widget.api.getClassSummary(
        term: _term,
        query: _query,
        groupBy: _groupBy,
      );
      if (!mounted || seq != _seq) return;
      setState(() {
        _summary = s;
        _loading = false;
      });
      // Nhóm đầu (học kỳ mới nhất / môn đầu) mở sẵn khi chỉ có ít nhóm hoặc đang tìm.
      if (s.groups.isNotEmpty && (s.groups.length == 1 || _query.isNotEmpty)) {
        _toggle(s.groups.first.key);
      } else if (s.groups.isNotEmpty && _groupBy == 'term') {
        _toggle(s.groups.first.key);
      }
    } catch (e) {
      if (!mounted || seq != _seq) return;
      setState(() {
        _error = e;
        _loading = false;
      });
    }
  }

  void _onQuery(String v) {
    _debounce?.cancel();
    _debounce = Timer(ClassesTab.debounce, () {
      if (!mounted || v.trim() == _query) return;
      _query = v.trim();
      _load();
    });
  }

  void _toggle(String key) {
    if (_open.containsKey(key)) {
      setState(() => _open.remove(key));
      return;
    }
    setState(() => _open[key] = _GroupState());
    _more(key);
  }

  Future<void> _more(String key) async {
    final g = _open[key];
    if (g == null || g.loading) return;
    final seq = _seq;
    setState(() {
      g.loading = true;
      g.error = null;
    });
    try {
      final page = await widget.api.getClasses(
        term: _term,
        query: _query,
        groupBy: _groupBy,
        group: key,
        offset: g.items.length,
        limit: ClassesTab.pageSize,
      );
      if (!mounted || seq != _seq || !identical(_open[key], g)) return;
      setState(() {
        g.items.addAll(page.items);
        g.total = page.total;
        g.loading = false;
      });
    } catch (e) {
      if (!mounted || seq != _seq || !identical(_open[key], g)) return;
      setState(() {
        g.error = e;
        g.loading = false;
      });
    }
  }

  void _clear() {
    _search.clear();
    _query = '';
    _term = null;
    _load();
  }

  void _openClass(TeachingClass c) {
    final home = ModalRoute.of(context);
    widget.scope?.value = c.courseId;
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ClassDetailScreen(
          api: widget.api,
          initial: c,
          onOpenTab: widget.onOpenTab == null
              ? null
              : (tab) {
                  // Back to THIS tab's route (the shell), never further (the sign-in screen sits below it).
                  Navigator.of(context).popUntil((r) => r == home);
                  widget.onOpenTab!(tab);
                },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      leading: const TeacherAccountButton(),
      title: const Text('Lớp tôi dạy'),
      actions: [
        IconButton(
          key: const Key('teacher-compare'),
          tooltip: 'So sánh tiến độ các lớp',
          icon: const Icon(Icons.leaderboard_outlined),
          onPressed: () => Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => ClassComparisonScreen(
                api: widget.api,
                onOpenClass: _openClass,
              ),
            ),
          ),
        ),
        IconButton(
          key: const Key('teacher-search'),
          tooltip: 'Tìm kiếm',
          icon: const Icon(Icons.search),
          onPressed: () => Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => SearchScreen(api: widget.api, teacher: true),
            ),
          ),
        ),
        NotificationBell(counter: widget.unread),
      ],
    ),
    body: RefreshIndicator(onRefresh: _load, child: _body(context)),
  );

  Widget _body(BuildContext context) {
    final theme = Theme.of(context);
    final s = _summary;
    final rows = <Widget Function()>[];
    rows.add(
      () => Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
        child: TextField(
          key: const Key('classes-search'),
          controller: _search,
          textInputAction: TextInputAction.search,
          decoration: InputDecoration(
            prefixIcon: const Icon(Icons.search),
            labelText: 'Tìm lớp, mã môn',
            border: const OutlineInputBorder(),
            isDense: true,
            suffixIcon: _search.text.isEmpty
                ? null
                : IconButton(
                    tooltip: 'Xóa tìm kiếm',
                    icon: const Icon(Icons.clear),
                    onPressed: () {
                      _search.clear();
                      _onQuery('');
                      setState(() {});
                    },
                  ),
          ),
          onChanged: (v) {
            setState(() {});
            _onQuery(v);
          },
          onSubmitted: (v) {
            _debounce?.cancel();
            _query = v.trim();
            _load();
          },
        ),
      ),
    );
    rows.add(
      () => Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
        child: Row(
          children: [
            Text('Nhóm theo', style: theme.textTheme.labelLarge),
            const SizedBox(width: 12),
            Expanded(
              child: SegmentedButton<String>(
                key: const Key('classes-groupby'),
                showSelectedIcon: false,
                segments: const [
                  ButtonSegment(value: 'term', label: Text('Học kỳ')),
                  ButtonSegment(value: 'subject', label: Text('Môn')),
                ],
                selected: {_groupBy},
                onSelectionChanged: (v) {
                  _groupBy = v.first;
                  _load();
                },
              ),
            ),
          ],
        ),
      ),
    );
    if (s != null && s.terms.length > 1) {
      rows.add(
        () => SizedBox(
          height: 48,
          child: ListView(
            key: const PageStorageKey('classes-terms'),
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: ChoiceChip(
                  key: const Key('term-all'),
                  label: const Text('Tất cả học kỳ'),
                  selected: _term == null,
                  onSelected: (_) {
                    _term = null;
                    _load();
                  },
                ),
              ),
              for (final t in s.terms)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: ChoiceChip(
                    key: Key('term-${t.key}'),
                    label: Text('${t.label} (${t.classes})'),
                    selected: _term == t.key,
                    onSelected: (_) {
                      _term = _term == t.key ? null : t.key;
                      _load();
                    },
                  ),
                ),
            ],
          ),
        ),
      );
    }
    if (_loading && s == null) {
      rows.add(
        () => const Padding(
          padding: EdgeInsets.all(32),
          child: Center(
            child: CircularProgressIndicator(key: Key('classes-loading')),
          ),
        ),
      );
    } else if (_error != null) {
      rows.add(
        () =>
            _ErrorBox(error: _error!, onRetry: _load, keyName: 'classes-error'),
      );
    } else if (s != null) {
      rows.add(() => _totals(context, s));
      if (s.groups.isEmpty) {
        rows.add(
          () => EmptyState(
            s.allClasses == 0
                ? 'Chưa có lớp được phân công trong dữ liệu'
                : 'Không có lớp khớp bộ lọc',
            subtitle: s.allClasses == 0 ? null : 'Thử bỏ bớt điều kiện lọc.',
          ),
        );
      }
      for (final g in s.groups) {
        rows.add(() => _groupHeader(context, g));
        final open = _open[g.key];
        if (open != null) {
          for (final c in open.items) {
            rows.add(() => ClassRow(cls: c, onTap: () => _openClass(c)));
          }
          if (open.loading) {
            rows.add(
              () => const Padding(
                padding: EdgeInsets.all(12),
                child: Center(child: CircularProgressIndicator()),
              ),
            );
          } else if (open.error != null) {
            rows.add(
              () => _ErrorBox(
                error: open.error!,
                onRetry: () => _more(g.key),
                keyName: 'group-error-${g.key}',
              ),
            );
          } else if (open.items.length < open.total) {
            rows.add(
              () => Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 4,
                ),
                child: OutlinedButton(
                  key: Key('group-more-${g.key}'),
                  onPressed: () => _more(g.key),
                  child: Text(
                    'Xem thêm (${open.total - open.items.length} lớp)',
                  ),
                ),
              ),
            );
          }
        }
      }
      rows.add(() => const SizedBox(height: 24));
    }
    return ListView.builder(
      key: const PageStorageKey('classes-list'),
      physics: const AlwaysScrollableScrollPhysics(),
      itemCount: rows.length,
      itemBuilder: (context, i) => rows[i](),
    );
  }

  Widget _totals(BuildContext context, ClassSummary s) {
    final theme = Theme.of(context);
    final filtered = _term != null || _query.isNotEmpty;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 8, 4),
      child: Row(
        children: [
          Expanded(
            child: InkWell(
              key: const Key('classes-totals'),
              onTap: () => _explain(context, s),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Text(
                  '${s.classes} lớp · ${s.uniqueStudents} sinh viên · ${s.enrolments} lượt ghi danh',
                  style: theme.textTheme.titleSmall,
                ),
              ),
            ),
          ),
          if (filtered)
            TextButton(
              key: const Key('classes-clear'),
              onPressed: _clear,
              child: const Text('Xóa lọc'),
            ),
        ],
      ),
    );
  }

  /// Bấm số tổng: các thành phần tạo nên số đó, theo cùng bộ lọc.
  void _explain(
    BuildContext context,
    ClassSummary s,
  ) => showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    useSafeArea: true,
    isScrollControlled: true,
    builder: (sheet) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.6,
      builder: (context, controller) => ListView(
        key: const Key('classes-totals-sheet'),
        controller: controller,
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        children: [
          Text(
            'Thành phần số tổng',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          _line(
            'Lớp',
            '${s.classes} = ${s.fullData} lớp đủ dữ liệu + ${s.rosterOnly} lớp chỉ có ghi danh',
          ),
          _line('Lượt ghi danh', '${s.enrolments} = tổng sĩ số của các lớp'),
          _line(
            'Sinh viên',
            '${s.uniqueStudents} người khác nhau (một người học nhiều lớp chỉ tính một lần)',
          ),
          const Divider(),
          for (final g in s.groups)
            _line(
              g.label,
              '${g.classes} lớp · ${g.uniqueStudents} sinh viên · ${g.enrolments} lượt',
            ),
        ],
      ),
    ),
  );

  Widget _line(String a, String b) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 6),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(a, style: const TextStyle(fontWeight: FontWeight.w600)),
        Text(b),
      ],
    ),
  );

  Widget _groupHeader(BuildContext context, ClassGroup g) {
    final theme = Theme.of(context);
    final open = _open.containsKey(g.key);
    return Card(
      key: Key('group-${g.key}'),
      margin: const EdgeInsets.fromLTRB(12, 6, 12, 2),
      child: InkWell(
        onTap: () => _toggle(g.key),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      g.label,
                      style: theme.textTheme.titleSmall,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      [
                        '${g.classes} lớp',
                        '${g.uniqueStudents} sinh viên',
                        if (g.rosterOnly > 0)
                          '${g.rosterOnly} lớp chỉ có ghi danh',
                      ].join(' · '),
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              Icon(open ? Icons.expand_less : Icons.expand_more),
            ],
          ),
        ),
      ),
    );
  }
}

/// Một dòng lớp: tên, học kỳ, sĩ số, mã môn; nhãn "Chỉ có ghi danh" / "Đồng giảng".
class ClassRow extends StatelessWidget {
  final TeachingClass cls;
  final VoidCallback onTap;
  const ClassRow({super.key, required this.cls, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final c = cls;
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 2, 12, 2),
      child: Card(
        key: Key('class-${c.courseId}'),
        elevation: 0,
        color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.4),
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        DemoDisplayNames.course(c.name),
                        style: theme.textTheme.titleSmall,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      Text(
                        [
                          c.termText,
                          '${c.studentCount} SV',
                          if (c.code != null) c.code!,
                        ].join(' · '),
                        style: theme.textTheme.bodySmall,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      if (c.rosterOnly || c.coTeachers > 0)
                        Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Wrap(
                            spacing: 6,
                            runSpacing: 4,
                            children: [
                              if (c.rosterOnly) const _Tag('Chỉ có ghi danh'),
                              if (c.coTeachers > 0)
                                _Tag('Đồng giảng (${c.coTeachers + 1} GV)'),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Tag extends StatelessWidget {
  final String text;
  const _Tag(this.text);
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: cs.secondaryContainer,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        text,
        style: Theme.of(
          context,
        ).textTheme.labelSmall?.copyWith(color: cs.onSecondaryContainer),
      ),
    );
  }
}

class _ErrorBox extends StatelessWidget {
  final Object error;
  final VoidCallback onRetry;
  final String keyName;
  const _ErrorBox({
    required this.error,
    required this.onRetry,
    required this.keyName,
  });
  @override
  Widget build(BuildContext context) => Padding(
    key: Key(keyName),
    padding: const EdgeInsets.all(16),
    child: Column(
      children: [
        Text(apiErrorMessage(error), textAlign: TextAlign.center),
        const SizedBox(height: 8),
        OutlinedButton(onPressed: onRetry, child: const Text('Thử lại')),
      ],
    ),
  );
}

// ------------------------------------------------------------------ chi tiết lớp

/// Chi tiết một lớp học phần: tổng quan ngắn và các mục (sinh viên, điểm danh, bài tập, phân tích) dạng danh sách
/// (không nhét vào một thanh tab chật trên điện thoại).
class ClassDetailScreen extends StatefulWidget {
  final ApiService api;
  final TeachingClass initial;

  /// Opens a shell tab scoped to this class (null outside the compact shell).
  final void Function(int tab)? onOpenTab;
  const ClassDetailScreen({
    super.key,
    required this.api,
    required this.initial,
    this.onOpenTab,
  });

  @override
  State<ClassDetailScreen> createState() => _ClassDetailScreenState();
}

class _ClassDetailScreenState extends State<ClassDetailScreen> {
  late Future<(TeachingClass, LmsAttendance)> _future = widget.api
      .getClassDetail(widget.initial.courseId);

  TeacherCourse _legacy(TeachingClass c) => TeacherCourse(
    courseId: c.courseId,
    courseName: c.name,
    courseShortname: c.shortname,
  );

  void _push(Widget page) =>
      Navigator.push(context, MaterialPageRoute(builder: (_) => page));

  /// Back to the shell, then open [tab] already scoped to this class (no second class picker).
  /// The caller (Lớp tôi dạy) pops back to its own route first.
  void _openTab(int tab) => widget.onOpenTab!(tab);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(
          DemoDisplayNames.course(widget.initial.name),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ),
      body: FutureBuilder<(TeachingClass, LmsAttendance)>(
        future: _future,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snap.hasError) {
            return _ErrorBox(
              error: snap.error!,
              keyName: 'class-detail-error',
              onRetry: () => setState(() {
                _future = widget.api.getClassDetail(widget.initial.courseId);
              }),
            );
          }
          final (c, lms) = snap.data!;
          return ListView(
            key: const Key('class-detail'),
            padding: const EdgeInsets.symmetric(vertical: 8),
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      DemoDisplayNames.course(c.name),
                      style: theme.textTheme.titleMedium,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      [
                        c.termText,
                        if (c.code != null) 'Mã ${c.code}',
                        'Mã lớp LMS ${c.courseId}',
                      ].join(' · '),
                      style: theme.textTheme.bodySmall,
                    ),
                    Text(
                      [
                        '${c.studentCount} sinh viên',
                        if (c.coTeachers > 0)
                          'Đồng giảng với ${c.coTeachers} giảng viên khác',
                        if (c.startDate != null)
                          'Bắt đầu ${viDate(c.startDate!)}',
                      ].join(' · '),
                      style: theme.textTheme.bodySmall,
                    ),
                    if (c.rosterOnly)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Text(
                          'Dữ liệu LMS của lớp này chỉ có danh sách lớp; chưa có bài tập, bài kiểm tra và điểm. Điểm danh trên ứng dụng vẫn dùng được.',
                          key: const Key('roster-only-note'),
                          style: theme.textTheme.bodySmall,
                        ),
                      ),
                  ],
                ),
              ),
              const Divider(height: 1),
              // 27/11 (C3): sinh viên lâu không vào học phần (từ nhật ký LMS, tham khảo).
              if (!c.rosterOnly)
                ClassLmsActivityLine(api: widget.api, courseId: c.courseId),
              ListTile(
                key: const Key('class-students'),
                leading: const Icon(Icons.people_outline),
                title: const Text('Sinh viên'),
                subtitle: Text('${c.studentCount} sinh viên ghi danh'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () =>
                    _push(ClassStudentsScreen(api: widget.api, cls: c)),
              ),
              if (widget.onOpenTab != null && !c.rosterOnly) ...[
                ListTile(
                  key: const Key('class-support'),
                  leading: const Icon(Icons.support_agent_outlined),
                  title: const Text('Sinh viên cần hỗ trợ'),
                  subtitle: const Text(
                    'Lý do, ghi chú, nhắc riêng — của lớp này',
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => _openTab(1),
                ),
                ListTile(
                  key: const Key('class-forecast'),
                  leading: const Icon(Icons.query_stats_outlined),
                  title: const Text('Dự báo qua môn'),
                  subtitle: const Text('Điểm cần đạt ở các bài còn lại'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => _openTab(2),
                ),
              ],
              ListTile(
                key: const Key('class-attendance'),
                leading: const Icon(Icons.fact_check_outlined),
                title: const Text('Điểm danh'),
                subtitle: Text(
                  lms.kind == 'GRADE_ONLY'
                      ? 'Trên ứng dụng · LMS: điểm chuyên cần của ${lms.studentsWithGrade} SV'
                      : 'Trên ứng dụng · LMS: chưa có dữ liệu điểm danh',
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () =>
                    _push(ClassAttendanceScreen(api: widget.api, cls: c)),
              ),
              if (!c.rosterOnly) ...[
                ListTile(
                  key: const Key('class-overview'),
                  leading: const Icon(Icons.dashboard_outlined),
                  title: const Text('Tổng quan lớp'),
                  subtitle: const Text(
                    'Tiến độ trung bình, điểm, việc cần theo dõi',
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => _push(
                    TeacherCourseDetailScreen(
                      course: _legacy(c),
                      apiService: widget.api,
                    ),
                  ),
                ),
                ListTile(
                  key: const Key('class-activities'),
                  leading: const Icon(Icons.assignment_outlined),
                  title: const Text('Bài tập và bài kiểm tra'),
                  subtitle: const Text(
                    'Đã nộp / chưa nộp, chấm điểm, lượt làm',
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => _push(
                    TeacherCourseDetailScreen(
                      course: _legacy(c),
                      apiService: widget.api,
                      initialTab: 2,
                    ),
                  ),
                ),
                ListTile(
                  key: const Key('class-analytics'),
                  leading: const Icon(Icons.insights_outlined),
                  title: const Text('Phân tích lớp'),
                  subtitle: const Text('Tiến độ, điểm, nhóm theo dõi'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => _push(
                    TeacherCourseDetailScreen(
                      course: _legacy(c),
                      apiService: widget.api,
                      initialTab: TeacherCourseDetailScreen.analyticsTab,
                    ),
                  ),
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}

// ------------------------------------------------------------------ sinh viên của lớp

/// Danh sách sinh viên của một lớp: tìm MSSV, nhóm theo khóa tuyển / ngành của TỪNG sinh viên, phân trang ở máy chủ.
class ClassStudentsScreen extends StatefulWidget {
  final ApiService api;
  final TeachingClass cls;
  const ClassStudentsScreen({super.key, required this.api, required this.cls});

  static const pageSize = 50;

  @override
  State<ClassStudentsScreen> createState() => _ClassStudentsScreenState();
}

class _ClassStudentsScreenState extends State<ClassStudentsScreen> {
  final _search = TextEditingController();
  Timer? _debounce;
  String _query = '';
  String _groupBy = 'cohort';
  String? _group;
  RosterPage? _first;
  final List<RosterStudent> _items = [];
  int _total = 0;
  bool _loading = false;
  Object? _error;
  int _seq = 0;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  Future<void> _reload() async {
    final seq = ++_seq;
    setState(() {
      _items.clear();
      _total = 0;
      _error = null;
      _loading = true;
    });
    await _fetch(seq);
  }

  Future<void> _fetch(int seq) async {
    try {
      final p = await widget.api.getClassStudents(
        widget.cls.courseId,
        query: AppSettings.presentationMode.value ? null : _query,
        groupBy: _groupBy,
        group: _group,
        offset: _items.length,
        limit: ClassStudentsScreen.pageSize,
      );
      if (!mounted || seq != _seq) return;
      setState(() {
        if (p.offset == 0) _first = p;
        _items.addAll(p.items);
        _total = p.total;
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

  void _more() {
    if (_loading) return;
    setState(() => _loading = true);
    _fetch(_seq);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final first = _first;
    final presenting = AppSettings.presentationMode.value;
    // Mỗi tiêu chí (khóa tuyển / ngành) kiểm riêng theo dữ liệu của TỪNG sinh viên. Không có giá trị nào thì vẫn
    // giữ bộ chọn (để đổi tiêu chí) nhưng nói rõ tiêu chí này chưa dùng được và vì sao; không tạo nhóm giả.
    final groupable =
        first != null && first.groups.any((g) => g.label != 'Chưa xác định');
    final criterion = _groupBy == 'major'
        ? 'ngành'
        : _groupBy == 'lmsgroup'
        ? 'nhóm LMS'
        : 'khóa tuyển';
    final header = <Widget>[
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
        child: TextField(
          key: const Key('students-search'),
          controller: _search,
          enabled: !presenting,
          keyboardType: TextInputType.number,
          decoration: InputDecoration(
            prefixIcon: const Icon(Icons.search),
            labelText: presenting
                ? 'Đang trình chiếu: tắt tìm MSSV'
                : 'Tìm theo MSSV',
            border: const OutlineInputBorder(),
            isDense: true,
          ),
          onChanged: (v) {
            _debounce?.cancel();
            _debounce = Timer(ClassesTab.debounce, () {
              _query = v.trim();
              _reload();
            });
          },
        ),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
        child: SegmentedButton<String>(
          key: const Key('students-groupby'),
          showSelectedIcon: false,
          segments: [
            const ButtonSegment(value: 'cohort', label: Text('Khóa tuyển')),
            const ButtonSegment(value: 'major', label: Text('Ngành')),
            // 27/11 (C5): chỉ khi học phần có nhóm sinh viên trên LMS.
            if (first?.lmsGroups == true || _groupBy == 'lmsgroup')
              const ButtonSegment(
                value: 'lmsgroup',
                label: Text('Nhóm', key: Key('students-groupby-lms')),
              ),
          ],
          selected: {_groupBy},
          onSelectionChanged: (v) {
            _groupBy = v.first;
            _group = null;
            _reload();
          },
        ),
      ),
      if (first != null && !groupable && _group == null)
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
          child: Text(
            'Chưa nhóm theo $criterion được: dữ liệu LMS hiện có chưa có $criterion của sinh viên. '
            'Tìm theo MSSV vẫn dùng được.',
            key: const Key('students-group-unavailable'),
            style: theme.textTheme.bodySmall,
          ),
        ),
      if (first != null && (groupable || _group != null))
        SizedBox(
          height: 48,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: ChoiceChip(
                  label: Text('Tất cả (${first.classTotal})'),
                  selected: _group == null,
                  onSelected: (_) {
                    _group = null;
                    _reload();
                  },
                ),
              ),
              for (final g in first.groups)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: ChoiceChip(
                    key: Key('roster-group-${g.key}'),
                    label: Text('${g.label} (${g.students})'),
                    selected: _group == g.key,
                    onSelected: (_) {
                      _group = _group == g.key ? null : g.key;
                      _reload();
                    },
                  ),
                ),
            ],
          ),
        ),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
        child: Text(
          _error != null
              ? ''
              // Before the first page arrives there is no count yet (never "0/0").
              : first == null
              ? 'Đang tải danh sách sinh viên…'
              : 'Đang hiện ${_items.length}/$_total sinh viên',
          key: const Key('students-count'),
          style: theme.textTheme.bodySmall,
        ),
      ),
    ];
    final footer = _error != null
        ? _ErrorBox(error: _error!, onRetry: _reload, keyName: 'students-error')
        : _loading
        ? const Padding(
            padding: EdgeInsets.all(16),
            child: Center(child: CircularProgressIndicator()),
          )
        : _items.length < _total
        ? Padding(
            padding: const EdgeInsets.all(12),
            child: OutlinedButton(
              key: const Key('students-more'),
              onPressed: _more,
              child: Text('Tải thêm (${_total - _items.length})'),
            ),
          )
        : _items.isEmpty
        ? const EmptyState('Không có sinh viên khớp bộ lọc')
        : const SizedBox(height: 24);
    return Scaffold(
      appBar: AppBar(
        title: Text(
          'Sinh viên · ${DemoDisplayNames.course(widget.cls.name)}',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ),
      body: ListView.builder(
        key: const PageStorageKey('students-list'),
        itemCount: header.length + _items.length + 1,
        itemBuilder: (context, i) {
          if (i < header.length) return header[i];
          final j = i - header.length;
          if (j == _items.length) return footer;
          final s = _items[j];
          final scheme = theme.colorScheme;
          // Level shown by icon AND words; a student without signals says so (no blank line).
          final (icon, color, level) = switch (s.level) {
            'RED' => (Icons.error_outline, scheme.error, 'Mức Đỏ'),
            'YELLOW' => (
              Icons.warning_amber_rounded,
              const Color(0xFFB26A00),
              'Mức Vàng',
            ),
            'GREEN' => (
              Icons.check_circle_outline,
              scheme.primary,
              'Mức Xanh · chưa có dấu hiệu cần hỗ trợ',
            ),
            _ => (
              Icons.remove_circle_outline,
              scheme.outline,
              'Chưa có dữ liệu theo dõi',
            ),
          };
          final canOpen = !widget.cls.rosterOnly;
          return ListTile(
            key: Key('student-${s.userId}'),
            onTap: canOpen
                ? () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => StudentMonitoringDetailScreen(
                        api: widget.api,
                        courseId: widget.cls.courseId,
                        userId: s.userId,
                        name: s.code,
                      ),
                    ),
                  )
                : null,
            trailing: canOpen ? const Icon(Icons.chevron_right) : null,
            // The subtitle already says the level; the icon is not read twice.
            leading: ExcludeSemantics(child: Icon(icon, color: color)),
            title: Text(s.code),
            subtitle: Text(
              [
                level,
                if (s.topReason != null && s.level != 'GREEN') s.topReason!,
                if (s.enrolMethods.length > 1)
                  'Ghi danh ${s.enrolMethods.length} cách',
              ].join(' · '),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          );
        },
      ),
    );
  }
}
