import 'package:flutter/material.dart';

import '../../models/learning_notification.dart';
import '../../services/api_service.dart';
import '../notifications_screen.dart';

/// TINH-GON: số thông báo chưa đọc, dùng chung cho mọi tab của một vai trò (một lần gọi API).
class UnreadCounter extends ValueNotifier<int> {
  final ApiService api;
  final bool teacher;
  UnreadCounter(this.api, {this.teacher = false}) : super(0);

  /// Sinh viên: nhắc nhở chưa đọc của giảng viên. Giảng viên: mọi thông báo chưa đọc. Lỗi thì giữ số cũ.
  Future<void> refresh() async {
    try {
      final items = await api.getNotifications(teacher: teacher);
      value = items
          .where(
            (LearningNotification n) =>
                n.isRead == false && (teacher || n.fromTeacher),
          )
          .length;
    } catch (_) {
      /* Màn Thông báo tự hiện lỗi khi mở. */
    }
  }
}

/// Biểu tượng chuông có số đếm trên thanh tiêu đề; chạm vào mở Thông báo.
class NotificationBell extends StatelessWidget {
  final UnreadCounter counter;
  const NotificationBell({super.key, required this.counter});

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<int>(
    valueListenable: counter,
    builder: (context, unread, _) => IconButton(
      key: const Key('notification-bell'),
      tooltip: unread > 0 ? 'Thông báo, $unread nhắc nhở mới' : 'Thông báo',
      icon: Badge(
        isLabelVisible: unread > 0,
        label: Text('$unread'),
        child: const Icon(Icons.notifications_outlined),
      ),
      onPressed: () async {
        await Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => NotificationsScreen(
              api: counter.api,
              teacher: counter.teacher,
              onRead: counter.refresh,
            ),
          ),
        );
        counter.refresh();
      },
    ),
  );
}
