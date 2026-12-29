import 'package:flutter_test/flutter_test.dart';
import 'package:roehens/core/constants/app_constants.dart';
import 'package:roehens/core/models/stream_protocol.dart';
import 'package:roehens/core/services/rtsp_url_normalizer.dart';

void main() {
  test('the sample addresses are read as the right camera types', () {
    final ParsedStreamAddress video = RtspUrlNormalizer.parse(
      AppConstants.sampleStreamUrl,
    ).valueOrNull!;
    final ParsedStreamAddress still = RtspUrlNormalizer.parse(
      AppConstants.sampleSnapshotUrl,
    ).valueOrNull!;
    expect(video.protocol, StreamProtocol.mjpeg);
    expect(still.protocol, StreamProtocol.httpSnapshot);
    expect(video.secure && still.secure, isTrue);
  });
}
