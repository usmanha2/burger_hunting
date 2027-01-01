import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:provider/provider.dart';
import '../providers/stall_provider.dart';
import '../theme/app_theme.dart';
import 'stall_detail_screen.dart';
import '../widgets/floating_bottom_nav.dart';

class SupportedStallsScreen extends StatelessWidget {
  final String currentUserName;

  const SupportedStallsScreen({
    super.key,
    required this.currentUserName,
  });

  @override
  Widget build(BuildContext context) {
    final currentUid = FirebaseAuth.instance.currentUser?.uid;

    return Scaffold(
      backgroundColor: AppColors.warmCream,
      appBar: AppBar(
        title: const Text(
          'Supported Stalls',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        backgroundColor: AppColors.burntOrange,
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      body: currentUid == null
          ? const Center(child: Text('Please log in again.'))
          : Consumer<StallProvider>(
        builder: (context, provider, _) {
          // Tapis hanya gerai yang mengandungi UID pengguna semasa dalam supportedBy
          final supportedStalls = provider.stalls
              .where((stall) => stall.supportedBy.contains(currentUid))
              .toList();

          if (supportedStalls.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24.0),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.thumb_up_off_alt_rounded,
                      size: 72,
                      color: AppColors.vibrantOrange.withValues(alpha: 0.5),
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      "You haven't supported any stalls yet.",
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: AppColors.burntOrange,
                      ),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'Tap the "Support Stall" button on the home screen to save your favorite stalls here!',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.black54),
                    ),
                  ],
                ),
              ),
            );
          }

          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: supportedStalls.length,
            itemBuilder: (context, index) {
              final stall = supportedStalls[index];
              return Card(
                elevation: 3,
                margin: const EdgeInsets.only(bottom: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: BorderSide(
                    color: AppColors.amberGold.withValues(alpha: 0.4),
                  ),
                ),
                child: ListTile(
                  contentPadding: const EdgeInsets.all(12),
                  leading: ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: (stall.imageBase64 != null &&
                        stall.imageBase64!.isNotEmpty)
                        ? Image.memory(
                      base64Decode(stall.imageBase64!),
                      width: 60,
                      height: 60,
                      fit: BoxFit.cover,
                    )
                        : Container(
                      width: 60,
                      height: 60,
                      color: AppColors.vibrantOrange
                          .withValues(alpha: 0.15),
                      child: const Icon(
                        Icons.lunch_dining_rounded,
                        color: AppColors.burntOrange,
                      ),
                    ),
                  ),
                  title: Text(
                    stall.name,
                    style: const TextStyle(
                      fontWeight: FontWeight.w900,
                      color: AppColors.burntOrange,
                    ),
                  ),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SizedBox(height: 4),
                      Text(
                        stall.location,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Must Try: ${stall.specialty}',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: Colors.black87,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                  trailing: IconButton(
                    icon: const Icon(
                      Icons.thumb_up_alt_rounded,
                      color: Colors.green,
                    ),
                    tooltip: 'Remove Support',
                    onPressed: () async {
                      await provider.toggleSupportStall(
                        stall.id,
                        currentUid,
                      );
                      if (!context.mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            'Support for ${stall.name} removed.',
                          ),
                          backgroundColor: AppColors.burntOrange,
                          duration: const Duration(seconds: 1),
                        ),
                      );
                    },
                  ),
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => StallDetailScreen(
                          stall: stall,
                          currentUserName: currentUserName,
                        ),
                      ),
                    );
                  },
                ),
              );
            },
          );
        },
      ),
    );
  }
}