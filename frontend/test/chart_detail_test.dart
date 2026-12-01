// 01/12: chạm biểu đồ thì chi tiết hiện và GIỮ LẠI dưới biểu đồ (ô chú thích của fl_chart tắt ngay khi nhấc tay).
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lms_mobile_app/widgets/chart_tooltips.dart';

void main() {
  test('số thập phân kiểu Việt Nam', () {
    expect(viNum(2.68), '2,68');
    expect(viNum(81, 0), '81');
  });

  testWidgets('chi tiết hiện sau khi chạm và giữ nguyên tới lần chạm khác', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ChartWithDetail(
            hint: 'Chạm vào một cột để xem chi tiết.',
            chart: (context, pick) => Row(
              children: [
                TextButton(
                  onPressed: () => pick('HK2 · 2025-2026\n81 điểm · Tốt'),
                  child: const Text('cột 1'),
                ),
                TextButton(
                  onPressed: () => pick('HK1 · 2025-2026\n85 điểm · Tốt'),
                  child: const Text('cột 2'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    expect(find.text('Chạm vào một cột để xem chi tiết.'), findsOneWidget);
    expect(find.byKey(const Key('chart-detail')), findsNothing);

    await tester.tap(find.text('cột 1'));
    await tester.pumpAndSettle();
    expect(find.text('HK2 · 2025-2026\n81 điểm · Tốt'), findsOneWidget);

    // Không có thao tác nào khác: chi tiết vẫn còn.
    await tester.pump(const Duration(seconds: 5));
    expect(find.text('HK2 · 2025-2026\n81 điểm · Tốt'), findsOneWidget);

    await tester.tap(find.text('cột 2'));
    await tester.pumpAndSettle();
    expect(find.text('HK1 · 2025-2026\n85 điểm · Tốt'), findsOneWidget);
    expect(find.text('HK2 · 2025-2026\n81 điểm · Tốt'), findsNothing);
  });
}
