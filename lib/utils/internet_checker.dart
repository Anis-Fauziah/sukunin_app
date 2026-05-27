import 'dart:io';
import '../utils/constants.dart';

class InternetChecker {
  // Cek koneksi internet dengan ping ke server
  static Future<bool> hasInternet() async {
    try {
      final result = await InternetAddress.lookup('google.com');
      return result.isNotEmpty && result[0].rawAddress.isNotEmpty;
    } on SocketException catch (_) {
      return false;
    }
  }

  // Cek koneksi ke backend server spesifik
  static Future<bool> hasBackendConnection() async {
    try {
      final host = Uri.parse(Constants.baseUrl).host;
      if (host.isEmpty) return false;
      final result = await InternetAddress.lookup(host);
      return result.isNotEmpty && result[0].rawAddress.isNotEmpty;
    } on SocketException catch (_) {
      return false;
    }
  }
}
