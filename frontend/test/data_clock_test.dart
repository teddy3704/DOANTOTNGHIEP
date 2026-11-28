import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lms_mobile_app/core/data_clock.dart';
import 'package:lms_mobile_app/core/date_time_text.dart';
import 'package:lms_mobile_app/models/lms_activity.dart';
import 'package:lms_mobile_app/services/api_session.dart';
import 'package:lms_mobile_app/widgets/data_as_of_text.dart';

/// 28/11 (P1): "bây giờ" của dữ liệu LMS = mốc bản xuất do máy chủ gửi khi đăng nhập.
void main() {
  // 12/11/2026 20:51:03 giờ Việt Nam.
  const asOfIso = '2026-11-12T13:51:03Z';
  final asOf = DateTime.parse(asOfIso);

  tearDown(DataClock.reset);

  test('login response sets the data clock, logout clears it', () {
    final session = ApiSession();
    session.accept({
      'token': 'abc',
      'userId': '205',
      'role': 'STUDENT',
      'dataProfile': 'real',
      'dataAsOf': asOfIso,
    }, requestedRole: 'student');
    expect(DataClock.asOf!.isAtSameMomentAs(asOf), isTrue);
    expect(DataClock.now().isAtSameMomentAs(asOf), isTrue);
    session.clear();
    expect(DataClock.asOf, isNull);
  });

  test('a server without dataAsOf keeps the wall clock', () {
    ApiSession().accept({
      'token': 'abc',
      'userId': '205',
      'role': 'STUDENT',
      'dataProfile': 'real',
    }, requestedRole: 'student');
    expect(DataClock.asOf, isNull);
    expect(DataClock.label, isNull);
    final before = DateTime.now();
    expect(DataClock.now().isBefore(before), isFalse);
  });

  test('deadline texts are computed at the data clock, whatever today is', () {
    DataClock.set(asOfIso);
    // Hạn sau mốc dữ liệu: chưa quá hạn dù hôm nay (giờ thực) đã qua hạn.
    expect(relativeDeadline(asOf.add(const Duration(days: 3))), 'Còn 3 ngày');
    expect(
      relativeDeadline(asOf.subtract(const Duration(days: 2))),
      'Quá hạn 2 ngày',
    );
    expect(
      activityDeadlineState(asOf.add(const Duration(days: 5)), quiz: false),
      isNull,
    );
  });

  test('label and LMS activity text use one wording with the time', () {
    DataClock.set(asOfIso);
    final l = asOf.toLocal();
    String two(int v) => v.toString().padLeft(2, '0');
    final expected =
        'Số liệu tính đến ${two(l.day)}/${two(l.month)}/${l.year} ${two(l.hour)}:${two(l.minute)}';
    expect(DataClock.label, expected);
    expect(lmsAsOfText(asOf), expected);
    DataClock.reset();
    expect(lmsAsOfText(asOf), startsWith('Tính đến ngày xuất dữ liệu'));
  });

  testWidgets('DataAsOfText shows only on a fixed export', (tester) async {
    var n = 0;
    // Khóa khác nhau mỗi lần để widget được dựng lại (trong ứng dụng, mốc có trước khi màn hình được dựng).
    Future<void> pump() => tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: DataAsOfText(key: ValueKey(n++))),
      ),
    );
    await pump();
    expect(find.byKey(const Key('data-as-of')), findsNothing);
    DataClock.set(asOfIso);
    await pump();
    expect(find.byKey(const Key('data-as-of')), findsOneWidget);
    expect(find.textContaining('Số liệu tính đến'), findsOneWidget);
  });
}
