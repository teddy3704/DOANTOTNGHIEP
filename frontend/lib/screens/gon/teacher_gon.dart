import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/app_settings.dart';
import '../../core/date_time_text.dart';
import '../../core/display_text.dart';
import '../../core/reminder_templates.dart';
import '../../models/class_forecast.dart';
import '../../models/learning_health.dart';
import '../../models/portal.dart';
import '../../models/teacher_course.dart';
import '../../models/teacher_support.dart';
import '../../services/api_service.dart';
import '../../widgets/learning_health_widgets.dart';
import '../../widgets/async_tab.dart';
import '../../widgets/learning_widgets.dart';
import '../../widgets/logout_button.dart';
import '../../widgets/screen_intro.dart';
import '../../widgets/why_level.dart';
import '../teacher/advisor_class_screen.dart';
import '../teacher/class_forecast_section.dart';
import '../teacher/remind_one.dart';
import '../teacher/teacher_analytics_widgets.dart';
import '../teacher/teacher_notes_screen.dart';
import 'notification_bell.dart';
import 'teacher_classes_gon.dart';
import 'teacher_analytics_gon.dart';
import '../../widgets/data_as_of_text.dart';

/// TINH-GON A2: bản gọn của giảng viên. 21/11: Lớp tôi dạy (màn mở đầu), Cần hỗ trợ, Dự báo qua môn, Phân tích,
/// Lớp cố vấn (chỉ cố vấn; quan hệ cố vấn khác quan hệ giảng dạy, không mở điểm danh). Tối đa 5 mục.
class TeacherGonShell extends StatefulWidget {
  final ApiService api;
  const TeacherGonShell({super.key, required this.api});

  @override
  State<TeacherGonShell> createState() => _TeacherGonShellState();
}

class _TeacherGonShellState extends State<TeacherGonShell> {
  int _index = 0;
  final _visited = <int>{0};
  late final UnreadCounter _unread = UnreadCounter(widget.api, teacher: true)
    ..refresh();
  AdvisorClasses? _advisor;

  /// Lớp đang chọn chung giữa Lớp tôi dạy / Cần hỗ trợ / Phân tích. Thuộc shell này: đăng xuất/đổi tài khoản tạo
  /// shell mới, nên không mang lớp của giảng viên trước sang.
  final ValueNotifier<int?> _scope = ValueNotifier(null);

  @override
  void initState() {
    super.initState();
    widget.api
        .getAdvisorClasses()
        .then((a) {
          if (mounted && a.classes.isNotEmpty) setState(() => _advisor = a);
        })
        .catchError((Object e) {
          debugPrint('Advisor classes: $e');
        });
  }

  @override
  void dispose() {
    _unread.dispose();
    _scope.dispose();
    super.dispose();
  }

  void _select(int i) => setState(() {
    _index = i;
    _visited.add(i);
  });

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: false,
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop && _index != 0) _select(0);
    },
    child: Scaffold(
      body: IndexedStack(
        index: _index,
        children: [
          ClassesTab(
            api: widget.api,
            unread: _unread,
            scope: _scope,
            onOpenTab: _select,
          ),
          if (_visited.contains(1))
            SupportTab(api: widget.api, unread: _unread, scope: _scope)
          else
            const SizedBox.shrink(),
          if (_visited.contains(2))
            ForecastTab(api: widget.api, unread: _unread, scope: _scope)
          else
            const SizedBox.shrink(),
          if (_visited.contains(3))
            AnalyticsTab(api: widget.api, unread: _unread, scope: _scope)
          else
            const SizedBox.shrink(),
          if (_advisor != null && _visited.contains(4))
            AdvisorTab(api: widget.api, unread: _unread, classes: _advisor!)
          else
            const SizedBox.shrink(),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        key: const Key('gon-teacher-nav'),
        selectedIndex: _index,
        onDestinationSelected: _select,
        height:
            72 +
            20 *
                (MediaQuery.textScalerOf(context).scale(1) - 1).clamp(0.0, 1.0),
        // 23/11: luôn hiện nhãn — biểu tượng không chữ khó hiểu (quan sát trên emulator).
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        destinations: [
          const NavigationDestination(
            key: Key('nav-classes'),
            icon: Icon(Icons.class_outlined),
            selectedIcon: Icon(Icons.class_),
            label: 'Lớp tôi dạy',
          ),
          const NavigationDestination(
            icon: Icon(Icons.support_agent_outlined),
            selectedIcon: Icon(Icons.support_agent),
            label: 'Cần hỗ trợ',
          ),
          const NavigationDestination(
            icon: Icon(Icons.query_stats_outlined),
            selectedIcon: Icon(Icons.query_stats),
            label: 'Dự báo qua môn',
          ),
          const NavigationDestination(
            icon: Icon(Icons.insights_outlined),
            selectedIcon: Icon(Icons.insights),
            label: 'Phân tích',
          ),
          if (_advisor != null)
            const NavigationDestination(
              icon: Icon(Icons.groups_outlined),
              selectedIcon: Icon(Icons.groups),
              label: 'Lớp cố vấn',
            ),
        ],
      ),
    ),
  );
}

/// Trang tài khoản của giảng viên: giao diện, chế độ trình chiếu, đăng xuất.
class TeacherAccountButton extends StatelessWidget {
  const TeacherAccountButton({super.key});

  @override
  Widget build(BuildContext context) => IconButton(
    key: const Key('teacher-account'),
    tooltip: 'Tài khoản',
    icon: const Icon(Icons.account_circle_outlined),
    onPressed: () => showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      useSafeArea: true,
      builder: (sheet) => ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          ValueListenableBuilder<bool>(
            valueListenable: AppSettings.presentationMode,
            builder: (context, on, _) => SwitchListTile(
              key: const Key('presentation-mode'),
              secondary: const Icon(Icons.co_present_outlined),
              title: const Text('Chế độ trình chiếu'),
              subtitle: const Text(
                'Hiện "SV 01", "SV 02"… thay cho MSSV và tắt tìm theo MSSV.',
              ),
              value: on,
              onChanged: AppSettings.setPresentationMode,
            ),
          ),
          ValueListenableBuilder<ThemeMode>(
            valueListenable: AppSettings.themeMode,
            builder: (context, mode, _) => ListTile(
              leading: const Icon(Icons.brightness_6_outlined),
              title: const Text('Giao diện'),
              subtitle: Padding(
                padding: const EdgeInsets.only(top: 8),
                child: SegmentedButton<ThemeMode>(
                  showSelectedIcon: false,
                  segments: const [
                    ButtonSegment(
                      value: ThemeMode.system,
                      label: Text('Theo máy'),
                    ),
                    ButtonSegment(value: ThemeMode.light, label: Text('Sáng')),
                    ButtonSegment(value: ThemeMode.dark, label: Text('Tối')),
                  ],
                  selected: {mode},
                  onSelectionChanged: (s) => AppSettings.setThemeMode(s.first),
                ),
              ),
            ),
          ),
          ListTile(
            key: const Key('logout'),
            leading: const Icon(Icons.logout),
            title: const Text('Đăng xuất'),
            onTap: () {
              Navigator.pop(sheet);
              signOut(context);
            },
          ),
        ],
      ),
    ),
  );
}

// ------------------------------------------------------------------ Cần hỗ trợ

enum LevelFilter { all, red, yellow }

/// Lọc thuần, có test: mức, khóa, MSSV khớp phần đầu (tắt ở chế độ trình chiếu).
/// 21/11: khi lọc một học phần, mỗi dòng là dòng của ĐÚNG học phần đó (mức, lý do, số liệu, bài) lấy từ courseDetails,
/// không giữ mức của học phần nặng nhất; mức được lọc trên dòng đã chiếu.
List<SupportStudent> filterSupport(
  List<SupportStudent> all, {
  LevelFilter level = LevelFilter.all,
  int? courseId,
  String query = '',
}) {
  final q = query.trim();
  final out = <SupportStudent>[];
  for (final s in all) {
    SupportStudent row = s;
    if (courseId != null) {
      final match = s.courseDetails.where((d) => d.courseId == courseId);
      if (match.isNotEmpty) {
        row = match.first;
      } else if (s.courseId != courseId) {
        continue;
      }
    }
    if (level == LevelFilter.red && row.level != HealthLevel.red) continue;
    if (level == LevelFilter.yellow && row.level != HealthLevel.yellow) {
      continue;
    }
    if (q.isNotEmpty && !row.label.startsWith(q)) continue;
    out.add(row);
  }
  return out;
}

String? _levelCode(LevelFilter f) => switch (f) {
  LevelFilter.red => 'RED',
  LevelFilter.yellow => 'YELLOW',
  LevelFilter.all => null,
};

class SupportTab extends StatefulWidget {
  final ApiService api;
  final UnreadCounter unread;

  /// 21/11: lớp đang chọn chung (từ "Lớp tôi dạy"); null = mọi học phần.
  final ValueNotifier<int?>? scope;
  const SupportTab({
    super.key,
    required this.api,
    required this.unread,
    this.scope,
  });

  static const pageSize = 30;

  @override
  State<SupportTab> createState() => _SupportTabState();
}

class _SupportTabState extends State<SupportTab> {
  LevelFilter _level = LevelFilter.all;
  int? _course;
  String _query = '';
  int _shown = SupportTab.pageSize;
  final _search = TextEditingController();
  Timer? _debounce;

  /// Phản hồi mới nhất; _rows = các dòng đã tải (trang máy chủ nối tiếp) khi máy chủ phân trang.
  TeacherSupport? _data;
  List<SupportCourse> _courses = const [];
  final List<SupportStudent> _rows = [];
  bool _loading = true, _loadingMore = false;
  Object? _error;
  int _seq = 0;
  int? _pendingScope;

  @override
  void initState() {
    super.initState();
    AppSettings.presentationMode.addListener(_reload);
    widget.scope?.addListener(_scopeChanged);
    // Lớp chọn ở "Lớp tôi dạy" chỉ áp dụng sau khi biết danh sách học phần của tab (lớp chỉ có ghi danh hoặc lớp
    // không thuộc học kỳ hiện tại không có ở đây: giữ "Tất cả học phần", không gọi API với lớp ngoài danh sách).
    _pendingScope = widget.scope?.value;
    _fetch(reset: true);
  }

  @override
  void dispose() {
    AppSettings.presentationMode.removeListener(_reload);
    widget.scope?.removeListener(_scopeChanged);
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  /// Lớp chọn ở "Lớp tôi dạy": chỉ áp dụng khi lớp đó có trong danh sách học phần của tab này.
  void _scopeChanged() {
    final s = widget.scope?.value;
    if (!mounted || s == _course) return;
    if (s != null &&
        _courses.isNotEmpty &&
        !_courses.any((c) => c.courseId == s)) {
      return;
    }
    _course = s;
    _shown = SupportTab.pageSize;
    _fetch(reset: true);
  }

  void _reload() {
    if (!mounted) return;
    _search.clear();
    _query = '';
    _fetch(reset: true);
  }

  bool get _serverPaged => _data?.total != null;

  Future<void> _fetch({bool reset = false}) async {
    final seq = ++_seq;
    setState(() {
      if (reset) {
        _loading = true;
        _rows.clear();
      } else {
        _loadingMore = true;
      }
      _error = null;
    });
    try {
      final presenting = AppSettings.presentationMode.value;
      final d = await widget.api.getTeacherSupportScoped(
        courseId: _course,
        level: _levelCode(_level),
        query: presenting ? null : _query,
        offset: reset ? 0 : _rows.length,
        limit: SupportTab.pageSize,
      );
      if (!mounted || seq != _seq) return;
      setState(() {
        _data = d;
        if (d.scope != 'COURSE' && d.courses.isNotEmpty) _courses = d.courses;
        if (_courses.isEmpty) _courses = d.courses;
        _rows.addAll(d.students);
        _loading = false;
        _loadingMore = false;
      });
      final pending = _pendingScope;
      _pendingScope = null;
      if (pending != null &&
          _course == null &&
          _courses.any((c) => c.courseId == pending)) {
        _course = pending;
        _fetch(reset: true);
      }
    } catch (e) {
      if (!mounted || seq != _seq) return;
      setState(() {
        _error = e;
        _loading = false;
        _loadingMore = false;
      });
    }
  }

  void _changed({bool resetQuery = false}) {
    _shown = SupportTab.pageSize;
    _fetch(reset: true);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      leading: const TeacherAccountButton(),
      title: const Text('Cần hỗ trợ'),
      actions: [NotificationBell(counter: widget.unread)],
    ),
    body: _loading
        ? const Center(
            child: CircularProgressIndicator(key: Key('support-loading')),
          )
        : _error != null && _data == null
        ? CourseTabList(
            children: [CourseLoadError(onRetry: () => _fetch(reset: true))],
          )
        : RefreshIndicator(
            onRefresh: () async {
              _reload();
            },
            child: _content(_data!),
          ),
  );

  Widget _content(TeacherSupport data) {
    final theme = Theme.of(context);
    final presenting = AppSettings.presentationMode.value;
    // Máy chủ mới: đã lọc và phân trang; máy chủ cũ: lọc ở máy (đã chiếu theo học phần).
    final List<SupportStudent> rows = _serverPaged
        ? _rows
        : filterSupport(
            data.students,
            level: _level,
            courseId: _course,
            query: presenting ? '' : _query,
          );
    final scoped = _serverPaged
        ? data.students
        : filterSupport(data.students, courseId: _course);
    final totalStudents = _serverPaged ? data.totals!.students : scoped.length;
    final red = _serverPaged
        ? data.totals!.red
        : scoped.where((s) => s.level == HealthLevel.red).length;
    final flaggedCourses = _courses.where((c) => c.flagged > 0).toList();
    final courseName = _course == null
        ? null
        : _courses
              .where((c) => c.courseId == _course)
              .map((c) => c.courseName)
              .firstOrNull;
    final total = _serverPaged ? data.total! : rows.length;
    final shown = _serverPaged ? rows : rows.take(_shown).toList();
    return CourseTabList(
      children: [
        Intros.support,
        Text(
          totalStudents == 0
              ? (courseName == null
                    ? 'Không có sinh viên cần hỗ trợ'
                    : 'Không có sinh viên cần hỗ trợ ở học phần này')
              : courseName == null
              ? '$totalStudents sinh viên cần hỗ trợ ở ${_serverPaged ? data.totals!.courses : flaggedCourses.length} học phần'
              : '$totalStudents sinh viên cần hỗ trợ ở ${DemoDisplayNames.course(courseName)}',
          key: const Key('support-headline'),
          style: theme.textTheme.titleSmall,
        ),
        if (totalStudents > 0)
          Text(
            courseName == null
                ? 'Mức Đỏ $red · mức Vàng ${totalStudents - red} · mức tổng hợp xuyên học phần (lấy học phần nặng nhất)'
                : 'Mức Đỏ $red · mức Vàng ${totalStudents - red} · mức của riêng học phần này',
            key: const Key('support-scope'),
            style: theme.textTheme.bodySmall,
          ),
        if (totalStudents > 0) const DataAsOfText(),
        const SizedBox(height: 8),
        TextField(
          key: const Key('support-search'),
          controller: _search,
          enabled: !presenting,
          keyboardType: TextInputType.number,
          decoration: InputDecoration(
            prefixIcon: const Icon(Icons.search),
            labelText: 'Tìm theo MSSV',
            helperText: presenting
                ? 'Đang trình chiếu: tắt tìm theo MSSV'
                : null,
            border: const OutlineInputBorder(),
            isDense: true,
          ),
          onChanged: (v) {
            _query = v;
            if (_serverPaged) {
              _debounce?.cancel();
              _debounce = Timer(const Duration(milliseconds: 350), _changed);
            } else {
              setState(() => _shown = SupportTab.pageSize);
            }
          },
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            for (final (f, label) in const [
              (LevelFilter.all, 'Tất cả'),
              (LevelFilter.red, 'Đỏ'),
              (LevelFilter.yellow, 'Vàng'),
            ])
              ChoiceChip(
                key: Key('support-level-${f.name}'),
                label: Text(label),
                selected: _level == f,
                onSelected: (_) {
                  _level = f;
                  if (_serverPaged) {
                    _changed();
                  } else {
                    setState(() => _shown = SupportTab.pageSize);
                  }
                },
              ),
          ],
        ),
        if (flaggedCourses.length > 1 || _course != null) ...[
          const SizedBox(height: 8),
          DropdownButtonFormField<int?>(
            key: const Key('support-course'),
            initialValue: _course,
            isExpanded: true,
            decoration: const InputDecoration(
              labelText: 'Học phần',
              border: OutlineInputBorder(),
              isDense: true,
            ),
            items: [
              const DropdownMenuItem<int?>(
                value: null,
                child: Text('Tất cả học phần'),
              ),
              for (final c in flaggedCourses)
                DropdownMenuItem<int?>(
                  value: c.courseId,
                  child: Text(
                    '${DemoDisplayNames.course(c.courseName)} (${c.flagged})',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              if (_course != null &&
                  !flaggedCourses.any((c) => c.courseId == _course))
                DropdownMenuItem<int?>(
                  value: _course,
                  child: Text(
                    DemoDisplayNames.course(courseName ?? 'Học phần đã chọn'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
            ],
            onChanged: (v) {
              _course = v;
              if (widget.scope != null && widget.scope!.value != v) {
                widget.scope!.value = v;
              }
              _changed();
            },
          ),
        ],
        const SizedBox(height: 8),
        if (totalStudents == 0)
          EmptyState(
            'Không có sinh viên cần hỗ trợ',
            subtitle:
                'Danh sách gồm sinh viên ở mức Vàng và Đỏ trong các lớp đang học (mở từ 15/07/2026).',
          )
        else if (total == 0)
          const EmptyState(
            'Không có sinh viên khớp bộ lọc',
            subtitle: 'Thử bỏ bớt điều kiện lọc hoặc kiểm tra lại MSSV.',
          ),
        for (final s in shown)
          SupportRow(student: s, api: widget.api, thresholds: data.thresholds),
        if (_loadingMore)
          const Padding(
            padding: EdgeInsets.all(12),
            child: Center(child: CircularProgressIndicator()),
          ),
        if (!_loadingMore && total > shown.length)
          OutlinedButton(
            key: const Key('support-more'),
            onPressed: () {
              if (_serverPaged) {
                _fetch();
              } else {
                setState(() => _shown += SupportTab.pageSize);
              }
            },
            child: Text('Xem thêm (${total - shown.length})'),
          ),
      ],
    );
  }
}

class SupportRow extends StatelessWidget {
  final SupportStudent student;
  final ApiService api;
  final HealthThresholds thresholds;
  const SupportRow({
    super.key,
    required this.student,
    required this.api,
    this.thresholds = const HealthThresholds(),
  });

  @override
  Widget build(BuildContext context) {
    final s = student;
    final (bg, fg) = healthColors(context, s.level);
    final theme = Theme.of(context);
    return Card(
      key: Key('support-row-${s.userId}'),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => SupportStudentScreen(
              api: api,
              student: s,
              thresholds: thresholds,
            ),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
          child: Row(
            children: [
              Container(
                width: 52,
                padding: const EdgeInsets.symmetric(vertical: 6),
                decoration: BoxDecoration(
                  color: bg,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  s.level?.label ?? '?',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.labelLarge?.copyWith(color: fg),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      s.label,
                      style: theme.textTheme.titleSmall,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      [
                        DemoDisplayNames.course(s.courseLabel),
                        if (s.metrics.overdue > 0)
                          '${s.metrics.overdue} bài quá hạn',
                        if (s.courseCount > 1) '${s.courseCount} học phần',
                      ].join(' · '),
                      style: theme.textTheme.bodySmall,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      s.topReason,
                      style: theme.textTheme.bodySmall,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right),
            ],
          ),
        ),
      ),
    );
  }
}

/// TINH-GON C4: chi tiết một sinh viên: vì sao, bài đang ảnh hưởng, đề xuất hỗ trợ, nhắc riêng, ghi chú.
class SupportStudentScreen extends StatelessWidget {
  final ApiService api;
  final SupportStudent student;
  final HealthThresholds thresholds;
  const SupportStudentScreen({
    super.key,
    required this.api,
    required this.student,
    this.thresholds = const HealthThresholds(),
  });

  ReminderFacts _facts(SupportStudent c) => ReminderFacts(
    name: student.label,
    courseName: DemoDisplayNames.course(c.courseName),
    overdueTitles: [
      for (final t in c.tasks)
        if (t.overdue) t.title,
    ],
    overdueTotal: c.metrics.overdue,
    inactiveDays: c.metrics.daysSinceLast,
    averageGrade: c.metrics.averageGrade,
  );

  @override
  Widget build(BuildContext context) {
    final courses = student.courseDetails.isEmpty
        ? [student]
        : student.courseDetails;
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(student.label)),
      body: SafeArea(
        child: CourseTabList(
          children: [
            Text(
              'Mức ${student.level?.label ?? 'chưa rõ'} · ${student.topReason}'
              '${courses.length > 1 ? ' · có nguy cơ ở ${courses.length} học phần' : ''}',
              style: theme.textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            // GỌN 5: hành động chính ngay đầu màn (2 lần bấm từ danh sách).
            FilledButton.icon(
              key: const Key('support-remind-top'),
              onPressed: () => remindOne(
                context,
                api: api,
                courseId: courses.first.courseId,
                userId: student.userId,
                facts: _facts(courses.first),
              ),
              icon: const Icon(Icons.notifications_active_outlined),
              label: Text(
                courses.length > 1
                    ? 'Nhắc riêng (${DemoDisplayNames.course(courses.first.courseLabel)})'
                    : 'Nhắc riêng',
              ),
            ),
            for (final c in courses) ...[
              SectionHeader(DemoDisplayNames.course(c.courseName)),
              WhyLevelTable(
                score: c.score,
                level: c.level,
                reasons: c.reasons,
                metrics: c.metrics,
                thresholds: thresholds,
              ),
              _tasks(context, c),
              ImprovementList(items: c.improvements),
              if (c.suggestions.isNotEmpty)
                Card(
                  key: Key('support-suggestions-${c.courseId}'),
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Đề xuất hỗ trợ',
                          style: theme.textTheme.titleMedium,
                        ),
                        Text(
                          'Gợi ý theo quy tắc từ lý do ở trên, không phải kết luận.',
                          style: theme.textTheme.bodySmall,
                        ),
                        for (final t in c.suggestions)
                          Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Icon(Icons.lightbulb_outline, size: 18),
                                const SizedBox(width: 8),
                                Expanded(child: Text(t)),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              if (c != courses.first)
                FilledButton.icon(
                  key: Key('support-remind-${c.courseId}'),
                  onPressed: () => remindOne(
                    context,
                    api: api,
                    courseId: c.courseId,
                    userId: student.userId,
                    facts: _facts(c),
                  ),
                  icon: const Icon(Icons.notifications_active_outlined),
                  label: const Text('Nhắc riêng'),
                ),
            ],
            const SectionHeader('Ghi chú của giảng viên'),
            _NotesPreview(
              api: api,
              studentId: student.userId,
              studentName: student.label,
              courseId: student.courseId,
            ),
          ],
        ),
      ),
    );
  }

  Widget _tasks(BuildContext context, SupportStudent c) {
    if (c.tasks.isEmpty) return const SizedBox.shrink();
    final theme = Theme.of(context);
    return Card(
      key: Key('support-tasks-${c.courseId}'),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Bài đang ảnh hưởng', style: theme.textTheme.titleMedium),
            for (final t in c.tasks.take(8))
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(DemoDisplayNames.activity(t.title)),
                    Text(
                      [
                        if (t.dueTime != null)
                          'Hạn ${formatDeadline(DateTime.fromMillisecondsSinceEpoch(t.dueTime! * 1000))}',
                        t.overdue
                            ? 'quá hạn ${t.overdueDays ?? 0} ngày'
                            : 'chưa đến hạn',
                        'chưa nộp',
                      ].join(' · '),
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: t.overdue ? theme.colorScheme.error : null,
                      ),
                    ),
                  ],
                ),
              ),
            if (c.tasks.length > 8)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  'Và ${c.tasks.length - 8} bài khác.',
                  style: theme.textTheme.bodySmall,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _NotesPreview extends StatefulWidget {
  final ApiService api;
  final int studentId, courseId;
  final String studentName;
  const _NotesPreview({
    required this.api,
    required this.studentId,
    required this.studentName,
    required this.courseId,
  });

  @override
  State<_NotesPreview> createState() => _NotesPreviewState();
}

class _NotesPreviewState extends State<_NotesPreview> {
  late Future<List<Map<String, dynamic>>> _notes = _load();

  Future<List<Map<String, dynamic>>> _load() =>
      widget.api.getTeacherNotes(widget.studentId);

  @override
  Widget build(BuildContext context) =>
      FutureBuilder<List<Map<String, dynamic>>>(
        future: _notes,
        builder: (context, snap) {
          final notes = snap.data ?? const [];
          return Card(
            key: const Key('support-notes'),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (snap.connectionState != ConnectionState.done)
                    const LinearProgressIndicator()
                  else if (snap.hasError)
                    const Text('Chưa tải được ghi chú. Mở ghi chú để thử lại.')
                  else if (notes.isEmpty)
                    const Text('Chưa có ghi chú về sinh viên này.')
                  else
                    for (final n in notes.take(3))
                      Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Text(
                          '• ${n['content'] ?? n['note'] ?? ''}',
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  TextButton.icon(
                    key: const Key('support-open-notes'),
                    onPressed: () async {
                      await Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => TeacherNotesScreen(
                            api: widget.api,
                            studentId: widget.studentId,
                            studentName: widget.studentName,
                            courseId: widget.courseId,
                          ),
                        ),
                      );
                      if (mounted) {
                        setState(() {
                          _notes = _load();
                        });
                      }
                    },
                    icon: const Icon(Icons.edit_note),
                    label: Text(
                      notes.isEmpty
                          ? 'Thêm ghi chú'
                          : 'Xem tất cả và thêm ghi chú',
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      );
}

// ------------------------------------------------------------------ Dự báo qua môn

class ForecastTab extends StatefulWidget {
  final ApiService api;
  final UnreadCounter unread;

  /// Lớp đang chọn chung của shell: Dự báo mở sẵn đúng lớp đó (nếu có trong danh sách học phần có điểm).
  final ValueNotifier<int?>? scope;
  const ForecastTab({
    super.key,
    required this.api,
    required this.unread,
    this.scope,
  });

  @override
  State<ForecastTab> createState() => _ForecastTabState();
}

class _ForecastTabState extends State<ForecastTab> {
  late Future<List<TeacherCourse>> _courses = _load();
  int? _course;
  int _version = 0;

  Future<List<TeacherCourse>> _load() async {
    final all = await widget.api.getTeacherCourses();
    // Khóa học kỳ hiện tại lên trước.
    return [...all]..sort(
      (a, b) => (b.currentTerm == true ? 1 : 0).compareTo(
        a.currentTerm == true ? 1 : 0,
      ),
    );
  }

  @override
  void initState() {
    super.initState();
    _course = widget.scope?.value;
    AppSettings.presentationMode.addListener(_bump);
    widget.scope?.addListener(_scoped);
  }

  @override
  void dispose() {
    AppSettings.presentationMode.removeListener(_bump);
    widget.scope?.removeListener(_scoped);
    super.dispose();
  }

  void _bump() {
    if (mounted) setState(() => _version++);
  }

  void _scoped() {
    final v = widget.scope?.value;
    if (mounted && v != null && v != _course) setState(() => _course = v);
  }

  Future<void> _remindGroup(
    int courseId,
    PassBand band,
    List<StudentPassForecast> students,
  ) async {
    await showReminderComposer(
      context,
      recipients: [for (final s in students) s.name],
      draft: ReminderDraft(
        'Nhắc nhở học tập',
        band == PassBand.notFeasible
            ? 'Thầy/cô thấy kết quả hiện tại của em đang gặp khó khăn để qua môn. Em hãy trao đổi với thầy/cô sớm nhé.'
            : 'Các bài còn lại rất quan trọng để em qua môn. Em hãy hoàn thành đầy đủ và đúng hạn nhé.',
      ),
      send: (title, message) => widget.api.sendReminders(
        courseId: courseId,
        studentIds: [for (final s in students) s.userId],
        title: title,
        message: message,
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      leading: const TeacherAccountButton(),
      title: const Text('Dự báo qua môn'),
      actions: [NotificationBell(counter: widget.unread)],
    ),
    body: FutureBuilder<List<TeacherCourse>>(
      future: _courses,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snap.hasError) {
          return CourseTabList(
            children: [
              CourseLoadError(
                onRetry: () => setState(() {
                  _courses = _load();
                }),
              ),
            ],
          );
        }
        final courses = snap.data!;
        if (courses.isEmpty) {
          return const CourseTabList(
            children: [EmptyState('Chưa có học phần được phân công')],
          );
        }
        final course = courses.firstWhere(
          (c) => c.courseId == _course,
          orElse: () => courses.first,
        );
        return CourseTabList(
          children: [
            Intros.forecast,
            DropdownButtonFormField<int>(
              key: const Key('teacher-forecast-course'),
              initialValue: course.courseId,
              isExpanded: true,
              decoration: const InputDecoration(
                labelText: 'Học phần',
                border: OutlineInputBorder(),
              ),
              items: [
                for (final c in courses)
                  DropdownMenuItem(
                    value: c.courseId,
                    child: Text(
                      DemoDisplayNames.course(c.courseName),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
              ],
              onChanged: (v) {
                setState(() => _course = v);
                // Keep the shared class in step so Lớp tôi dạy / Cần hỗ trợ / Phân tích follow.
                if (v != null) widget.scope?.value = v;
              },
            ),
            const SizedBox(height: 12),
            ClassForecastSection(
              key: ValueKey('${course.courseId}-$_version'),
              api: widget.api,
              courseId: course.courseId,
              onOpenStudent: (id, name) => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => TeacherNotesScreen(
                    api: widget.api,
                    studentId: id,
                    studentName: name,
                    courseId: course.courseId,
                  ),
                ),
              ),
              onRemindOne: (f) => remindOne(
                context,
                api: widget.api,
                courseId: course.courseId,
                userId: f.userId,
                facts: ReminderFacts(name: f.name, averageGrade: f.current),
              ),
              onRemindGroup: (band, students) =>
                  _remindGroup(course.courseId, band, students),
            ),
          ],
        );
      },
    ),
  );
}

// ------------------------------------------------------------------ Lớp cố vấn

class AdvisorTab extends StatelessWidget {
  final ApiService api;
  final UnreadCounter unread;
  final AdvisorClasses classes;
  const AdvisorTab({
    super.key,
    required this.api,
    required this.unread,
    required this.classes,
  });

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      leading: const TeacherAccountButton(),
      title: const Text('Lớp cố vấn'),
      actions: [NotificationBell(counter: unread)],
    ),
    body: CourseTabList(
      children: [
        Intros.advisor,
        for (final c in classes.classes)
          Card(
            child: ListTile(
              leading: const Icon(Icons.groups_outlined),
              title: Text('Lớp cố vấn $c'),
              subtitle: const Text('Điểm Portal kết hợp hoạt động trên LMS'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => AdvisorClassScreen(
                    api: api,
                    classId: c,
                    defaultMask: classes.presentationMask,
                  ),
                ),
              ),
            ),
          ),
      ],
    ),
  );
}
