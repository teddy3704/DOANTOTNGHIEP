import '../core/data_clock.dart';

/// 27/11 (C3) — hoạt động trên LMS từ nhật ký (chỉ số tham khảo, không tính vào mức cảnh báo).
/// available = false: máy chủ không có dữ liệu nhật ký (CSDL v3) → ứng dụng không hiện gì.
class LmsActivity {
  final bool available, hasData;
  final DateTime? asOf, lastAccess;
  final int? daysSinceLastAccess, activeDays14, resourceViews, assignmentViews;
  final List<(DateTime, int)> weekly;

  /// 01/12: những ngày có hoạt động (giảng viên chạm một cột tuần để xem chi tiết).
  final List<LmsDay> daily;
  final List<String> groups;
  final String note;

  const LmsActivity({
    this.available = false,
    this.hasData = false,
    this.asOf,
    this.lastAccess,
    this.daysSinceLastAccess,
    this.activeDays14,
    this.resourceViews,
    this.assignmentViews,
    this.weekly = const [],
    this.daily = const [],
    this.groups = const [],
    this.note = '',
  });

  factory LmsActivity.fromJson(Map<String, dynamic> j) => LmsActivity(
    available: j['available'] == true,
    hasData: j['hasData'] == true,
    asOf: _date(j['asOf']),
    lastAccess: _date(j['lastAccess']),
    daysSinceLastAccess: _int(j['daysSinceLastAccess']),
    activeDays14: _int(j['activeDays14']),
    resourceViews: _int(j['resourceViews']),
    assignmentViews: _int(j['assignmentViews']),
    weekly: [
      for (final w in (j['weekly'] is List ? j['weekly'] as List : const []))
        if (w is Map && _date(w['weekStart']) != null)
          (_date(w['weekStart'])!, _int(w['events']) ?? 0),
    ],
    daily: [
      for (final d in (j['daily'] is List ? j['daily'] as List : const []))
        if (d is Map && _date(d['date']) != null)
          LmsDay(
            date: _date(d['date'])!,
            events: _int(d['events']) ?? 0,
            firstAt: d['firstAt']?.toString(),
            lastAt: d['lastAt']?.toString(),
          ),
    ],
    groups: [
      for (final g in (j['groups'] is List ? j['groups'] as List : const []))
        if (g is String && g.trim().isNotEmpty) g,
    ],
    note: j['note']?.toString() ?? '',
  );
}

/// Một ngày có hoạt động: số thao tác và giờ thao tác đầu/cuối (giờ Việt Nam, "HH:mm").
class LmsDay {
  final DateTime date;
  final int events;
  final String? firstAt, lastAt;
  const LmsDay({
    required this.date,
    required this.events,
    this.firstAt,
    this.lastAt,
  });
}

/// Tổng hợp một lớp: số SV không vào học phần từ [inactiveDays] ngày trở lên (tính tới ngày xuất dữ liệu).
class ClassLmsActivity {
  final bool available, hasGroups;
  final DateTime? asOf;
  final int students, noData, inactive, inactiveDays;
  final String note;
  const ClassLmsActivity({
    this.available = false,
    this.hasGroups = false,
    this.asOf,
    this.students = 0,
    this.noData = 0,
    this.inactive = 0,
    this.inactiveDays = 14,
    this.note = '',
  });
  factory ClassLmsActivity.fromJson(Map<String, dynamic> j) => ClassLmsActivity(
    available: j['available'] == true,
    hasGroups: j['hasGroups'] == true,
    asOf: _date(j['asOf']),
    students: _int(j['students']) ?? 0,
    noData: _int(j['noData']) ?? 0,
    inactive: _int(j['inactive']) ?? 0,
    inactiveDays: _int(j['inactiveDays']) ?? 14,
    note: j['note']?.toString() ?? '',
  );
}

DateTime? _date(Object? v) => v is String ? DateTime.tryParse(v) : null;
int? _int(Object? v) => v is num ? v.toInt() : null;

/// "Tính đến ngày xuất dữ liệu 12/11/2026" — các chỉ số từ nhật ký dừng ở ngày xuất, không phải hôm nay.
/// 28/11 (P1): khi máy chủ gửi mốc dữ liệu thì dùng đúng một câu chung "Số liệu tính đến dd/MM/yyyy HH:mm".
String lmsAsOfText(DateTime? asOf) =>
    DataClock.label ??
    (asOf == null
        ? 'Tính đến ngày xuất dữ liệu'
        : 'Tính đến ngày xuất dữ liệu ${asOf.day.toString().padLeft(2, '0')}/'
              '${asOf.month.toString().padLeft(2, '0')}/${asOf.year}');

String lmsDaysAgo(int days) => days <= 0 ? 'trong ngày' : '$days ngày trước';
