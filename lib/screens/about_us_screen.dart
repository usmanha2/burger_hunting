import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import '../widgets/floating_bottom_nav.dart';

class AboutUsScreen extends StatelessWidget {
  const AboutUsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.warmCream,
      extendBody: true,
      bottomNavigationBar: const FloatingBottomNav(currentRoute: 'about'),
      appBar: AppBar(
        title: const Text(
          'About Us',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        backgroundColor: AppColors.burntOrange,
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 105),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            const SizedBox(height: 10),
            // Ikon / Logo Aplikasi
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: AppColors.burntOrange.withValues(alpha: 0.12),
                shape: BoxShape.circle,
                border: Border.all(
                  color: AppColors.vibrantOrange.withValues(alpha: 0.35),
                  width: 2,
                ),
              ),
              child: const Icon(
                Icons.lunch_dining_rounded,
                size: 72,
                color: AppColors.burntOrange,
              ),
            ),
            const SizedBox(height: 14),
            const Text(
              'BurgerHunting',
              style: TextStyle(
                fontSize: 26,
                fontWeight: FontWeight.w900,
                color: AppColors.burntOrange,
              ),
            ),
            const SizedBox(height: 4),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              decoration: BoxDecoration(
                color: AppColors.vibrantOrange.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(20),
              ),
              child: const Text(
                'Version 1.1.0 • UN SDG 8 Initiative',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: AppColors.burntOrange,
                ),
              ),
            ),
            const SizedBox(height: 22),

            // Kad Misi & Tujuan (UN SDG 8)
            _buildInfoCard(
              icon: Icons.storefront_rounded,
              title: 'Our Mission (UN SDG 8)',
              content:
              'BurgerHunting connects burger lovers with nearby local street stall vendors. This app was built to support micro-economic growth, small vendor digitalization, and community entrepreneurship in line with UN SDG 8 (Decent Work and Economic Growth).',
            ),
            const SizedBox(height: 14),

            // Kad Ciri Utama Terbaharu
            _buildInfoCard(
              icon: Icons.auto_awesome_rounded,
              title: 'What We Offer',
              content:
              '• Interactive Stall Map: Find open burger stalls nearby & launch directions directly in Google Maps.\n'
                  '• Orders & Special Requests: Browse menus, add custom notes (e.g., no veggies, extra sauce), and send directly to the vendor.\n'
                  '• Real-Time Order Tracker: Track order status from Pending Confirmation, Cooking, to Ready for Pickup.\n'
                  '• Trusted Community: Buyer selfie face verification plus transparent community reviews & support.',
            ),
            const SizedBox(height: 14),

            // Kad Dashboard Peniaga
            _buildInfoCard(
              icon: Icons.dashboard_rounded,
              title: 'For Local Vendors',
              content:
              'Micro-vendors can manage live open/closed stall status, update photos and menu prices, and monitor daily order statistics through the Vendor Dashboard.',
            ),
            const SizedBox(height: 14),

            // Kad Pembangun
            _buildInfoCard(
              icon: Icons.code_rounded,
              title: 'Developed By',
              content:
              'Developed by the BurgerHunting Development Team.\nFor questions, feedback, or improvement suggestions, reach out to us via the in-app support channel.',
            ),
            const SizedBox(height: 26),
            Text(
              '© 2026 BurgerHunting. All rights reserved.',
              style: TextStyle(
                fontSize: 12,
                color: Colors.grey[600],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInfoCard({
    required IconData icon,
    required String title,
    required String content,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: AppColors.amberGold.withValues(alpha: 0.35),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: AppColors.vibrantOrange.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(icon, color: AppColors.burntOrange, size: 20),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w900,
                    color: AppColors.burntOrange,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            content,
            style: TextStyle(
              fontSize: 14,
              height: 1.55,
              color: Colors.grey[800],
            ),
          ),
        ],
      ),
    );
  }
}