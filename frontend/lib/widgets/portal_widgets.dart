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
  late Future<T> _future = widget.load(false);

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    widget.reload?.addListener(_refresh);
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

  Future<void> _refresh() async {
    setState(() {
      _future = widget.load(true);
    });
    try {
      await _future;
    } catch (_) {
      /* shown by the builder */
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return FutureBuilder<T>(
      future: _future,
      builder: (context, snapshot) {
        final loading = snapshot.connectionState != ConnectionState.done;
        // While reloading, keep the previous data on screen so the view keeps its state (e.g. GPA choices).
        if (loading && snapshot.hasData) {
          return widget.builder(context, snapshot.data as T, _refresh);
        }
        if (loading) {
          return const Padding(
            padding: EdgeInsets.all(24),
            child: Center(child: CircularProgressIndicator()),
          );
        }
        if (snapshot.hasError) {
          return PortalErrorView(
            error: snapshot.error!,
            onRetry: _refresh,
            embedded: widget.embedded,
          );
        }
        return widget.builder(context, snapshot.data as T, _refresh);
      },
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
      return _list(
        [
          EmptyState(
            DataProfile.isReal
                ? DataProfile.portalNotLinked
                : e.portalNotLinked
                ? 'Tài khoản chưa liên kết Portal đào tạo'
                : 'Chưa kết nối Portal đào tạo',
            icon: Icons.link_off,
          ),
        ],
      );
    }
    return _list(
      [
        EmptyState(apiErrorMessage(error), icon: Icons.cloud_off),
        Center(
          child: OutlinedButton.icon(
            key: const Key('portal-retry'),
            onPressed: onRetry,
            icon: const Icon(Icons.refresh),
            label: const Text('Thử lại'),
          ),
        ),
      ],
    );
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
