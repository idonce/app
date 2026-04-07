import 'dart:developer';

import 'package:local_auth/local_auth.dart';

import 'biometric_service_base.dart';

class BiometricService implements BiometricServiceBase {
  static const _logName = 'idonce.biometrics';
  final _auth = LocalAuthentication();

  @override
  Future<bool> isAvailable() async {
    log('isAvailable: checking biometrics', name: _logName);
    final canCheck = await _auth.canCheckBiometrics;
    final isDeviceSupported = await _auth.isDeviceSupported();
    final available = canCheck && isDeviceSupported;
    log('isAvailable: canCheck=$canCheck, isDeviceSupported=$isDeviceSupported, result=$available', name: _logName);
    return available;
  }

  Future<List<BiometricType>> getAvailableBiometrics() async {
    log('getAvailableBiometrics: querying', name: _logName);
    final types = await _auth.getAvailableBiometrics();
    log('getAvailableBiometrics: $types', name: _logName);
    return types;
  }

  @override
  Future<bool> authenticate({String reason = 'Verify your identity'}) async {
    log('authenticate: attempting (reason=$reason)', name: _logName);
    final result = await _auth.authenticate(
      localizedReason: reason,
      options: const AuthenticationOptions(
        stickyAuth: true,
        biometricOnly: true,
      ),
    );
    log('authenticate: result=$result', name: _logName);
    return result;
  }
}
