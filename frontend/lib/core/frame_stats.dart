import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';

/// 25/11 — performance measurement, PROFILE builds only (no-op in debug and release).
///
/// Collects the engine's own [FrameTiming]s and prints one summary line per active window to logcat:
/// `DLU_FRAMES n=… build_p50=… build_p90=… build_p99=… raster_p50=… raster_p90=… raster_p99=… total_max=… over16=… over33=…`
/// (milliseconds). The ADB runner (tools/e2e/Measure-Frames.ps1) reads these lines; nothing else is logged.
void startFrameStatsIfProfile() {
  if (!kProfileMode) return;
  final collector = FrameStatsCollector();
  SchedulerBinding.instance.addTimingsCallback(collector.add);
}

class FrameStatsCollector {
  final List<FrameTiming> _window = [];
  DateTime? _last;

  void add(List<FrameTiming> timings) {
    _window.addAll(timings);
    final now = DateTime.now();
    _last ??= now;
    // One line per ~3 s of activity, so a scroll gesture is reported as its own window.
    if (now.difference(_last!) >= const Duration(seconds: 3) &&
        _window.isNotEmpty) {
      // ignore: avoid_print
      print(summarize(_window));
      _window.clear();
      _last = now;
    }
  }

  static double _ms(Duration d) => d.inMicroseconds / 1000.0;

  static double _pct(List<double> sorted, double p) {
    if (sorted.isEmpty) return 0;
    final i = ((sorted.length - 1) * p).round();
    return sorted[i];
  }

  static String summarize(List<FrameTiming> frames) {
    final build = frames.map((f) => _ms(f.buildDuration)).toList()..sort();
    final raster = frames.map((f) => _ms(f.rasterDuration)).toList()..sort();
    final total = frames.map((f) => _ms(f.totalSpan)).toList()..sort();
    String f1(double v) => v.toStringAsFixed(1);
    return 'DLU_FRAMES n=${frames.length}'
        ' build_p50=${f1(_pct(build, .5))} build_p90=${f1(_pct(build, .9))} build_p99=${f1(_pct(build, .99))}'
        ' raster_p50=${f1(_pct(raster, .5))} raster_p90=${f1(_pct(raster, .9))} raster_p99=${f1(_pct(raster, .99))}'
        ' total_max=${f1(total.isEmpty ? 0 : total.last)}'
        ' over16=${frames.where((f) => _ms(f.buildDuration) > 16 || _ms(f.rasterDuration) > 16).length}'
        ' over33=${frames.where((f) => _ms(f.buildDuration) > 33 || _ms(f.rasterDuration) > 33).length}';
  }
}
