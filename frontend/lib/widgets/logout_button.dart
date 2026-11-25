import 'package:flutter/material.dart';

import '../core/app_settings.dart';

/// Signs out by returning to the sign-in screen (which clears the session behind it).
class LogoutButton extends StatelessWidget {
  const LogoutButton({super.key});

  @override
  Widget build(BuildContext context) => IconButton(
    key: const Key('logout'),
    tooltip: 'Đăng xuất',
    icon: const Icon(Icons.logout),
    onPressed: () => signOut(context),
  );
}

/// 25/11: also clears snack bars — the messenger sits above every route, so a message of the signed-out
/// account (e.g. "Đã thêm vào kế hoạch … · Xem") must not stay on screen for the next account.
void signOut(BuildContext context) {
  ScaffoldMessenger.maybeOf(context)?.clearSnackBars();
  Navigator.of(context).popUntil((r) => r.isFirst);
}

enum _AccountAction { system, light, dark, reminders, logout }

/// POLISH-2: account menu on both home screens — light / dark / follow the phone, and sign out.
/// One icon instead of two keeps the app bar readable at 320 dp and large text.
class AccountMenu extends StatelessWidget {
  /// TINH-GON: "Cài đặt nhắc nhở" nằm trong trang tài khoản (không còn ở Trang chủ).
  final VoidCallback? onReminderSettings;
  const AccountMenu({super.key, this.onReminderSettings});

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<ThemeMode>(
    valueListenable: AppSettings.themeMode,
    builder: (context, mode, _) => PopupMenuButton<_AccountAction>(
      key: const Key('account-menu'),
      tooltip: 'Tài khoản và giao diện',
      icon: const Icon(Icons.account_circle_outlined),
      onSelected: (a) => switch (a) {
        _AccountAction.system => AppSettings.setThemeMode(ThemeMode.system),
        _AccountAction.light => AppSettings.setThemeMode(ThemeMode.light),
        _AccountAction.dark => AppSettings.setThemeMode(ThemeMode.dark),
        _AccountAction.reminders => onReminderSettings?.call(),
        _AccountAction.logout => signOut(context),
      },
      itemBuilder: (_) => [
        const PopupMenuItem<_AccountAction>(
          enabled: false,
          child: Text('Giao diện'),
        ),
        for (final (action, label, value) in const [
          (_AccountAction.system, 'Theo máy', ThemeMode.system),
          (_AccountAction.light, 'Sáng', ThemeMode.light),
          (_AccountAction.dark, 'Tối', ThemeMode.dark),
        ])
          CheckedPopupMenuItem<_AccountAction>(
            key: Key('theme-${value.name}'),
            value: action,
            checked: mode == value,
            child: Text(label),
          ),
        const PopupMenuDivider(),
        if (onReminderSettings != null)
          const PopupMenuItem<_AccountAction>(
            key: Key('reminder-settings'),
            value: _AccountAction.reminders,
            child: ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(Icons.notifications_active_outlined),
              title: Text('Cài đặt nhắc nhở'),
            ),
          ),
        const PopupMenuItem<_AccountAction>(
          key: Key('logout'),
          value: _AccountAction.logout,
          child: ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(Icons.logout),
            title: Text('Đăng xuất'),
          ),
        ),
      ],
    ),
  );
}
