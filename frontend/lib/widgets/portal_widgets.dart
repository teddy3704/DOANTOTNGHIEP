import 'package:flutter/material.dart';
import '../core/data_profile.dart';

import '../models/portal.dart';
import '../services/api_exception.dart';
import 'learning_widgets.dart';

/// Loading / not linked / not connected / error-with-retry for every Portal screen (V3-P8).
class PortalView<T> extends StatefulWidget {
  final Future<T> Function(bool refresh) load;
  final Widget Function(
    BuildContext context,
    T data,
    Future<void> Function() refresh,
  )
  builder;

  /// Nằm trong một danh sách cuộn khác (tab GPA dự kiến): không tự cuộn, không chiếm hết chiều cao.
  final bool embedded;

  /// Each notification reloads with `refresh: true` (used by a parent pull-to-refresh).
  final Listenable? reload;

  const PortalView({
    super.key,
    required this.load,
    required this.builder,
    this.embedded = false,
    this.reload,
  });

  @override
  State<PortalView<T>> createState() => _PortalViewState<T>();
}

class _PortalViewState<T> extends State<PortalView<T>>
    with AutomaticKeepAliveClientMixin {
  /// Keeps the content subtree (and its state, e.g. GPA assumptions) when the update banner
  /// appears above it or disappears.
  final _contentKey = GlobalKey();

  /// Last data that loaded; stays on screen while reloading and after a failed reload.
  T? _data;
  bool _hasData = false;
  DateTime? _loadedAt;

  /// Error of the latest load (null = latest load succeeded or is still running).
  Object? _error;
  bool _loading = true;

  /// Only the latest request may change the screen (an older one can answer later).
  int _generation = 0;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    widget.reload?.addListener(_refresh);
    _start(false);
  }

  @override
  void didUpdateWidget(covariant PortalView<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.reload != widget.reload) {
      oldWidget.reload?.removeListener(_refresh);
      widget.reload?.addListener(_refresh);
    }
  }

  @override
  void dispose() {
    widget.reload?.removeListener(_refresh);
    super.dispose();
  }

  Future<void> _start(bool refresh) async {
    final generation = ++_generation;
    try {
      final data = await widget.load(refresh);
      if (!mounted || generation != _generation) return;
      setState(() {
        _data = data;
        _hasData = true;
        _loadedAt = DateTime.now();
        _error = null;
        _loading = false;
      });
    } catch (e) {
      if (!mounted || generation != _generation) return;
      setState(() {
        _error = e;
        _loading = false;
      });
    }
  }

  Future<void> _refresh() {
    setState(() {
      _loading = true;
      _error = null;
    });
    return _start(true);
  }

  String _hm(DateTime d) =>
      '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    super.build(context);
    if (!_hasData) {
      if (_loading) {
        return const Padding(
          padding: EdgeInsets.all(24),
          child: Center(child: CircularProgressIndicator()),
        );
      }
      return PortalErrorView(
        error: _error!,
        onRetry: _refresh,
        embedded: widget.embedded,
      );
    }
    final content = KeyedSubtree(
      key: _contentKey,
      child: widget.builder(context, _data as T, _refresh),
    );
    final error = _error;
    // A failed reload keeps what was loaded (and what the user chose on it) and says so.
    if (error == null || PortalErrorFilter.hidden(error)) return content;
    final banner = MaterialBanner(
      key: const Key('portal-stale'),
      leading: const Icon(Icons.sync_problem),
      content: Text(
        'Chưa cập nhật được: ${apiErrorMessage(error)} '
        'Đang hiện dữ liệu tải lúc ${_hm(_loadedAt!)}.',
      ),
      actions: [
        TextButton(
          key: const Key('portal-stale-retry'),
          onPressed: _refresh,
          child: const Text('Thử lại'),
        ),
      ],
    );
    return widget.embedded
        ? Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [banner, content],
          )
        : Column(
            children: [
              banner,
              Expanded(child: content),
            ],
          );
  }
}

class PortalErrorView extends StatelessWidget {
  final Object error;
  final VoidCallback onRetry;
  final bool embedded;
  const PortalErrorView({
    super.key,
    required this.error,
    required this.onRetry,
    this.embedded = false,
  });

  Widget _list(List<Widget> children) => embedded
      ? Column(mainAxisSize: MainAxisSize.min, children: children)
      : ListView(children: children);

  @override
  Widget build(BuildContext context) {
    final e = error is ApiException ? error as ApiException : null;
    if (e != null && (e.portalNotLinked || e.portalDisabled)) {
      return _list([
        EmptyState(
          DataProfile.isReal
              ? DataProfile.portalNotLinked
              : e.portalNotLinked
              ? 'Tài khoản chưa liên kết Portal đào tạo'
              : 'Chưa kết nối Portal đào tạo',
          icon: Icons.link_off,
        ),
      ]);
    }
    return _list([
      EmptyState(apiErrorMessage(error), icon: Icons.cloud_off),
      Center(
        child: OutlinedButton.icon(
          key: const Key('portal-retry'),
          onPressed: onRetry,
          icon: const Icon(Icons.refresh),
          label: const Text('Thử lại'),
        ),
      ),
    ]);
  }
}

abstract final class PortalErrorFilter {
  /// Not linked / not configured: entry points stay hidden instead of showing an error.
  static bool hidden(Object e) =>
      e is ApiException && (e.portalNotLinked || e.portalDisabled);
}

/// Small caption "Dữ liệu Portal đến HK2 năm 2025-2026".
class DataUntilText extends StatelessWidget {
  final DataUntil? until;
  const DataUntilText(this.until, {super.key});

  @override
  Widget build(BuildContext context) => until == null
      ? const SizedBox.shrink()
      : Text(
          until!.label,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        );
}

/// Label + value tile used in Portal summaries.
class PortalStat extends StatelessWidget {
  final String label;
  final String value;
  final Color? color;
  const PortalStat(this.label, this.value, {super.key, this.color});

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          value,
          style: t.titleLarge?.copyWith(
            fontWeight: FontWeight.w700,
            color: color,
          ),
        ),
        Text(label, style: t.bodySmall),
      ],
    );
  }
}

class PortalStatRow extends StatelessWidget {
  final List<Widget> stats;
  const PortalStatRow(this.stats, {super.key});

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Wrap(spacing: 24, runSpacing: 12, children: stats),
    ),
  );
}

/// Colour for a program status / letter.
Color statusColor(BuildContext context, ProgramStatus s) {
  final c = Theme.of(context).colorScheme;
  return switch (s) {
    ProgramStatus.passed => Colors.green.shade700,
    ProgramStatus.failed => c.error,
    ProgramStatus.inLms => c.primary,
    ProgramStatus.inProgress => Colors.orange.shade800,
    ProgramStatus.notTaken => c.outline,
  };
}
