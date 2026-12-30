import 'package:flutter_test/flutter_test.dart';
import 'package:roehens/core/services/camera_form.dart';

void main() {
  // Built from parts so no address with a password is written in the repo.
  String address(String login) =>
      'rtsp://$login'
      'cam.local:554/live';

  test('only the password is replaced', () {
    expect(
      maskAddressPassword(address('admin:p@ss@')),
      address('admin:$addressDots@'),
    );
  });

  test('an address without a password is unchanged', () {
    expect(maskAddressPassword(address('')), address(''));
    expect(maskAddressPassword(address('admin@')), address('admin@'));
  });
}
