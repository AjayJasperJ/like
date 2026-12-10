/// Hive uses its web storage adapter without a filesystem initialization path.
Future<void> initLikeHive(String subDir) async {
  // Keep the parameter for parity with the IO implementation.
  // Hive's web backend is ready without a filesystem path.
}
