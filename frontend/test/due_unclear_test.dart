// 24/11: việc có hạn trên LMS trước ngày mở lớp (task_status due_unclear — lớp sao chép từ lớp cũ, giữ hạn cũ).
// Vẫn hiện (không mất việc), nhưng không phải "Quá hạn", không vào ưu tiên/sắp hạn, có nhóm và câu giải thích riêng.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lms_mobile_app/core/data_profile.dart';
import 'package:lms_mobile_app/models/class_insights.dart';
import 'package:lms_mobile_app/models/student_course_detail.dart';
import 'package:lms_mobile_app/models/study_plan.dart';
import 'package:lms_mobile_app/screens/student/student_task_center_screen.dart';
import 'package:lms_mobile_app/widgets/learning_widgets.dart';

int _s(DateTime d) => d.millisecondsSinceEpoch ~/ 1000;

StudentTask _task(int id, String status, DateTime? due, {DateTime? start}) =>
    StudentTask.fromJson({
      'courseid': 13895,
      'course_name': 'Virtualization Technology',
      'source_id': id,
      'title': 'Bài $id',
      'task_type': 'assignment',
      'due_time': due == null ? null : _s(due),
      'task_status': status,
      if (start != null) 'course_start': _s(start),
    });

void main() {
  final now = DateTime(2026, 11, 24, 9);
  final start = DateTime(2026, 10, 8);
  final old = DateTime(2024, 5, 27, 23, 20);

  test('due_unclear: chưa xong, không quá hạn, không sắp hạn', () {
    final t = _task(1, 'due_unclear', old, start: start);
    expect(t.isDone, isFalse);
    expect(t.isPending, isTrue, reason: 'vẫn thuộc "Chưa làm"');
    expect(t.isDueUnclear, isTrue);
    expect(t.isOverdue(now), isFalse);
    expect(t.isDueSoon(now), isFalse);
    expect(t.statusLabel, 'Hạn trước ngày mở lớp');
    expect(t.courseStartDate, start);
  });

  test('nhóm riêng, không lẫn vào Quá hạn; bộ lọc Quá hạn không có nó', () {
    final tasks = [
      _task(1, 'due_unclear', old, start: start),
      _task(2, 'overdue', now.subtract(const Duration(days: 3))),
      _task(3, 'pending', now.add(const Duration(days: 3))),
    ];
    final byTitle = {
      for (final g in groupStudentTasks(tasks, now)) g.title: g.tasks,
    };
    expect(byTitle['Quá hạn']!.map((t) => t.sourceId), [2]);
    expect(byTitle[dueUnclearGroup]!.map((t) => t.sourceId), [1]);
    expect(filterTasks(tasks, TaskFilter.overdue, now).map((t) => t.sourceId), [
      2,
    ]);
    expect(
      filterTasks(tasks, TaskFilter.pending, now).map((t) => t.sourceId),
      containsAll([1, 2, 3]),
    );
    // Thứ tự: quá hạn, sắp tới, rồi hạn trước ngày mở lớp.
    expect(StudentTask.sorted(tasks, now).map((t) => t.sourceId), [2, 3, 1]);
  });

  testWidgets(
    'thẻ việc: nhãn trung tính + câu giải thích, không ghi "Quá hạn … ngày"',
    (tester) async {
      final t = _task(7, 'due_unclear', old, start: start);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: ListView(children: [TaskCard(t)])),
        ),
      );
      expect(find.text('Hạn trước ngày mở lớp'), findsOneWidget);
      expect(find.textContaining('Quá hạn'), findsNothing);
      expect(find.text('Hạn: 27/05/2024 23:20'), findsOneWidget);
      expect(
        find.byKey(const Key('task-due-unclear-assignment-7')),
        findsOneWidget,
      );
      expect(find.textContaining('Lớp mở ngày 08/10/2026'), findsOneWidget);
    },
  );

  test('liên kết kế hoạch đọc taskStatus due_unclear', () {
    final l = PlanLmsLink.fromJson({
      'due': _s(old),
      'taskStatus': 'due_unclear',
    });
    expect(l!.dueUnclear, isTrue);
    expect(
      PlanLmsLink.fromJson({
        'due': _s(old),
        'taskStatus': 'overdue',
      })!.dueUnclear,
      isFalse,
    );
  });

  test('giảng viên: trạng thái và số lượt riêng', () {
    expect(
      TaskState.values.where((s) => s.key == 'due_unclear').single,
      TaskState.dueUnclear,
    );
    final d = ClassTaskStatus.fromJson({
      'total': 14,
      'completed': 5,
      'pending': 2,
      'overdue': 3,
      'dueUnclear': 4,
    });
    expect(d.dueUnclear, 4);
  });

  test(
    'nhãn phạm vi dữ liệu thật: tiêu đề ngắn, dòng đếm nêu lớp đang học và quy tắc ngày',
    () {
      DataProfile.set('real');
      addTearDown(DataProfile.reset);
      expect(DataProfile.tasksTitle, 'Việc cần làm');
      expect(DataProfile.tasksScope, startsWith('lớp đang học'));
      expect(DataProfile.tasksScope, contains('15/07/2026'));
    },
  );
}
