import 'package:local_auth/local_auth.dart';

abstract interface class BiometricGateway {
  Future<bool> isAvailable();
  Future<bool> authenticate({required String reason});
}

class LocalAuthBiometricGateway implements BiometricGateway {
  LocalAuthBiometricGateway({LocalAuthentication? authentication})
    : _authentication = authentication ?? LocalAuthentication();

  final LocalAuthentication _authentication;

  @override
  Future<bool> isAvailable() async {
    return await _authentication.isDeviceSupported() ||
        await _authentication.canCheckBiometrics;
  }

  @override
  Future<bool> authenticate({required String reason}) {
    return _authentication.authenticate(
      localizedReason: reason,
      biometricOnly: false,
      persistAcrossBackgrounding: true,
    );
  }
}
