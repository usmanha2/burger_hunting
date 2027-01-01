import 'package:flutter/material.dart';

class AppColors {
  // Variasi pelbagai ton Oren & Emas
  static const Color burntOrange = Color(0xFFD84315);    // Oren kemerahan (gelap)
  static const Color vibrantOrange = Color(0xFFF57C00);  // Oren utama (tengah)
  static const Color tangerine = Color(0xFFFF9800);      // Oren cerah
  static const Color amberGold = Color(0xFFFFB300);      // Kuning keemasan
  static const Color brightYellow = Color(0xFFFFEB3B);   // Kuning terang untuk tajuk/highlight
  static const Color warmCream = Color(0xFFFFF8E1);      // Latar belakang lembut untuk borang
  static const Color deepCharcoal = Color(0xFF212121);   // Teks gelap

  // Gradien latar belakang berlapis (seperti poster rujukan)
  static const LinearGradient heroGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [
      burntOrange,
      vibrantOrange,
      amberGold,
    ],
    stops: [0.0, 0.55, 1.0],
  );

  // Gradien untuk butang utama
  static const LinearGradient buttonGradient = LinearGradient(
    begin: Alignment.centerLeft,
    end: Alignment.centerRight,
    colors: [
      burntOrange,
      vibrantOrange,
    ],
  );
}