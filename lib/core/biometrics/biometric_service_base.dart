abstract class BiometricServiceBase {
  Future<bool> isAvailable();
  Future<bool> authenticate({String reason = 'Verify your identity'});
}
