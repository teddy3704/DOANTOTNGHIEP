import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:lms_mobile_app/core/data_profile.dart';
import 'package:lms_mobile_app/core/reminder_templates.dart';
import 'package:lms_mobile_app/models/portal.dart';

/// Rà 14/11 theo docs/THUAT_NGU_GIAO_DIEN.md: các màn chính của bản gọn dùng một tên cho mỗi thứ, không viết tắt.
/// Quét chuỗi hiển thị (chuỗi trong dấu nháy đơn, bỏ dòng chú thích) của các tệp màn chính.
void main() {
  const files = [
    'lib/screens/gon/student_gon.dart',
    'lib/screens/gon/teacher_gon.dart',
    'lib/screens/gon/teacher_analytics_gon.dart',
    'lib/screens/teacher/quiz_insights_section.dart',
    'lib/screens/gon/term_section.dart',
    'lib/screens/gon/notification_bell.dart',
    'lib/screens/student/grade_forecast_screen.dart',
    'lib/screens/student/portal/gpa_simulation_tab.dart',
    'lib/widgets/why_level.dart',
    'lib/widgets/learning_health_widgets.dart',
    'lib/widgets/screen_intro.dart',
    'lib/screens/teacher/class_forecast_section.dart',
    'lib/screens/teacher/advisor_class_screen.dart',
    'lib/core/reminder_templates.dart',
    // 14/11: chuỗi "1 khóa Xanh" ở Tổng quan nằm trong model, không trong màn.
    'lib/models/learning_health.dart',
    'lib/models/teacher_support.dart',
    'lib/models/class_forecast.dart',
    'lib/models/student_terms.dart',
  ];
  // "học phần", không "khóa"/"khóa học"; "GPA", không "ĐTB"/"TB"/"TL"; "tín chỉ", không "TC";
  // "môn" chỉ trong "qua môn"; dòng "Khác LMS" nói "LMS", không "Moodle".
  final banned = <String, RegExp>{
    'khóa': RegExp(r'(^|[^\p{L}])[Kk]hóa([^\p{L}]|$)', unicode: true),
    'ĐTB': RegExp('ĐTB'),
    'TB': RegExp(r'\bTB\b'),
    'TL': RegExp(r'\bTL\b'),
    'TC': RegExp(r'\bTC\b'),
    'GV': RegExp(r'\bGV\b'),
    'môn (ngoài "qua môn")': RegExp(
      r'(^|[^\p{L}])(?<![Qq]ua )môn([^\p{L}]|$)',
      unicode: true,
    ),
    'Moodle': RegExp('Moodle'),
  };
  final literal = RegExp(r"'([^']*)'");

  for (final f in files) {
    test('thuật ngữ thống nhất, không viết tắt: $f', () {
      final hits = <String>[];
      final lines = File(f).readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        final line = lines[i].trim();
        if (line.startsWith('//')) continue;
        for (final m in literal.allMatches(lines[i])) {
          final text = m.group(1)!;
          banned.forEach((name, re) {
            if (re.hasMatch(text)) {
              hits.add('${i + 1}: "$name" trong \'$text\'');
            }
          });
        }
      }
      expect(hits, isEmpty, reason: hits.join('\n'));
    });
  }

  group('chuỗi đã sửa ngày 14/11', () {
    test('lời nhắc soạn sẵn nói "học phần" và "lớp trên LMS"', () {
      final t = reminderTemplates(
        const ReminderFacts(
          name: 'SV 01',
          courseName: 'Mobile',
          inactiveDays: 9,
        ),
      );
      expect(t.first.title, 'Đã 9 ngày em chưa vào lớp trên LMS');
      expect(t.first.message, contains('học phần "Mobile"'));
      expect(
        t.last.message,
        contains('Em hãy vào lớp trên LMS để cập nhật bài'),
      );
      final noName = reminderTemplates(const ReminderFacts(name: 'SV 02'));
      expect(noName.single.message, contains('chưa theo kịp học phần.'));
    });

    test(
      'dữ liệu thật: tiêu đề "chưa vào lớp trên LMS" đổi thành "chưa nộp bài"',
      () {
        DataProfile.set('real');
        addTearDown(DataProfile.reset);
        expect(
          DataProfile.tt('Đã 9 ngày em chưa vào lớp trên LMS'),
          'Đã 9 ngày em chưa nộp bài hoặc làm bài kiểm tra',
        );
        expect(
          DataProfile.learningHealthIntro,
          contains('các lớp đang học (mở từ 15/07/2026, chưa kết thúc)'),
        );
      },
    );

    test('lớp cố vấn: cờ GPA thấp không viết tắt', () {
      expect(AdvisorFlag.lowGpa.label, 'GPA < 2,0');
    });
  });
}
