/// Opens something outside the app: mail, and the website's Privacy, Terms
/// and Support pages from Settings. Help has no outbound web links (D10).
abstract interface class LinkContract {
  /// Opens the person's mail app with a new message. False when no mail app
  /// could be opened.
  Future<bool> composeMail({
    required String to,
    required String subject,
    String body = '',
  });

  /// Opens a web page in the browser. False when nothing could open it.
  Future<bool> openWeb(Uri url);
}
