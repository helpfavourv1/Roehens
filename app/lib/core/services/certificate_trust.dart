/// Which self-signed camera certificates the person has accepted, by
/// `host:port`. A certificate the system already trusts never reaches this.
class CertificateTrust {
  static final CertificateTrust shared = CertificateTrust();

  final Map<String, String> _trusted = <String, String>{};
  final Map<String, String> _refused = <String, String>{};

  static String _key(String host, int port) => '${host.toLowerCase()}:$port';

  /// True when [fingerprint] was accepted for this address. Otherwise it is
  /// remembered so the person can be asked about it.
  bool check(String host, int port, String fingerprint) {
    final String key = _key(host, port);
    if (_trusted[key] == fingerprint) {
      return true;
    }
    _refused[key] = fingerprint;
    return false;
  }

  void allow(String host, int port, String fingerprint) {
    _trusted[_key(host, port)] = fingerprint;
    _refused.remove(_key(host, port));
  }

  /// The fingerprint last refused at this address, or null.
  String? refused(String host, int port) => _refused[_key(host, port)];

  void forgetRefused(String host, int port) =>
      _refused.remove(_key(host, port));

  void clear() {
    _trusted.clear();
    _refused.clear();
  }
}
