import 'dart:convert';
import 'dart:typed_data';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import '../widgets/floating_bottom_nav.dart';
import 'chat_screen.dart';

class InboxScreen extends StatelessWidget {
  const InboxScreen({super.key});

  String _formatTimestamp(Timestamp? timestamp) {
    if (timestamp == null) return '';
    final date = timestamp.toDate();
    final now = DateTime.now();
    final isToday = date.year == now.year &&
        date.month == now.month &&
        date.day == now.day;

    if (isToday) {
      final hour = date.hour > 12
          ? date.hour - 12
          : (date.hour == 0 ? 12 : date.hour);
      final minute = date.minute.toString().padLeft(2, '0');
      final period = date.hour >= 12 ? 'PM' : 'AM';
      return '$hour:$minute $period';
    }
    return '${date.day}/${date.month}/${date.year}';
  }

  Widget _buildAvatar({
    required String name,
    required Uint8List? selfieBytes,
    required bool isVerified,
    required bool isVendorViewing,
  }) {
    return Stack(
      children: [
        CircleAvatar(
          radius: 26,
          backgroundColor: AppColors.vibrantOrange.withValues(alpha: 0.15),
          backgroundImage:
          selfieBytes != null ? MemoryImage(selfieBytes) : null,
          child: selfieBytes == null
              ? Icon(
            isVendorViewing ? Icons.person : Icons.storefront_rounded,
            color: AppColors.burntOrange,
            size: 26,
          )
              : null,
        ),
        if (isVendorViewing && isVerified)
          Positioned(
            right: 0,
            bottom: 0,
            child: Container(
              padding: const EdgeInsets.all(2),
              decoration: const BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.verified_rounded,
                color: Colors.green,
                size: 16,
              ),
            ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final currentUser = FirebaseAuth.instance.currentUser;

    if (currentUser == null) {
      return const Scaffold(
        body: Center(child: Text('Please log in to view messages.')),
      );
    }

    return Scaffold(
      backgroundColor: AppColors.warmCream,
      extendBody: true,
      bottomNavigationBar: FloatingBottomNav(
        currentRoute: 'inbox',
        currentUserName: currentUser.displayName ?? 'Burger Hunter',
      ),
      appBar: AppBar(
        title: const Text(
          'Inbox',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        backgroundColor: AppColors.burntOrange,
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance
            .collection('chats')
            .where('participants', arrayContains: currentUser.uid)
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(
              child: CircularProgressIndicator(color: AppColors.vibrantOrange),
            );
          }

          if (snapshot.hasError) {
            return Center(
              child: Text('Error loading messages: ${snapshot.error}'),
            );
          }

          final docs = snapshot.data?.docs ?? [];

          // Susun perbualan dari yang paling baharu menggunakan 'updatedAt'
          docs.sort((a, b) {
            final aData = a.data() as Map<String, dynamic>;
            final bData = b.data() as Map<String, dynamic>;
            final aTime = aData['updatedAt'] as Timestamp?;
            final bTime = bData['updatedAt'] as Timestamp?;
            if (aTime == null && bTime == null) return 0;
            if (aTime == null) return 1;
            if (bTime == null) return -1;
            return bTime.compareTo(aTime);
          });

          if (docs.isEmpty) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.chat_bubble_outline,
                    size: 64,
                    color: AppColors.burntOrange.withValues(alpha: 0.4),
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'No conversations yet',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: Colors.black54,
                    ),
                  ),
                ],
              ),
            );
          }

          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(0, 8, 0, 100),
            itemCount: docs.length,
            separatorBuilder: (_, __) => const Divider(height: 1, indent: 80),
            itemBuilder: (context, index) {
              final chatDoc = docs[index];
              final data = chatDoc.data() as Map<String, dynamic>;

              final stallId = (data['stallId'] ?? '') as String;
              final stallName = (data['stallName'] ?? 'Burger Stall') as String;
              final vendorId = (data['vendorId'] ?? '') as String;
              final customerId = (data['customerId'] ?? '') as String;
              final customerName =
              (data['customerName'] ?? 'Customer') as String;

              final isVendorViewing = currentUser.uid == vendorId;
              final lastMessage = (data['lastMessage'] ?? '') as String;
              final lastTime =
              _formatTimestamp(data['updatedAt'] as Timestamp?);
              final isUnread = (data['hasUnread'] == true) &&
                  (data['lastSenderId'] != currentUser.uid);

              return FutureBuilder<DocumentSnapshot>(
                // Jika peniaga yang buka Inbox, ambil swafoto pembeli dari users/{customerId}
                future: (isVendorViewing && customerId.isNotEmpty)
                    ? FirebaseFirestore.instance
                    .collection('users')
                    .doc(customerId)
                    .get()
                    : null,
                builder: (context, userSnap) {
                  String resolvedCustomerName = customerName;
                  Uint8List? customerSelfieBytes;
                  bool isCustomerFaceVerified = false;

                  if (userSnap.hasData && userSnap.data!.exists) {
                    final userData =
                    userSnap.data!.data() as Map<String, dynamic>;
                    resolvedCustomerName = userData['name'] ??
                        userData['fullName'] ??
                        customerName;
                    isCustomerFaceVerified =
                        userData['isFaceVerified'] == true;

                    final selfieBase64 = userData['selfieBase64'] as String?;
                    if (selfieBase64 != null && selfieBase64.isNotEmpty) {
                      try {
                        customerSelfieBytes = base64Decode(selfieBase64);
                      } catch (_) {}
                    }
                  }

                  final titleText =
                  isVendorViewing ? resolvedCustomerName : stallName;

                  return ListTile(
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 6,
                    ),
                    leading: _buildAvatar(
                      name: titleText,
                      selfieBytes: customerSelfieBytes,
                      isVerified: isCustomerFaceVerified,
                      isVendorViewing: isVendorViewing,
                    ),
                    title: Row(
                      children: [
                        Expanded(
                          child: Text(
                            titleText,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontWeight: isUnread
                                  ? FontWeight.bold
                                  : FontWeight.w600,
                              fontSize: 16,
                            ),
                          ),
                        ),
                        Text(
                          lastTime,
                          style: TextStyle(
                            fontSize: 12,
                            color: isUnread
                                ? AppColors.vibrantOrange
                                : Colors.grey[600],
                            fontWeight: isUnread
                                ? FontWeight.bold
                                : FontWeight.normal,
                          ),
                        ),
                      ],
                    ),
                    subtitle: Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              lastMessage,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: isUnread
                                    ? Colors.black87
                                    : Colors.grey[600],
                                fontWeight: isUnread
                                    ? FontWeight.w600
                                    : FontWeight.normal,
                              ),
                            ),
                          ),
                          if (isUnread)
                            Container(
                              margin: const EdgeInsets.only(left: 8),
                              width: 10,
                              height: 10,
                              decoration: const BoxDecoration(
                                color: AppColors.vibrantOrange,
                                shape: BoxShape.circle,
                              ),
                            ),
                        ],
                      ),
                    ),
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => ChatScreen(
                            chatId: chatDoc.id,
                            stallId: stallId,
                            stallName: stallName,
                            vendorId: vendorId,
                            customerId: customerId,
                            customerName: resolvedCustomerName,
                          ),
                        ),
                      );
                    },
                  );
                },
              );
            },
          );
        },
      ),
    );
  }
}