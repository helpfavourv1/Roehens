import 'package:flutter_test/flutter_test.dart';
import 'package:roehens/core/models/stream_protocol.dart';
import 'package:roehens/core/services/camera_form.dart';
import 'package:roehens/core/services/rtsp_url_normalizer.dart';
import 'package:roehens/core/services/url_builder.dart';

void main() {
  test('an https address stays https all the way to the stream', () {
    final ParsedStreamAddress parsed = RtspUrlNormalizer.parse(
      'https://example.com/sample/stream.mjpg',
    ).valueOrNull!;
    expect(parsed.secure, isTrue);
    expect(parsed.port, 443);
    expect(parsed.protocol, StreamProtocol.mjpeg);
    final CameraFormValues values = CameraForm.applyAddress(
      const CameraFormValues(name: 'Sample'),
      parsed,
    );
    final Uri uri = UrlBuilder.streamUri(
      CameraForm.build(values, now: DateTime(2026))!,
    )!;
    expect(uri.scheme, 'https');
    expect(uri.host, 'example.com');
  });

  test('the HTTPS switch moves only a default port', () {
    const CameraFormValues http = CameraFormValues(
      protocol: StreamProtocol.mjpeg,
      port: '80',
    );
    expect(CameraForm.applySecure(http, true).port, '443');
    expect(
      CameraForm.applySecure(http.copyWith(port: '8443'), true).port,
      '8443',
    );
  });

  test('RTSP is never marked secure', () {
    const CameraFormValues values = CameraFormValues(
      protocol: StreamProtocol.mjpeg,
      port: '443',
      secure: true,
    );
    final CameraFormValues rtsp = CameraForm.applyProtocol(
      values,
      StreamProtocol.rtsp,
    );
    expect(rtsp.secure, isFalse);
    expect(rtsp.port, '554');
  });
}
