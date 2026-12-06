import 'package:flutter/material.dart';

class AppColors {
  static const Color primary = Color(0xFF2196F3); // Biru
  static const Color primaryDark = Color(0xFF1976D2);
  static const Color primaryLight = Color(0xFFE3F2FD); // Biru muda

  static const Color background = Color(0xFFFFFFFF); // Putih bersih
  static const Color surface = Color(0xFFF5F7FA); // Putih abu
  static const Color border = Color(0xFFE0E6ED);

  static const Color textPrimary = Color(0xFF1A1A1A);
  static const Color textSecondary = Color(0xFF6B7280);
  static const Color textOnPrimary = Colors.white;

  static const Color success = Color(0xFF10B981);
  static const Color error = Color(0xFFEF4444);

  // Chat
  static const Color chatBackground = Color(0xFFEFF4F9);
  static const Color bubbleMine = Color(0xFFD6ECFF);
  static const Color bubbleOther = Colors.white;

  // Warna latar status teks (nilai ARGB, disimpan sebagai int di Firestore)
  static const List<int> statusColors = [
    0xFF2196F3,
    0xFF10B981,
    0xFF8B5CF6,
    0xFFEF4444,
    0xFFF59E0B,
    0xFF1F2937,
  ];
}
