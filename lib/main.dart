import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:sukunin_app/providers/auth_provider.dart';
import 'package:sukunin_app/providers/product_provider.dart';
import 'package:sukunin_app/providers/cart_provider.dart';
import 'package:sukunin_app/providers/address_provider.dart';
import 'package:sukunin_app/providers/notification_provider.dart';
import 'package:sukunin_app/services/fcm_service.dart';
import 'package:sukunin_app/screens/splash_screen.dart';
import 'package:sukunin_app/screens/no_internet_screen.dart';
import 'package:sukunin_app/screens/login_screen.dart';
import 'package:sukunin_app/screens/register_screen.dart';
import 'package:sukunin_app/screens/forgot_password_screen.dart';
import 'package:sukunin_app/screens/home_screen.dart';
import 'package:sukunin_app/screens/cart_screen.dart';
import 'package:sukunin_app/screens/seller_dashboard.dart';
import 'package:sukunin_app/screens/add_product_screen.dart';
import 'package:sukunin_app/screens/address_list_screen.dart';
import 'package:sukunin_app/screens/add_address_screen.dart';
import 'package:sukunin_app/screens/edit_address_screen.dart';
import 'package:sukunin_app/screens/order_notification_screen.dart';
import 'package:sukunin_app/screens/order_history_screen.dart';
import 'package:sukunin_app/screens/notification_list_screen.dart';
import 'package:sukunin_app/screens/product_detail_screen.dart';
import 'package:sukunin_app/screens/add_variant_screen.dart';
import 'package:sukunin_app/screens/edit_variant_screen.dart';
import 'package:sukunin_app/screens/profile_screen.dart';
import 'package:sukunin_app/screens/edit_profile_screen.dart';
import 'package:sukunin_app/screens/checkout_screen.dart';
import 'package:sukunin_app/screens/order_detail_screen.dart';
import 'package:sukunin_app/utils/constants.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  
  // Initialize FCM Services (Firebase setup, local notifications, foreground & background listeners)
  await FcmService.init();
  
  // Request notification permissions from the user
  await FcmService.requestPermissions();

  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AuthProvider()),
        ChangeNotifierProvider(create: (_) => ProductProvider()),
        ChangeNotifierProvider(create: (_) => CartProvider()),
        ChangeNotifierProvider(create: (_) => AddressProvider()),
        ChangeNotifierProvider(create: (_) => NotificationProvider()),
      ],
      child: MaterialApp(
        title: 'Sukunin App',
        theme: ThemeData(
          useMaterial3: true,
          scaffoldBackgroundColor: Constants.backgroundColor,
          colorScheme: ColorScheme.fromSeed(
            seedColor: Constants.primaryColor,
            primary: Constants.primaryColor,
            secondary: Constants.accentColor,
          ),
          appBarTheme: const AppBarTheme(
            backgroundColor: Constants.primaryColor,
            foregroundColor: Colors.white,
            centerTitle: true,
          ),
          elevatedButtonTheme: ElevatedButtonThemeData(
            style: ElevatedButton.styleFrom(
              backgroundColor: Constants.primaryColor,
              foregroundColor: Colors.white,
            ),
          ),
          floatingActionButtonTheme: const FloatingActionButtonThemeData(
            backgroundColor: Constants.primaryColor,
            foregroundColor: Colors.white,
          ),
        ),
        debugShowCheckedModeBanner: false,
        initialRoute: '/',

        routes: {
          '/': (context) => const SplashScreen(),
          '/splash': (context) => const SplashScreen(),
          '/no-internet': (context) => const NoInternetScreen(),
          '/login': (context) => const LoginScreen(),
          '/register': (context) => const RegisterScreen(),
          '/forgot-password': (context) => const ForgotPasswordScreen(),
          '/home': (context) => const HomeScreen(),
          '/cart': (context) => const CartScreen(),
          '/seller-dashboard': (context) => const SellerDashboard(),
          '/add-product': (context) => const AddProductScreen(),
          '/addresses': (context) => const AddressListScreen(),
          '/add-address': (context) => const AddAddressScreen(),
          '/edit-address': (context) => const EditAddressScreen(),
          '/order-notifications': (context) => const OrderNotificationScreen(),
          '/order-history': (context) => const OrderHistoryScreen(),
          '/notifications': (context) => const NotificationListScreen(),
          '/product-detail': (context) => const ProductDetailScreen(),
          '/add-variant': (context) => const AddVariantScreen(),
          '/edit-variant': (context) => const EditVariantScreen(),
          '/profile': (context) => const ProfileScreen(),
          '/edit-profile': (context) => const EditProfileScreen(),
          '/checkout': (context) => const CheckoutScreen(),
          '/order-detail': (context) => const OrderDetailScreen(),
        },
      ),
    );
  }
}
