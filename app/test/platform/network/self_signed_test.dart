import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:roehens/core/errors/result.dart';
import 'package:roehens/core/services/certificate_trust.dart';
import 'package:roehens/platform/network/mjpeg_client.dart';

void main() {
  test('a self-signed camera works only after it is accepted', () async {
    final Directory dir = await Directory.systemTemp.createTemp('roehens_tls');
    addTearDown(() => dir.delete(recursive: true));
    // Made for this run; no key is kept in the repository.
    final ProcessResult made = await Process.run('openssl', <String>[
      'req', '-x509', '-newkey', 'rsa:2048', '-nodes', //
      '-keyout', '${dir.path}/k.pem', '-out', '${dir.path}/c.pem',
      '-days', '1', '-subj', '/CN=127.0.0.1',
    ]);
    expect(made.exitCode, 0, reason: '${made.stderr}');
    final SecurityContext context = SecurityContext()
      ..useCertificateChain('${dir.path}/c.pem')
      ..usePrivateKey('${dir.path}/k.pem');
    final HttpServer server = await HttpServer.bindSecure(
      '127.0.0.1',
      0,
      context,
    );
    addTearDown(() => server.close(force: true));
    server.listen((HttpRequest request) {
      request.response.headers.contentType = ContentType('image', 'jpeg');
      request.response.add(<int>[0xFF, 0xD8, 1, 2, 0xFF, 0xD9]);
      request.response.close();
    }, onError: (Object _) {});

    final Uri uri = Uri.parse('https://127.0.0.1:${server.port}/s.jpg');
    CertificateTrust.shared.clear();
    final Result<Uint8List> refused = await MjpegClient().snapshot(uri);
    expect(refused.isOk, isFalse);

    final String? fingerprint = CertificateTrust.shared.refused(
      '127.0.0.1',
      server.port,
    );
    expect(fingerprint, hasLength(64));
    CertificateTrust.shared.allow('127.0.0.1', server.port, fingerprint!);
    final Result<Uint8List> accepted = await MjpegClient().snapshot(uri);
    expect(accepted.isOk, isTrue);
    CertificateTrust.shared.clear();
  });
}
