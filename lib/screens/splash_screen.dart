import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/auth_provider.dart';
import '../utils/constants.dart';
import '../utils/internet_checker.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  @override
  void initState() {
    super.initState();
    _checkAuth();
  }

  // Check user session and route accordingly
  Future<void> _checkAuth() async {
    await Future.delayed(const Duration(seconds: 2));
    if (!mounted) return;
    
    // Cek koneksi internet
    final hasInternet = await InternetChecker.hasInternet();
    
    if (!mounted) return;
    if (!hasInternet) {
      // Tidak ada internet → ke halaman error
      Navigator.pushReplacementNamed(context, '/no-internet');
      return;
    }
    
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    // Explicitly await the sync check
    await authProvider.checkAuthStatus();
    if (!mounted) return;
    
    if (authProvider.isAuthenticated) {
      if (authProvider.role == 'seller') {
        Navigator.pushReplacementNamed(context, '/seller-dashboard');
      } else {
        Navigator.pushReplacementNamed(context, '/home');
      }
    } else {
      Navigator.pushReplacementNamed(context, '/login');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Constants.backgroundColor,
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Image.asset(
              'assets/images/logo.png',
              height: 200,
              fit: BoxFit.contain,
            ),
            const SizedBox(height: 24),
            const Text(
              'SUKUNIN APP',
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.bold,
                letterSpacing: 2.5,
                color: Constants.primaryColor,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Keripik Sukun Premium',
              style: TextStyle(
                fontSize: 14,
                color: Constants.textDark,
                fontStyle: FontStyle.italic,
              ),
            ),
            const SizedBox(height: 32),
            const CircularProgressIndicator(color: Constants.primaryColor),
          ],
        ),
      ),
    );
  }
}

