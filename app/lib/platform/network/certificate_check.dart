import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:roehens/core/services/certificate_trust.dart';

/// Accepts a certificate the system rejects only when the person accepted
/// that exact certificate (SHA-256) for that address.
bool acceptTrustedCertificate(X509Certificate cert, String host, int port) {
  return CertificateTrust.shared.check(
    host,
    port,
    sha256.convert(cert.der).toString(),
  );
}
