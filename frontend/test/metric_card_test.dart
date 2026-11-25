// 25/11 (emulator, bản đầy đủ 360 dp chữ 1,3): nhãn ô số liệu bị cắt "Chuỗi ngà…" vì biểu tượng lớn bên cạnh.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lms_mobile_app/widgets/metric_card.dart';

void main() {
  for (final (width, scale) in [(160.0, 1.3), (170.0, 1.0)]) {
    testWidgets(
      'ô hẹp $width dp, chữ $scale: biểu tượng lên trên, nhãn dùng hết bề ngang',
      (tester) async {
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        await tester.pumpWidget(
          Builder(
            builder: (_) => MaterialApp(
              home: Scaffold(
                body: Center(
                  child: SizedBox(
                    width: width,
                    height: 130,
                    child: MetricCard(
                      title: 'Chuỗi ngày học',
                      value: '0',
                      icon: Icons.local_fire_department,
                      iconColor: Colors.orange,
                      onTap: () {},
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        expect(tester.takeException(), isNull);
        // Font của môi trường test (mọi ký tự rộng bằng cỡ chữ) không đo được việc cắt chữ như font thật:
        // kiểm bố cục — biểu tượng nhỏ phía trên, nhãn dùng gần hết bề ngang ô (ảnh emulator kiểm phần còn lại).
        expect(
          find.byWidgetPredicate((w) => w is Icon && w.size == 18),
          findsOneWidget,
        );
        expect(
          tester.getSize(find.text('Chuỗi ngày học')).width,
          greaterThan(width - 40),
        );
      },
    );
  }

  for (final scale in [1.0, 1.3]) {
    testWidgets('lưới 2 cột 360 dp, chữ $scale: giá trị nằm trọn trong ô', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => GridView(
                padding: const EdgeInsets.all(16),
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  crossAxisSpacing: 12,
                  mainAxisSpacing: 12,
                  mainAxisExtent: metricTileExtent(context),
                ),
                children: [
                  for (final t in ['Chuỗi ngày nộp bài', 'Tiến độ trung bình'])
                    MetricCard(
                      title: t,
                      value: '76,1',
                      icon: Icons.trending_up,
                      iconColor: Colors.green,
                      onTap: () {},
                    ),
                ],
              ),
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      final cards = find.byType(Card);
      for (var i = 0; i < 2; i++) {
        final card = tester.getRect(cards.at(i));
        final value = tester.getRect(find.text('76,1').at(i));
        expect(value.bottom, lessThanOrEqualTo(card.bottom - 4));
      }
    });
  }
}
