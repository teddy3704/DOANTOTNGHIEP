// 25/11 (lỗi tìm trên emulator): thông báo có nút hành động của tài khoản trước còn hiện sau khi đăng xuất.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lms_mobile_app/widgets/logout_button.dart';

void main() {
  testWidgets('đăng xuất xóa thông báo đang hiện, về màn đầu', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: Text('Đăng nhập'))),
    );
    final nav = tester.state<NavigatorState>(find.byType(Navigator));
    nav.push(
      MaterialPageRoute<void>(
        builder: (context) => Scaffold(
          body: Center(
            child: ElevatedButton(
              onPressed: () => ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: const Text('Đã thêm vào kế hoạch'),
                  action: SnackBarAction(label: 'Xem', onPressed: () {}),
                ),
              ),
              child: const Text('Thêm'),
            ),
          ),
          appBar: AppBar(
            actions: [
              Builder(
                builder: (c) => IconButton(
                  icon: const Icon(Icons.logout),
                  onPressed: () => signOut(c),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Thêm'));
    await tester.pumpAndSettle();
    expect(find.text('Đã thêm vào kế hoạch'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.logout));
    await tester.pumpAndSettle();
    expect(find.text('Đăng nhập'), findsOneWidget);
    expect(find.text('Đã thêm vào kế hoạch'), findsNothing);
  });
}
