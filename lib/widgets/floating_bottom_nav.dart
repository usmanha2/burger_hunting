import 'dart:ui';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import '../screens/all_stalls_map_screen.dart';
import '../screens/home_screen.dart';
import '../screens/inbox_screen.dart';
import '../screens/profile_screen.dart';
import '../screens/welcome_screen.dart';
import '../theme/app_theme.dart';

class FloatingBottomNav extends StatelessWidget {
  final String currentRoute; // 'home', 'map', 'inbox', 'profile', 'about', 'vendor', 'detail'
  final String currentUserName;

  const FloatingBottomNav({
    super.key,
    required this.currentRoute,
    this.currentUserName = 'Burger Hunter',
  });

  Future<void> _confirmAndLogout(BuildContext context) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Log Out?'),
        content: const Text('Are you sure you want to log out of this account?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.burntOrange,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Log Out'),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    await FirebaseAuth.instance.signOut();
    if (!context.mounted) return;
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => const WelcomeScreen()),
      (route) => false,
    );
  }

  Widget _buildNavItem({
    required BuildContext context,
    required IconData icon,
    required String label,
    required String routeKey,
    required VoidCallback onTap,
    int badgeCount = 0,
  }) {
    final isActive = currentRoute == routeKey;

    return Expanded(
      child: InkWell(
        onTap: isActive ? null : onTap,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: isActive
              ? BoxDecoration(
            color: AppColors.vibrantOrange.withValues(alpha: 0.16),
            borderRadius: BorderRadius.circular(20),
          )
              : null,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  Icon(
                    icon,
                    color: isActive
                        ? AppColors.vibrantOrange
                        : AppColors.burntOrange,
                    size: 22,
                  ),
                  if (badgeCount > 0)
                    Positioned(
                      right: -6,
                      top: -4,
                      child: Container(
                        padding: const EdgeInsets.all(3.5),
                        decoration: const BoxDecoration(
                          color: Colors.redAccent,
                          shape: BoxShape.circle,
                        ),
                        child: Text(
                          '$badgeCount',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 9,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 3),
              Text(
                label,
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: isActive ? FontWeight.w900 : FontWeight.w700,
                  color: isActive
                      ? AppColors.vibrantOrange
                      : AppColors.burntOrange,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final currentUid = FirebaseAuth.instance.currentUser?.uid;

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(28),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.74),
                borderRadius: BorderRadius.circular(28),
                border: Border.all(
                  color: AppColors.burntOrange.withValues(alpha: 0.25),
                  width: 1.2,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.12),
                    blurRadius: 16,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: Row(
                children: [
                  _buildNavItem(
                    context: context,
                    icon: Icons.home_rounded,
                    label: 'Home',
                    routeKey: 'home',
                    onTap: () {
                      Navigator.pushAndRemoveUntil(
                        context,
                        MaterialPageRoute(builder: (_) => const HomeScreen()),
                            (route) => false,
                      );
                    },
                  ),
                  _buildNavItem(
                    context: context,
                    icon: Icons.map_rounded,
                    label: 'Map',
                    routeKey: 'map',
                    onTap: () {
                      Navigator.pushReplacement(
                        context,
                        MaterialPageRoute(
                          builder: (_) => AllStallsMapScreen(
                            currentUserName: currentUserName,
                          ),
                        ),
                      );
                    },
                  ),
                  StreamBuilder<QuerySnapshot>(
                    stream: currentUid == null
                        ? null
                        : FirebaseFirestore.instance
                        .collection('chats')
                        .where('participants', arrayContains: currentUid)
                        .snapshots(),
                    builder: (context, snapshot) {
                      int unreadCount = 0;
                      if (snapshot.hasData && currentUid != null) {
                        for (final doc in snapshot.data!.docs) {
                          final d = doc.data() as Map<String, dynamic>;
                          if (d['hasUnread'] == true &&
                              d['lastSenderId'] != currentUid) {
                            unreadCount++;
                          }
                        }
                      }
                      return _buildNavItem(
                        context: context,
                        icon: Icons.chat_bubble_rounded,
                        label: 'Inbox',
                        routeKey: 'inbox',
                        badgeCount: unreadCount,
                        onTap: () {
                          Navigator.pushReplacement(
                            context,
                            MaterialPageRoute(
                              builder: (_) => const InboxScreen(),
                            ),
                          );
                        },
                      );
                    },
                  ),
                  _buildNavItem(
                    context: context,
                    icon: Icons.account_circle_rounded,
                    label: 'Profile',
                    routeKey: 'profile',
                    onTap: () {
                      Navigator.pushReplacement(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const ProfileScreen(),
                        ),
                      );
                    },
                  ),
                  _buildNavItem(
                    context: context,
                    icon: Icons.logout_rounded,
                    label: 'Log Out',
                    routeKey: 'logout',
                    onTap: () => _confirmAndLogout(context),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}