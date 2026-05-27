import 'dart:convert';
import 'package:flutter/material.dart';

class Constants {
  // Colors for Sukunin App branding
  static const Color primaryColor = Color(0xFF3F681C); // Forest Green
  static const Color accentColor = Color(0xFFF2A30F);  // Golden Amber (Chips)
  static const Color backgroundColor = Color(0xFFFCF9F2); // Cream/Ivory
  static const Color textDark = Color(0xFF1E281A); // Dark Charcoal Green

  // Local IP address of your host machine for physical device connection
  static const String baseUrl = 'http://10.115.209.156:8081/api';
  
  // WebSocket server URL for backup connection
  static const String wsUrl = 'ws://10.115.209.156:8081';

  // Helper to load product image from network, assets, or base64
  static Widget buildProductImage(
    String? imageUrl, {
    double? width,
    double? height,
    BoxFit fit = BoxFit.cover,
    Widget? fallback,
  }) {
    final Widget defaultFallback = fallback ?? Container(
      color: Colors.grey.shade100,
      alignment: Alignment.center,
      child: Center(
        child: Opacity(
          opacity: 0.8,
          child: Image.asset(
            'assets/images/logo.png',
            height: 90,
            fit: BoxFit.contain,
          ),
        ),
      ),
    );

    if (imageUrl == null || imageUrl.trim().isEmpty) {
      return defaultFallback;
    }

    final trimmed = imageUrl.trim();

    if (trimmed.startsWith('http')) {
      return Image.network(
        trimmed,
        width: width,
        height: height,
        fit: fit,
        errorBuilder: (context, error, stackTrace) => defaultFallback,
      );
    }

    if (trimmed.startsWith('assets/')) {
      return Image.asset(
        trimmed,
        width: width,
        height: height,
        fit: fit,
      );
    }

    try {
      // Handle data URL prefix if present e.g. "data:image/png;base64,iVBORw0K..."
      final cleanBase64 = trimmed.contains(',') ? trimmed.split(',').last : trimmed;
      return Image.memory(
        base64Decode(cleanBase64.trim()),
        width: width,
        height: height,
        fit: fit,
        errorBuilder: (context, error, stackTrace) => defaultFallback,
      );
    } catch (e) {
      debugPrint('Constants: Error decoding base64 image: $e');
      return defaultFallback;
    }
  }

  // Helper to get ImageProvider for user avatar (network, asset, or base64)
  static ImageProvider? getAvatarProvider(String? avatarUrl) {
    if (avatarUrl == null || avatarUrl.trim().isEmpty) return null;
    final trimmed = avatarUrl.trim();
    if (trimmed.startsWith('http')) {
      return NetworkImage(trimmed);
    }
    if (trimmed.startsWith('assets/')) {
      return AssetImage(trimmed);
    }
    try {
      final cleanBase64 = trimmed.contains(',') ? trimmed.split(',').last : trimmed;
      return MemoryImage(base64Decode(cleanBase64.trim()));
    } catch (e) {
      debugPrint('Constants: Error decoding base64 avatar: $e');
      return null;
    }
  }
}

