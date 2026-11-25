import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:lms_mobile_app/core/frame_stats.dart';

FrameTiming _f(int buildMs, int rasterMs) => FrameTiming(
  vsyncStart: 0,
  buildStart: 0,
  buildFinish: buildMs * 1000,
  rasterStart: buildMs * 1000,
  rasterFinish: (buildMs + rasterMs) * 1000,
  rasterFinishWallTime: (buildMs + rasterMs) * 1000,
);

void main() {
  test('tóm tắt khung hình: số khung, phân vị, số khung vượt 16/33 ms', () {
    final line = FrameStatsCollector.summarize([
      for (var i = 0; i < 8; i++) _f(4, 5),
      _f(20, 5),
      _f(5, 40),
    ]);
    expect(line, startsWith('DLU_FRAMES n=10 '));
    expect(line, contains('build_p50=4.0'));
    expect(line, contains('raster_p99=40.0'));
    expect(line, contains('over16=2'));
    expect(line, contains('over33=1'));
    expect(line, contains('total_max=45.0'));
  });
}
