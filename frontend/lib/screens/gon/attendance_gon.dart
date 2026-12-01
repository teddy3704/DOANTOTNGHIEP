import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../../core/app_settings.dart';
import '../../core/display_text.dart';
import '../../models/teaching.dart';
import '../../services/api_exception.dart';
import '../../services/api_service.dart';
import '../../widgets/async_tab.dart';
import '../../widgets/learning_widgets.dart';
import '../../widgets/text_input_dialog.dart';

/// UUID v4 cho requestId: cùng một thao tác (kể cả khi bấm lại hoặc thử lại sau lỗi mạng) gửi cùng một mã,
/// nên máy chủ không tạo hai buổi / ghi hai lần.
String newRequestId([Random? random]) {
  final r = random ?? Random.secure();
  final b = List<int>.generate(16, (_) => r.nextInt(256));
  b[6] = (b[6] & 0x0f) | 0x40;
  b[8] = (b[8] & 0x3f) | 0x80;
  String h(int i) => b[i].toRadixString(16).padLeft(2, '0');
  final s = [for (var i = 0; i < 16; i++) h(i)].join();
  return '${s.substring(0, 8)}-${s.substring(8, 12)}-${s.substring(12, 16)}-${s.substring(16, 20)}-${s.substring(20)}';
}

String rateText(AttendanceStats s) => s.rate == null
    ? 'Chưa có lượt tính được'
    : '${s.rate!.toStringAsFixed(1).replaceAll('.', ',')}% (${s.numerator}/${s.denominator} lượt)';

const attendanceFormula =
    'Tỷ lệ có mặt = (Có mặt + Đi trễ) / (Có mặt + Đi trễ + Vắng), chỉ trên các buổi đã chốt, không hủy và không ở '
    'tương lai. Vắng có phép và Chưa ghi nhận không vào mẫu số. Số của lớp là tổng các lượt, không phải trung bình '
    'các tỷ lệ. Điểm danh trên ứng dụng không đổi điểm chuyên cần trên LMS và không cộng với dữ liệu LMS.';

class _Info extends StatelessWidget {
  final String title;
  final List<String> lines;
  final Key? boxKey;
  const _Info(this.title, this.lines, {this.boxKey});
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      key: boxKey,
      margin: const EdgeInsets.fromLTRB(12, 6, 12, 6),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: theme.textTheme.titleSmall),
            const SizedBox(height: 4),
            for (final l in lines)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(l, style: theme.textTheme.bodySmall),
              ),
          ],
        ),
      ),
    );
  }
}

// ------------------------------------------------------------------ giảng viên: điểm danh của một lớp

class ClassAttendanceScreen extends StatefulWidget {
  final ApiService api;
  final TeachingClass cls;
  const ClassAttendanceScreen({
    super.key,
    required this.api,
    required this.cls,
  });

  @override
  State<ClassAttendanceScreen> createState() => _ClassAttendanceScreenState();
}

class _ClassAttendanceScreenState extends State<ClassAttendanceScreen> {
  // 01/12 (chủ dự án): điểm danh thật làm trên Portal đào tạo; ứng dụng CHỈ XEM. Không tạo/ghi buổi trên ứng dụng.
  late Future<(ClassAttendance, AttendanceSummary)> _future = _load();
  AttendanceGroup _group = AttendanceGroup.frequentAbsent;

  Future<(ClassAttendance, AttendanceSummary)> _load() async {
    final r = await Future.wait<Object>([
      widget.api.getClassAttendance(widget.cls.courseId),
      widget.api.getAttendanceSummary(widget.cls.courseId),
    ]);
    return (r[0] as ClassAttendance, r[1] as AttendanceSummary);
  }

  void _reload() => setState(() => _future = _load());

  static String _pct(double? v) =>
      v == null ? '—' : '${v.toStringAsFixed(1).replaceAll('.', ',')}%';

  Widget _overview(ClassAttendance a, AttendanceSummary s) => Card(
    key: const Key('attendance-app-stats'),
    margin: const EdgeInsets.fromLTRB(12, 8, 12, 6),
    child: InkWell(
      onTap: () => showDialog<void>(
        context: context,
        builder: (d) => AlertDialog(
          title: const Text('Cách tính'),
          content: Text(
            'Tỷ lệ có mặt = (Có mặt + Đi trễ) / (Có mặt + Đi trễ + Vắng); vắng có phép không vào mẫu số.\n\n'
            'Đi học đều: tỷ lệ có mặt từ ${_pct(s.regularMinRate)} và vắng không quá ${s.regularMaxAbsent} buổi.\n'
            'Vắng nhiều: vắng từ ${s.frequentAbsentMin} buổi hoặc tỷ lệ có mặt dưới ${_pct(s.frequentAbsentMaxRate)}.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(d),
              child: const Text('Đóng'),
            ),
          ],
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Chuyên cần', style: Theme.of(context).textTheme.titleSmall),
            const SizedBox(height: 4),
            if (a.stats.countedSessions == 0)
              const Text('Lớp chưa có buổi điểm danh.')
            else ...[
              Text(
                '${a.stats.countedSessions} buổi · Tỷ lệ có mặt ${rateText(a.stats)}',
                key: const Key('attendance-class-rate'),
              ),
              Text(
                'Có mặt ${a.stats.present} · Đi trễ ${a.stats.late} · Vắng có phép ${a.stats.excused} · Vắng ${a.stats.absent}',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ],
        ),
      ),
    ),
  );

  Widget _studentRow(AttendanceSummaryRow r) {
    final theme = Theme.of(context);
    final st = r.stats;
    final color = switch (r.group) {
      AttendanceGroup.frequentAbsent => theme.colorScheme.error,
      AttendanceGroup.regular => const Color(0xFF2E7D32),
      _ => theme.colorScheme.outline,
    };
    return ListTile(
      key: Key('attendance-student-${r.userId}'),
      dense: true,
      leading: CircleAvatar(radius: 6, backgroundColor: color),
      title: Text(r.code, style: theme.textTheme.titleSmall),
      subtitle: Text(
        'Có mặt ${st.present} · Trễ ${st.late} · Có phép ${st.excused} · Vắng ${st.absent} / ${st.countedSessions} buổi',
      ),
      trailing: Text(
        _pct(st.rate),
        style: theme.textTheme.titleSmall?.copyWith(color: color),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(
        'Điểm danh · ${DemoDisplayNames.course(widget.cls.name)}',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
    ),
    body: FutureBuilder<(ClassAttendance, AttendanceSummary)>(
      future: _future,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return const Center(
            child: CircularProgressIndicator(key: Key('attendance-loading')),
          );
        }
        if (snap.hasError) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    apiErrorMessage(snap.error!),
                    key: const Key('attendance-error'),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton(
                    onPressed: _reload,
                    child: const Text('Thử lại'),
                  ),
                ],
              ),
            ),
          );
        }
        final (a, s) = snap.data!;
        final shown = [
          for (final r in s.students)
            if (r.group == _group) r,
        ];
        final rows = <Widget>[
          _overview(a, s),
          if (s.countedSessions > 0) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
              child: Wrap(
                spacing: 6,
                runSpacing: 4,
                children: [
                  for (final g in const [
                    AttendanceGroup.frequentAbsent,
                    AttendanceGroup.normal,
                    AttendanceGroup.regular,
                  ])
                    ChoiceChip(
                      key: Key('attendance-group-${g.code}'),
                      label: Text('${g.label} (${s.groups[g] ?? 0})'),
                      selected: _group == g,
                      onSelected: (_) => setState(() => _group = g),
                    ),
                ],
              ),
            ),
            if (shown.isEmpty)
              const Padding(
                padding: EdgeInsets.all(16),
                child: Text('Không có sinh viên nào trong nhóm này.'),
              )
            else
              for (final r in shown) _studentRow(r),
            const Divider(height: 24),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
              child: Text(
                'Các buổi học (${a.sessions.length})',
                style: Theme.of(context).textTheme.titleSmall,
              ),
            ),
          ],
          for (final x in a.sessions)
            ListTile(
              key: Key('session-${x.sessionId}'),
              leading: const Icon(Icons.event_available_outlined),
              title: Text(
                [viDate(x.date), ?x.startTime, ?x.title].join(' · '),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              subtitle: Text(
                'Có mặt ${x.present} · Trễ ${x.late} · Có phép ${x.excused} · Vắng ${x.absent} / ${x.roster}',
              ),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => AttendanceSessionView(
                    api: widget.api,
                    session: x,
                    cls: widget.cls,
                  ),
                ),
              ),
            ),
          const SizedBox(height: 24),
        ];
        return RefreshIndicator(
          onRefresh: () async => _reload(),
          child: ListView.builder(
            itemCount: rows.length,
            itemBuilder: (_, i) => rows[i],
          ),
        );
      },
    ),
  );
}

/// 01/12 — một buổi điểm danh, CHỈ XEM: số theo trạng thái và trạng thái từng sinh viên.
class AttendanceSessionView extends StatefulWidget {
  final ApiService api;
  final AppAttendanceSession session;
  final TeachingClass cls;
  const AttendanceSessionView({
    super.key,
    required this.api,
    required this.session,
    required this.cls,
  });

  @override
  State<AttendanceSessionView> createState() => _AttendanceSessionViewState();
}

class _AttendanceSessionViewState extends State<AttendanceSessionView> {
  final List<AttendanceRecord> _items = [];
  AttendanceCounts? _counts;
  AttendanceStatus? _filter;
  int _total = 0;
  bool _loading = false;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _load(reset: true);
  }

  Future<void> _load({bool reset = false}) async {
    if (_loading) return;
    setState(() {
      _loading = true;
      _error = null;
      if (reset) _items.clear();
    });
    try {
      final p = await widget.api.getAttendanceSession(
        widget.session.sessionId,
        status: _filter?.code,
        offset: _items.length,
        limit: 100,
      );
      if (!mounted) return;
      setState(() {
        _counts = p.counts;
        _total = p.total;
        _items.addAll(p.items);
      });
    } catch (e) {
      if (mounted) setState(() => _error = e);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = _counts;
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(
          [viDate(widget.session.date), ?widget.session.title].join(' · '),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ),
      body: ListView(
        key: const Key('attendance-session-view'),
        children: [
          if (c != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
              child: Text(
                'Có mặt ${c.present} · Đi trễ ${c.late} · Vắng có phép ${c.excused} · Vắng ${c.absent} / ${c.total}',
                style: theme.textTheme.titleSmall,
              ),
            ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Wrap(
              spacing: 6,
              children: [
                ChoiceChip(
                  label: const Text('Tất cả'),
                  selected: _filter == null,
                  onSelected: (_) {
                    _filter = null;
                    _load(reset: true);
                  },
                ),
                for (final s in AttendanceStatus.values)
                  ChoiceChip(
                    label: Text(s.label),
                    selected: _filter == s,
                    onSelected: (_) {
                      _filter = s;
                      _load(reset: true);
                    },
                  ),
              ],
            ),
          ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text(apiErrorMessage(_error!)),
            ),
          for (final r in _items)
            ListTile(
              dense: true,
              title: Text(r.code),
              trailing: Text(
                r.status?.label ?? 'Chưa ghi nhận',
                style: theme.textTheme.labelLarge?.copyWith(
                  color: r.status == AttendanceStatus.absent
                      ? theme.colorScheme.error
                      : null,
                ),
              ),
            ),
          if (_items.length < _total)
            Center(
              child: TextButton(
                onPressed: _loading ? null : () => _load(),
                child: const Text('Xem thêm'),
              ),
            ),
          if (_loading)
            const Padding(
              padding: EdgeInsets.all(16),
              child: Center(child: CircularProgressIndicator()),
            ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }
}

class _NewSession {
  final String date;
  final String? time, title;
  const _NewSession(this.date, this.time, this.title);
}

class _NewSessionDialog extends StatefulWidget {
  const _NewSessionDialog();
  @override
  State<_NewSessionDialog> createState() => _NewSessionDialogState();
}

class _NewSessionDialogState extends State<_NewSessionDialog> {
  DateTime _date = DateTime.now();
  TimeOfDay? _time;
  final _title = TextEditingController();

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  String _iso(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Tạo buổi điểm danh'),
    scrollable: true,
    content: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ListTile(
          key: const Key('new-session-date'),
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.event),
          title: Text('Ngày ${viDate(_iso(_date))}'),
          onTap: () async {
            final d = await showDatePicker(
              context: context,
              initialDate: _date,
              firstDate: DateTime(2024),
              lastDate: DateTime(2030),
            );
            if (d != null) setState(() => _date = d);
          },
        ),
        ListTile(
          key: const Key('new-session-time'),
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.schedule),
          title: Text(
            _time == null
                ? 'Giờ bắt đầu (tùy chọn)'
                : 'Giờ ${_time!.format(context)}',
          ),
          onTap: () async {
            final t = await showTimePicker(
              context: context,
              initialTime: _time ?? const TimeOfDay(hour: 7, minute: 0),
            );
            if (t != null) setState(() => _time = t);
          },
        ),
        TextField(
          key: const Key('new-session-title'),
          controller: _title,
          maxLength: 120,
          decoration: const InputDecoration(labelText: 'Tên buổi (tùy chọn)'),
        ),
        Text(
          'Giờ Việt Nam (Asia/Ho_Chi_Minh). Danh sách lớp được chụp lúc tạo buổi; mọi sinh viên bắt đầu ở "Chưa ghi nhận".',
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ],
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Hủy'),
      ),
      FilledButton(
        key: const Key('new-session-ok'),
        onPressed: () => Navigator.pop(
          context,
          _NewSession(
            _iso(_date),
            _time == null
                ? null
                : '${_time!.hour.toString().padLeft(2, '0')}:${_time!.minute.toString().padLeft(2, '0')}',
            _title.text.trim().isEmpty ? null : _title.text.trim(),
          ),
        ),
        child: const Text('Tạo'),
      ),
    ],
  );
}

// ------------------------------------------------------------------ giảng viên: ghi nhận một buổi

/// Tính lại số đếm khi có thay đổi chưa lưu: base = trạng thái máy chủ của các dòng đã sửa.
AttendanceCounts adjustCounts(
  AttendanceCounts server,
  Map<int, AttendanceStatus?> base,
  Map<int, AttendanceStatus?> pending,
) {
  final d = <AttendanceStatus?, int>{};
  pending.forEach((id, to) {
    final from = base[id];
    if (from == to) return;
    d[from] = (d[from] ?? 0) - 1;
    d[to] = (d[to] ?? 0) + 1;
  });
  int v(AttendanceStatus? s, int x) => x + (d[s] ?? 0);
  return AttendanceCounts(
    total: server.total,
    present: v(AttendanceStatus.present, server.present),
    late: v(AttendanceStatus.late, server.late),
    excused: v(AttendanceStatus.excused, server.excused),
    absent: v(AttendanceStatus.absent, server.absent),
    unmarked: v(null, server.unmarked),
  );
}

class AttendanceSessionScreen extends StatefulWidget {
  final ApiService api;
  final int sessionId;
  final TeachingClass cls;
  const AttendanceSessionScreen({
    super.key,
    required this.api,
    required this.sessionId,
    required this.cls,
  });

  static const pageSize = 100;

  @override
  State<AttendanceSessionScreen> createState() =>
      _AttendanceSessionScreenState();
}

class _AttendanceSessionScreenState extends State<AttendanceSessionScreen> {
  AppAttendanceSession? _session;
  AttendanceCounts _counts = const AttendanceCounts();
  int _drift = 0;
  final List<AttendanceRecord> _rows = [];
  int _total = 0;
  bool _loading = true, _busy = false;
  Object? _error;
  String _query = '';
  String? _status; // null | UNMARKED | PRESENT...
  int _seq = 0;
  Timer? _debounce;

  /// Thay đổi chưa lưu (userId → trạng thái mới) và trạng thái máy chủ của đúng các dòng đó.
  final Map<int, AttendanceStatus?> _pending = {};
  final Map<int, AttendanceStatus?> _base = {};

  /// requestId của lần lưu đang dở (giữ nguyên khi thử lại; đổi khi đã lưu xong).
  String? _saveRequest;

  /// 23/11 (C6): version của buổi khi bắt đầu có thay đổi chưa lưu. Lưu luôn gửi version này (không phải
  /// version mới nhận khi lọc/tải thêm), kèm trạng thái gốc từng SV ([_base]) để máy chủ đối chiếu từng người.
  int? _baseVersion;

  /// SV có thay đổi chưa lưu mà máy chủ vừa trả về trạng thái khác trạng thái gốc (đã bị sửa ở nơi khác).
  final Map<int, AttendanceStatus?> _changedElsewhere = {};

  @override
  void initState() {
    super.initState();
    _reload();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  Future<void> _reload() async {
    final seq = ++_seq;
    setState(() {
      _loading = true;
      _error = null;
      _rows.clear();
    });
    await _fetch(seq);
  }

  Future<void> _fetch(int seq) async {
    try {
      final p = await widget.api.getAttendanceSession(
        widget.sessionId,
        query: AppSettings.presentationMode.value ? null : _query,
        status: _status,
        offset: _rows.length,
        limit: AttendanceSessionScreen.pageSize,
      );
      if (!mounted || seq != _seq) return;
      setState(() {
        _session = p.session;
        _counts = p.counts;
        _drift = p.rosterAdded + p.rosterRemoved;
        _rows.addAll(p.items);
        _total = p.total;
        for (final r in p.items) {
          if (!_pending.containsKey(r.userId)) {
            // Dòng không có thay đổi: gốc = máy chủ.
            _base[r.userId] = r.status;
            _changedElsewhere.remove(r.userId);
          } else if (_pending[r.userId] == r.status) {
            // Nơi khác đã lưu đúng lựa chọn này: không còn là thay đổi.
            _pending.remove(r.userId);
            _base[r.userId] = r.status;
            _changedElsewhere.remove(r.userId);
          } else if (_base[r.userId] != r.status) {
            // Gốc KHÔNG đổi theo máy chủ (không âm thầm ghi đè); đánh dấu để giảng viên thấy.
            _changedElsewhere[r.userId] = r.status;
          }
        }
        if (_pending.isEmpty) _baseVersion = null;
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

  AttendanceStatus? _effective(AttendanceRecord r) =>
      _pending.containsKey(r.userId) ? _pending[r.userId] : r.status;

  void _mark(AttendanceRecord r, AttendanceStatus? s) {
    setState(() {
      if (_pending.isEmpty) _baseVersion = _session?.version;
      _base.putIfAbsent(r.userId, () => r.status);
      if (_base[r.userId] == s) {
        _pending.remove(r.userId);
      } else {
        _pending[r.userId] = s;
      }
      if (_pending.isEmpty) _baseVersion = null;
      _saveRequest = null;
    });
  }

  void _snack(String text) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  Future<String?> _askReason(String title) => showTextInputDialog(
    context,
    title: title,
    label: 'Lý do',
    confirm: 'Xác nhận',
    maxLength: 300,
    fieldKey: const Key('reason-field'),
    confirmKey: const Key('reason-ok'),
  );

  /// Xung đột phiên bản: tải lại trạng thái máy chủ, giữ thay đổi của người dùng để đối chiếu.
  Future<void> _conflict() async {
    final keep = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (d) => AlertDialog(
        title: const Text('Buổi vừa được thay đổi ở nơi khác'),
        content: Text(
          'Buổi này vừa được cập nhật ở nơi khác. Tải lại để đối chiếu. '
          '${_pending.length} thay đổi của bạn chưa được lưu.',
        ),
        actions: [
          TextButton(
            key: const Key('conflict-discard'),
            onPressed: () => Navigator.pop(d, false),
            child: const Text('Bỏ thay đổi của tôi'),
          ),
          FilledButton(
            key: const Key('conflict-keep'),
            onPressed: () => Navigator.pop(d, true),
            child: const Text('Tải lại, giữ thay đổi'),
          ),
        ],
      ),
    );
    if (!mounted) return;
    if (keep != true) {
      _pending.clear();
      _base.clear();
      _changedElsewhere.clear();
      _baseVersion = null;
    }
    // Giữ: thay đổi giữ nguyên gốc và version gốc; lần lưu sau đối chiếu từng SV, không ghi đè.
    _saveRequest = null;
    await _reload();
  }

  /// MARK_CONFLICT: máy chủ chưa ghi gì. Giảng viên chọn cho từng SV bị sửa ở nơi khác (mặc định giữ kết
  /// quả đã lưu ở nơi khác); các thay đổi không xung đột được lưu tiếp.
  Future<void> _resolveMarkConflicts(ApiException e) async {
    final raw = e.details['conflicts'];
    final list = raw is List ? raw.whereType<Map>().toList() : const <Map>[];
    final current = e.details['currentVersion'];
    String who(int id) {
      for (final r in _rows) {
        if (r.userId == id) return r.code;
      }
      return 'Sinh viên (ID LMS $id)';
    }

    String label(Object? code) =>
        AttendanceStatus.parse(code)?.label ?? 'Chưa ghi nhận';
    final useMine = <int>{};
    final decided = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (d) => StatefulBuilder(
        builder: (d, set) => AlertDialog(
          key: const Key('mark-conflict-dialog'),
          title: Text('${list.length} sinh viên vừa được ghi nhận ở nơi khác'),
          content: SizedBox(
            width: double.maxFinite,
            child: ListView(
              shrinkWrap: true,
              children: [
                const Text(
                  'Chưa lưu gì. Với từng sinh viên, chọn giữ kết quả đã lưu ở nơi khác '
                  'hay dùng lựa chọn của bạn. Các thay đổi khác của bạn sẽ được lưu tiếp.',
                ),
                const SizedBox(height: 8),
                for (final c in list)
                  SwitchListTile(
                    key: Key('conflict-mine-${c['userId']}'),
                    contentPadding: EdgeInsets.zero,
                    title: Text(who((c['userId'] as num).toInt())),
                    subtitle: Text(
                      'Nơi khác đã lưu: ${label(c['current'])}\n'
                      'Bạn chọn: ${label(c['mine'])}',
                    ),
                    value: useMine.contains((c['userId'] as num).toInt()),
                    onChanged: (v) => set(() {
                      final id = (c['userId'] as num).toInt();
                      v ? useMine.add(id) : useMine.remove(id);
                    }),
                  ),
                const Text('Bật = dùng lựa chọn của bạn.'),
              ],
            ),
          ),
          actions: [
            TextButton(
              key: const Key('conflict-later'),
              onPressed: () => Navigator.pop(d, false),
              child: const Text('Để sau'),
            ),
            FilledButton(
              key: const Key('conflict-apply'),
              onPressed: () => Navigator.pop(d, true),
              child: const Text('Áp dụng và lưu'),
            ),
          ],
        ),
      ),
    );
    if (!mounted || decided != true) return;
    setState(() {
      for (final c in list) {
        final id = (c['userId'] as num).toInt();
        final theirs = AttendanceStatus.parse(c['current']);
        if (useMine.contains(id)) {
          // Quyết định có hiểu biết: gốc = kết quả nơi khác, vẫn được đối chiếu nếu lại bị đổi.
          _base[id] = theirs;
        } else {
          _pending.remove(id);
          _base[id] = theirs;
        }
        _changedElsewhere.remove(id);
      }
      if (current is num) _baseVersion = current.toInt();
      if (_pending.isEmpty) _baseVersion = null;
      _saveRequest = null;
    });
    if (_pending.isEmpty) {
      _snack('Đã giữ kết quả đã lưu ở nơi khác');
      await _reload();
    } else {
      await _save();
    }
  }

  /// Lưu các thay đổi; true khi máy chủ đã nhận (hoặc không có gì để lưu).
  Future<bool> _save() async {
    final s = _session;
    if (s == null || _pending.isEmpty) return true;
    String? reason;
    if (s.finalised) {
      reason = await _askReason('Sửa buổi đã chốt');
      if (reason == null) return false;
    }
    setState(() => _busy = true);
    _saveRequest ??= newRequestId();
    try {
      final w = await widget.api.saveAttendanceMarks(
        widget.sessionId,
        requestId: _saveRequest!,
        // Version mà các thay đổi được tạo từ đó, không phải version vừa nhận khi lọc/tải thêm.
        version: _baseVersion ?? s.version,
        marks: Map.of(_pending),
        reason: reason,
        expected: {for (final id in _pending.keys) id: _base[id]},
      );
      if (!mounted) return true;
      setState(() {
        _session = w.session;
        _counts = w.counts;
        _pending.clear();
        _base.clear();
        _changedElsewhere.clear();
        _baseVersion = null;
        _saveRequest = null;
        _busy = false;
      });
      _snack(
        w.replayed
            ? 'Đã lưu (yêu cầu trước đó đã được ghi)'
            : 'Đã lưu ${w.changed} thay đổi',
      );
      await _reload();
      return true;
    } on ApiException catch (e) {
      if (!mounted) return false;
      setState(() => _busy = false);
      if (e.code == 'MARK_CONFLICT') {
        await _resolveMarkConflicts(e);
      } else if (e.code == 'VERSION_CONFLICT') {
        await _conflict();
      } else if (e.code == 'REASON_REQUIRED') {
        // Buổi vừa được chốt ở nơi khác: tải lại (giữ thay đổi); lần lưu sau sẽ hỏi lý do.
        _snack('Buổi vừa được chốt ở nơi khác. Lưu lại để nhập lý do sửa.');
        _saveRequest = null;
        await _reload();
      } else {
        _snack('Chưa lưu: ${e.message}');
      }
      return false;
    } catch (e) {
      if (!mounted) return false;
      setState(() => _busy = false);
      _snack('Chưa lưu: ${apiErrorMessage(e)}');
      return false;
    }
  }

  Future<void> _finalize() async {
    if (!await _save()) return;
    final s = _session;
    if (s == null || !s.draft || !mounted) return;
    var allow = false;
    if (_counts.unmarked > 0) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (d) => AlertDialog(
          title: Text('Còn ${_counts.unmarked} sinh viên chưa ghi nhận'),
          content: const Text(
            'Chốt buổi vẫn giữ các sinh viên này ở "Chưa ghi nhận": không tính là vắng và không vào tỷ lệ có mặt.',
          ),
          actions: [
            TextButton(
              key: const Key('finalize-back'),
              onPressed: () => Navigator.pop(d, false),
              child: const Text('Ghi tiếp'),
            ),
            FilledButton(
              key: const Key('finalize-anyway'),
              onPressed: () => Navigator.pop(d, true),
              child: const Text('Chốt, giữ chưa ghi nhận'),
            ),
          ],
        ),
      );
      if (ok != true) return;
      allow = true;
    }
    await _write(
      (rid) => widget.api.finalizeAttendance(
        widget.sessionId,
        requestId: rid,
        version: s.version,
        allowUnmarked: allow,
      ),
      'Đã chốt buổi',
    );
  }

  Future<void> _bulk() async {
    final s = _session;
    if (s == null) return;
    if (_pending.isNotEmpty && !await _save()) return;
    if (!mounted) return;
    final n = _counts.unmarked;
    if (n == 0) {
      _snack('Không còn sinh viên chưa ghi nhận');
      return;
    }
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('Đánh dấu hàng loạt'),
        content: Text(
          'Đặt "Có mặt" cho $n sinh viên còn "Chưa ghi nhận" của CẢ buổi (không chỉ các dòng đang hiện '
          'hay bộ lọc). Các sinh viên đã ghi nhận giữ nguyên. Vẫn sửa được từng người trước khi chốt.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(d, false),
            child: const Text('Quay lại'),
          ),
          FilledButton(
            key: const Key('bulk-ok'),
            onPressed: () => Navigator.pop(d, true),
            child: Text('Đặt Có mặt cho $n SV'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await _write(
      (rid) => widget.api.bulkMarkUnmarked(
        widget.sessionId,
        requestId: rid,
        version: _session!.version,
        status: AttendanceStatus.present,
      ),
      'Đã đánh dấu $n sinh viên',
    );
  }

  Future<void> _cancelSession() async {
    final s = _session;
    if (s == null) return;
    final reason = await _askReason('Hủy buổi (không tính vào thống kê)');
    if (reason == null) return;
    await _write(
      (rid) => widget.api.cancelAttendance(
        widget.sessionId,
        requestId: rid,
        version: s.version,
        reason: reason,
      ),
      'Đã hủy buổi',
    );
  }

  Future<void> _write(
    Future<AttendanceWrite> Function(String requestId) call,
    String done,
  ) async {
    setState(() => _busy = true);
    final rid = newRequestId();
    try {
      AttendanceWrite w;
      try {
        w = await call(rid);
      } on ApiException catch (e) {
        // Mất kết nối giữa chừng: thử lại MỘT lần với cùng requestId (máy chủ trả lại kết quả cũ nếu đã ghi).
        if (e.statusCode != null) rethrow;
        w = await call(rid);
      }
      if (!mounted) return;
      setState(() {
        _session = w.session;
        _counts = w.counts;
        _busy = false;
      });
      _snack(done);
      await _reload();
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      if (e.code == 'VERSION_CONFLICT') {
        await _conflict();
      } else {
        _snack('Chưa thực hiện: ${e.message}');
      }
    }
  }

  Future<void> _audit() async {
    List<AuditEntry> list;
    try {
      list = await widget.api.getAttendanceAudit(widget.sessionId);
    } catch (e) {
      _snack(apiErrorMessage(e));
      return;
    }
    if (!mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (_) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.6,
        builder: (context, controller) => ListView.builder(
          key: const Key('audit-list'),
          controller: controller,
          itemCount: list.length,
          itemBuilder: (context, i) {
            final a = list[i];
            final at = DateTime.tryParse(a.at)?.toLocal();
            return ListTile(
              title: Text(
                '${a.actionLabel} · ${a.byMe ? 'Bạn' : 'Giảng viên khác'}',
              ),
              subtitle: Text(
                [
                  if (at != null)
                    '${at.day.toString().padLeft(2, '0')}/${at.month.toString().padLeft(2, '0')} ${at.hour.toString().padLeft(2, '0')}:${at.minute.toString().padLeft(2, '0')}',
                  if (a.reason != null) 'Lý do: ${a.reason}',
                  if (a.changes.isNotEmpty) '${a.changes.length} thay đổi',
                  for (final c in a.changes.take(5))
                    '${c.code}: ${AttendanceStatus.parse(c.before)?.label ?? 'Chưa ghi nhận'} → ${AttendanceStatus.parse(c.after)?.label ?? 'Chưa ghi nhận'}',
                ].join('\n'),
              ),
            );
          },
        ),
      ),
    );
  }

  Future<bool> _confirmLeave() async {
    if (_pending.isEmpty) return true;
    final leave = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: Text('${_pending.length} thay đổi chưa lưu'),
        content: const Text('Rời màn này sẽ bỏ các thay đổi chưa lưu.'),
        actions: [
          TextButton(
            key: const Key('leave-stay'),
            onPressed: () => Navigator.pop(d, false),
            child: const Text('Ở lại'),
          ),
          TextButton(
            key: const Key('leave-discard'),
            onPressed: () => Navigator.pop(d, true),
            child: const Text('Bỏ thay đổi'),
          ),
        ],
      ),
    );
    return leave == true;
  }

  @override
  Widget build(BuildContext context) {
    final s = _session;
    final counts = adjustCounts(_counts, _base, _pending);
    final theme = Theme.of(context);
    final presenting = AppSettings.presentationMode.value;
    final editable = s != null && !s.cancelled;
    return PopScope(
      canPop: _pending.isEmpty,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        if (await _confirmLeave() && context.mounted) {
          _pending.clear();
          Navigator.of(context).pop();
        }
      },
      child: Scaffold(
        appBar: AppBar(
          // Always show which class and which session is being marked.
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                s == null
                    ? 'Buổi điểm danh'
                    : [
                        'Buổi ${viDate(s.date)}',
                        ?s.startTime,
                        ?s.title,
                      ].join(' · '),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              Text(
                DemoDisplayNames.course(widget.cls.name),
                key: const Key('session-class-name'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
          actions: [
            PopupMenuButton<String>(
              key: const Key('session-menu'),
              onSelected: (v) => switch (v) {
                'bulk' => _bulk(),
                'cancel' => _cancelSession(),
                _ => _audit(),
              },
              itemBuilder: (_) => [
                if (s != null && s.draft)
                  const PopupMenuItem(
                    value: 'bulk',
                    child: Text('Đặt "Có mặt" cho mọi SV chưa ghi nhận'),
                  ),
                if (s != null && !s.cancelled)
                  const PopupMenuItem(value: 'cancel', child: Text('Hủy buổi')),
                const PopupMenuItem(
                  value: 'audit',
                  child: Text('Lịch sử thay đổi'),
                ),
              ],
            ),
          ],
        ),
        body: Column(
          children: [
            if (s != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      [
                        s.statusLabel,
                        ?s.title,
                        if (s.isTest) 'Dữ liệu thử',
                        if (s.future) 'Buổi chưa tới (chưa tính thống kê)',
                      ].join(' · '),
                      key: const Key('session-status'),
                      style: theme.textTheme.titleSmall,
                    ),
                    if (_drift > 0)
                      Text(
                        'Danh sách lớp đã thay đổi sau khi tạo buổi; buổi này giữ danh sách lúc tạo.',
                        style: theme.textTheme.bodySmall,
                      ),
                    const SizedBox(height: 4),
                    Text(
                      'Có mặt ${counts.present} · Trễ ${counts.late} · Có phép ${counts.excused} · Vắng ${counts.absent} · '
                      'Chưa ghi nhận ${counts.unmarked} / ${counts.total}',
                      key: const Key('session-counts'),
                      style: theme.textTheme.bodyMedium,
                    ),
                  ],
                ),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: TextField(
                key: const Key('session-search'),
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
                  _debounce = Timer(const Duration(milliseconds: 350), () {
                    _query = v.trim();
                    _reload();
                  });
                },
              ),
            ),
            SizedBox(
              height: 48,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                children: [
                  for (final (code, label) in [
                    (null, 'Tất cả'),
                    ('UNMARKED', 'Chưa ghi nhận'),
                    for (final st in AttendanceStatus.values)
                      (st.code, st.label),
                  ])
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: ChoiceChip(
                        key: Key('session-filter-${code ?? 'all'}'),
                        label: Text(label),
                        selected: _status == code,
                        onSelected: (_) {
                          _status = code;
                          _reload();
                        },
                      ),
                    ),
                ],
              ),
            ),
            Expanded(child: _list(editable)),
          ],
        ),
        bottomNavigationBar: s == null || s.cancelled
            ? null
            : SafeArea(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 6, 12, 8),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          _pending.isEmpty
                              ? 'Đã lưu'
                              : 'Chưa lưu: ${_pending.length} thay đổi',
                          key: const Key('session-dirty'),
                          style: theme.textTheme.bodySmall?.copyWith(
                            fontWeight: _pending.isEmpty
                                ? null
                                : FontWeight.w700,
                          ),
                        ),
                      ),
                      OutlinedButton(
                        key: const Key('session-save'),
                        onPressed: _busy || _pending.isEmpty ? null : _save,
                        child: Text(s.finalised ? 'Lưu sửa' : 'Lưu nháp'),
                      ),
                      if (s.draft) ...[
                        const SizedBox(width: 8),
                        FilledButton(
                          key: const Key('session-finalize'),
                          onPressed: _busy ? null : _finalize,
                          child: const Text('Chốt'),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
      ),
    );
  }

  Widget _list(bool editable) {
    if (_loading && _rows.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null && _rows.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(apiErrorMessage(_error!), key: const Key('session-error')),
            const SizedBox(height: 8),
            OutlinedButton(onPressed: _reload, child: const Text('Thử lại')),
          ],
        ),
      );
    }
    final more = _rows.length < _total;
    return ListView.builder(
      key: const PageStorageKey('session-rows'),
      itemCount: _rows.length + 1,
      itemBuilder: (context, i) {
        if (i == _rows.length) {
          if (_rows.isEmpty) {
            return const EmptyState('Không có sinh viên khớp bộ lọc');
          }
          if (!more) return const SizedBox(height: 24);
          return Padding(
            padding: const EdgeInsets.all(12),
            child: OutlinedButton(
              key: const Key('session-more'),
              onPressed: _loading
                  ? null
                  : () {
                      setState(() => _loading = true);
                      _fetch(_seq);
                    },
              child: Text('Tải thêm (${_total - _rows.length})'),
            ),
          );
        }
        final r = _rows[i];
        return AttendanceRow(
          record: r,
          status: _effective(r),
          changedElsewhere: _changedElsewhere.containsKey(r.userId)
              ? (_changedElsewhere[r.userId]?.label ?? 'Chưa ghi nhận')
              : null,
          changed: _pending.containsKey(r.userId),
          enabled: editable && !_busy,
          onChanged: (s) => _mark(r, s),
        );
      },
    );
  }
}

/// Một dòng ghi nhận: MSSV + 4 lựa chọn (chạm lại lựa chọn đang chọn để về "Chưa ghi nhận").
class AttendanceRow extends StatelessWidget {
  final AttendanceRecord record;
  final AttendanceStatus? status;
  final bool changed, enabled;
  final ValueChanged<AttendanceStatus?> onChanged;

  /// Nhãn trạng thái mà nơi khác vừa lưu cho SV đang có thay đổi chưa lưu (null = không có).
  final String? changedElsewhere;
  const AttendanceRow({
    super.key,
    required this.record,
    required this.status,
    required this.onChanged,
    this.changed = false,
    this.enabled = true,
    this.changedElsewhere,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      key: Key('mark-${record.userId}'),
      padding: const EdgeInsets.fromLTRB(16, 6, 12, 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${record.code} · ${status?.label ?? 'Chưa ghi nhận'}${changed ? ' (chưa lưu)' : ''}',
            style: theme.textTheme.bodyMedium?.copyWith(
              fontWeight: changed ? FontWeight.w700 : null,
            ),
          ),
          if (changedElsewhere != null)
            Text(
              'Nơi khác vừa lưu: $changedElsewhere — sẽ hỏi bạn khi lưu',
              key: Key('elsewhere-${record.userId}'),
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.error,
              ),
            ),
          Wrap(
            spacing: 6,
            runSpacing: 2,
            children: [
              for (final s in AttendanceStatus.values)
                ChoiceChip(
                  key: Key('mark-${record.userId}-${s.code}'),
                  visualDensity: VisualDensity.compact,
                  label: Text(s.label),
                  selected: status == s,
                  onSelected: enabled
                      ? (_) => onChanged(status == s ? null : s)
                      : null,
                ),
            ],
          ),
        ],
      ),
    );
  }
}

// ------------------------------------------------------------------ sinh viên: điểm danh của mình

/// Điểm danh của chính sinh viên ở một lớp: hai khối tách biệt (LMS chỉ đọc, buổi đã chốt trên ứng dụng).
/// Tải một lần (không gọi lại mỗi lần dựng), có Thử lại khi lỗi.
class MyCourseAttendanceView extends StatefulWidget {
  final ApiService api;
  final int courseId;

  /// false: màn đã hiện phần LMS, chỉ hiện phần trên ứng dụng.
  final bool showLms;
  const MyCourseAttendanceView({
    super.key,
    required this.api,
    required this.courseId,
    this.showLms = true,
  });

  @override
  State<MyCourseAttendanceView> createState() => _MyCourseAttendanceViewState();
}

class _MyCourseAttendanceViewState extends State<MyCourseAttendanceView> {
  late Future<MyAttendance> _future = widget.api.getMyAttendance();

  @override
  Widget build(BuildContext context) => FutureBuilder<MyAttendance>(
    future: _future,
    builder: (context, snap) {
      if (snap.connectionState != ConnectionState.done) {
        return const Padding(
          padding: EdgeInsets.all(24),
          child: Center(child: CircularProgressIndicator()),
        );
      }
      if (snap.hasError) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _Info('Điểm danh', [
              apiErrorMessage(snap.error!),
            ], boxKey: const Key('my-attendance-error')),
            Align(
              alignment: Alignment.centerLeft,
              child: OutlinedButton.icon(
                onPressed: () => setState(() {
                  _future = widget.api.getMyAttendance();
                }),
                icon: const Icon(Icons.refresh),
                label: const Text('Thử lại'),
              ),
            ),
          ],
        );
      }
      final all = snap.data!;
      return MyCourseAttendanceBody(
        course: all.forCourse(widget.courseId),
        appAvailable: all.appAvailable,
        testData: all.testData,
        showLms: widget.showLms,
      );
    },
  );
}

/// Nội dung điểm danh của một lớp (thuần, dữ liệu đã tải).
class MyCourseAttendanceBody extends StatelessWidget {
  final MyCourseAttendance? course;
  final bool appAvailable, testData, showLms;
  const MyCourseAttendanceBody({
    super.key,
    required this.course,
    required this.appAvailable,
    required this.testData,
    this.showLms = false,
  });

  @override
  Widget build(BuildContext context) {
    final c = course;
    final lms = c?.lms;
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (showLms)
          _Info(
            'Trên LMS (chỉ đọc)',
            lms != null && lms.percent != null
                ? [
                    'Điểm chuyên cần từ LMS: ${lms.percent!.toStringAsFixed(1).replaceAll('.', ',')}%'
                        '${lms.itemName == null ? '' : ' (${lms.itemName})'}.',
                    'Không phải số buổi hay tỷ lệ có mặt. ${lms.source}',
                  ]
                : ['LMS chưa có dữ liệu điểm danh của bạn ở học phần này.'],
            boxKey: const Key('my-attendance-lms'),
          ),
        if (appAvailable)
          _Info(
            'Chuyên cần',
            c == null || c.sessions.isEmpty
                ? ['Học phần chưa có buổi điểm danh.']
                : [
                    'Tỷ lệ có mặt ${rateText(c.stats ?? const AttendanceStats())} trên ${c.stats?.countedSessions ?? 0} buổi.',
                    'Có mặt ${c.stats?.present ?? 0} · Đi trễ ${c.stats?.late ?? 0} · Vắng có phép ${c.stats?.excused ?? 0} · Vắng ${c.stats?.absent ?? 0}',
                  ],
            boxKey: const Key('my-attendance-app'),
          )
        else
          const _Info('Chuyên cần', [
            'Chưa có dữ liệu điểm danh.',
          ], boxKey: Key('my-attendance-app-off')),
        if (c != null)
          for (final s in c.sessions)
            ListTile(
              key: Key('my-session-${s.sessionId}'),
              dense: true,
              title: Text([viDate(s.date), ?s.startTime, ?s.title].join(' · ')),
              trailing: Text(
                s.status?.label ?? 'Chưa ghi nhận',
                style: theme.textTheme.labelLarge,
              ),
              subtitle: s.counted
                  ? null
                  : const Text('Buổi chưa tới, chưa tính'),
            ),
      ],
    );
  }
}

/// Điểm danh của tất cả lớp có dữ liệu, kể cả lớp không có trong danh sách Học phần (lớp chỉ có ghi danh).
class MyAttendanceScreen extends StatefulWidget {
  final ApiService api;
  const MyAttendanceScreen({super.key, required this.api});

  @override
  State<MyAttendanceScreen> createState() => _MyAttendanceScreenState();
}

class _MyAttendanceScreenState extends State<MyAttendanceScreen> {
  late Future<MyAttendance> _future = widget.api.getMyAttendance();

  Future<void> _refresh() async {
    setState(() {
      _future = widget.api.getMyAttendance();
    });
    try {
      await _future;
    } catch (_) {
      // shown by the builder
    }
  }

  static String summary(MyCourseAttendance c, bool appAvailable) {
    final lms = c.lms?.percent;
    return [
      if (lms != null)
        'LMS: điểm chuyên cần ${lms.toStringAsFixed(1).replaceAll('.', ',')}%',
      if (appAvailable)
        c.sessions.isEmpty
            ? 'Ứng dụng: chưa có buổi'
            : 'Ứng dụng: có mặt ${rateText(c.stats ?? const AttendanceStats())}, ${c.sessions.length} buổi',
    ].join(' · ');
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Điểm danh')),
    body: RefreshIndicator(
      onRefresh: _refresh,
      child: FutureBuilder<MyAttendance>(
        future: _future,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snap.hasError) {
            return ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16),
              children: [CourseLoadError(onRetry: _refresh)],
            );
          }
          final all = snap.data!;
          return ListView(
            key: const Key('my-attendance-list'),
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(16),
            children: [
              if (all.testData)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(
                    'Điểm danh trên ứng dụng đang dùng dữ liệu thử.',
                    key: const Key('my-attendance-test-data'),
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
              if (all.courses.isEmpty)
                const EmptyState(
                  'Chưa có dữ liệu điểm danh',
                  subtitle:
                      'Điểm chuyên cần LMS và buổi giảng viên đã chốt trên ứng dụng sẽ hiện ở đây.',
                )
              else
                for (final c in all.courses)
                  Card(
                    key: Key('my-attendance-course-${c.courseId}'),
                    child: ExpansionTile(
                      // Own storage slot: never shares the list's saved scroll offset.
                      key: PageStorageKey('my-attendance-tile-${c.courseId}'),
                      title: Text(DemoDisplayNames.course(c.courseName)),
                      subtitle: Text(summary(c, all.appAvailable)),
                      childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                      children: [
                        MyCourseAttendanceBody(
                          course: c,
                          appAvailable: all.appAvailable,
                          testData: all.testData,
                        ),
                      ],
                    ),
                  ),
            ],
          );
        },
      ),
    ),
  );
}
