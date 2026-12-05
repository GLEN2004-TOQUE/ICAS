import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_app/features/molting/presentation/live_mjpeg_view.dart';

void main() {
  test('page address becomes the camera feed', () {
    expect(
      yoloFeedUri('http://192.168.18.170:5001/').toString(),
      'http://192.168.18.170:5001/video_feed',
    );
    expect(
      yoloFeedUri('http://192.168.18.170:5001/video_feed').toString(),
      'http://192.168.18.170:5001/video_feed',
    );
    expect(yoloFeedUri('not a url'), isNull);
  });

  test('jpeg frames are pulled out of a split stream', () {
    final jpeg = Uint8List.fromList(<int>[0xFF, 0xD8, 0x00, 0x11, 0xFF, 0xD9]);
    final buffer = JpegFrameBuffer();

    expect(buffer.add(<int>[0x2D, 0x2D, 0xFF]), isEmpty);
    expect(buffer.add(jpeg.sublist(1)).single, jpeg);
  });
}
