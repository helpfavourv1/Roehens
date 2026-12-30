import 'package:flutter_test/flutter_test.dart';
import 'package:roehens/core/services/certificate_trust.dart';

void main() {
  test('only the accepted certificate at that address passes', () {
    final CertificateTrust trust = CertificateTrust();
    expect(trust.check('Cam.local', 443, 'aa'), isFalse);
    expect(trust.refused('cam.local', 443), 'aa');
    trust.allow('cam.local', 443, 'aa');
    expect(trust.check('cam.local', 443, 'aa'), isTrue);
    expect(trust.check('cam.local', 443, 'bb'), isFalse);
    expect(trust.check('cam.local', 8443, 'aa'), isFalse);
  });
}
