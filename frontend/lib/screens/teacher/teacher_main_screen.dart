import 'package:flutter/material.dart';

import '../../core/app_features.dart';
import '../../services/api_service.dart';
import '../gon/teacher_gon.dart';
import 'teacher_home_screen.dart';
import 'teacher_courses_screen.dart';
import '../notifications_screen.dart';

class TeacherMainScreen extends StatefulWidget {
  final ApiService? apiService;
  const TeacherMainScreen({super.key, this.apiService});

  @override
  State<TeacherMainScreen> createState() => _TeacherMainScreenState();
}

class _TeacherMainScreenState extends State<TeacherMainScreen> {
  late final ApiService _api = widget.apiService ?? ApiService();
  int _index = 0;
  final _visited = <int>{0};

  void _select(int index) => setState(() {
    _index = index;
    _visited.add(index);
  });

  @override
  void dispose() {
    if (widget.apiService == null) _api.dispose();
    super.dispose();
  }

  /// System Back or an app-bar ← on a tab root must never leave this screen: leaving it signs out.
  /// Another tab goes back to Home; Home stays put. Sign-out uses its own menu entry.
  void _onBack(bool didPop, Object? _) {
    if (!didPop && _index != 0) _select(0);
  }

  @override
  Widget build(BuildContext context) => AppFeatures.compact
      ? TeacherGonShell(api: _api)
      : PopScope(
          canPop: false,
          onPopInvokedWithResult: _onBack,
          child: _scaffold(context),
        );

  Widget _scaffold(BuildContext context) => Scaffold(
    body: IndexedStack(
      index: _index,
      children: [
        TeacherHomeScreen(apiService: _api),
        if (_visited.contains(1))
          TeacherCoursesScreen(apiService: _api)
        else
          const SizedBox.shrink(),
        if (_visited.contains(2))
          NotificationsScreen(api: _api, teacher: true)
        else
          const SizedBox.shrink(),
      ],
    ),
    bottomNavigationBar: NavigationBar(
      selectedIndex: _index,
      onDestinationSelected: _select,
      height:
          72 +
          20 * (MediaQuery.textScalerOf(context).scale(1) - 1).clamp(0.0, 1.0),
      // 25/11: luôn hiện nhãn như bản gọn — chỉ biểu tượng thì khó đoán; nhãn thẻ đang chọn bị xuống dòng sát
      // mép ở 360 dp chữ 1,3 (quan sát trên emulator).
      labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
      destinations: const [
        NavigationDestination(
          icon: Icon(Icons.home_outlined),
          selectedIcon: Icon(Icons.home),
          label: 'Trang chủ',
        ),
        NavigationDestination(
          icon: Icon(Icons.school_outlined),
          selectedIcon: Icon(Icons.school),
          label: 'Khóa học',
        ),
        NavigationDestination(
          icon: Icon(Icons.notifications_outlined),
          selectedIcon: Icon(Icons.notifications),
          label: 'Thông báo',
        ),
      ],
    ),
  );
}
