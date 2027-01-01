import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:provider/provider.dart';
import '../models/burger_stall.dart';
import '../providers/stall_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/floating_bottom_nav.dart';
import 'add_stall_screen.dart';
import 'chat_screen.dart';
import 'inbox_screen.dart';
import 'stall_detail_screen.dart';

class VendorDashboardScreen extends StatelessWidget {
  final String vendorName;

  const VendorDashboardScreen({
    super.key,
    required this.vendorName,
  });

  Future<void> _confirmDeleteStall(
      BuildContext context,
      String stallId,
      String stallName,
      ) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Stall?'),
        content: Text(
          'Are you sure you want to delete "$stallName"? This action cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirm == true) {
      await FirebaseFirestore.instance.collection('stalls').doc(stallId).delete();
      if (!context.mounted) return;
      Provider.of<StallProvider>(context, listen: false).fetchStalls();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Stall "$stallName" has been deleted.'),
          backgroundColor: AppColors.burntOrange,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final currentUid = FirebaseAuth.instance.currentUser?.uid;

    return Scaffold(
      backgroundColor: AppColors.warmCream,
      extendBody: true,
      bottomNavigationBar: FloatingBottomNav(
        currentRoute: 'vendor',
        currentUserName: vendorName,
      ),
      appBar: AppBar(
        title: const Text(
          'Vendor Dashboard',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        backgroundColor: AppColors.burntOrange,
        foregroundColor: Colors.white,
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.chat_bubble_rounded),
            tooltip: 'Order Inbox',
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const InboxScreen()),
              );
            },
          ),
        ],
      ),
      body: currentUid == null
          ? const Center(child: Text('Please log in again.'))
          : StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance
            .collection('stalls')
            .where('vendorId', isEqualTo: currentUid)
            .snapshots(),
        builder: (context, stallSnapshot) {
          if (stallSnapshot.connectionState == ConnectionState.waiting) {
            return const Center(
              child: CircularProgressIndicator(
                color: AppColors.vibrantOrange,
              ),
            );
          }

          final docs = stallSnapshot.data?.docs ?? [];
          int totalSupport = 0;
          int openStallsCount = 0;

          for (final doc in docs) {
            final data = doc.data() as Map<String, dynamic>;
            totalSupport += (data['supportCount'] ?? 0) as int;
            if (data['isOpen'] == true) {
              openStallsCount++;
            }
          }

          return StreamBuilder<QuerySnapshot>(
            stream: FirebaseFirestore.instance
                .collection('chats')
                .where('vendorId', isEqualTo: currentUid)
                .snapshots(),
            builder: (context, chatSnapshot) {
              final chatDocs = chatSnapshot.data?.docs ?? [];
              int activeOrdersCount = 0;
              int todayOrdersCount = 0;
              final now = DateTime.now();

              final List<QueryDocumentSnapshot> activeOrderDocs = [];

              for (final cDoc in chatDocs) {
                final cData = cDoc.data() as Map<String, dynamic>;
                final status = cData['orderStatus'] as String?;
                final updatedAt = cData['updatedAt'] as Timestamp?;

                if (status == 'pending' ||
                    status == 'cooking' ||
                    status == 'ready') {
                  activeOrdersCount++;
                  activeOrderDocs.add(cDoc);
                }

                if (updatedAt != null && status != null) {
                  final dt = updatedAt.toDate();
                  if (dt.year == now.year &&
                      dt.month == now.month &&
                      dt.day == now.day) {
                    todayOrdersCount++;
                  }
                }
              }

              return SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 145),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Kad Alu-aluan Peniaga (UN SDG 8)
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        gradient: AppColors.heroGradient,
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Welcome, $vendorName',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 18,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          const SizedBox(height: 4),
                          const Text(
                            'Manage your burger stalls & track customer orders (UN SDG 8).',
                            style: TextStyle(
                              color: AppColors.brightYellow,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Grid 4 Kad Statistik Utama
                    Row(
                      children: [
                        Expanded(
                          child: _buildStatCard(
                            icon: Icons.storefront_rounded,
                            label: 'Open Stalls',
                            value: '$openStallsCount / ${docs.length}',
                            color: AppColors.burntOrange,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _buildStatCard(
                            icon: Icons.outdoor_grill_rounded,
                            label: 'Active Orders',
                            value: '$activeOrdersCount',
                            color: Colors.orange.shade800,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: _buildStatCard(
                            icon: Icons.receipt_long_rounded,
                            label: 'Orders Today',
                            value: '$todayOrdersCount',
                            color: Colors.blue.shade700,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _buildStatCard(
                            icon: Icons.thumb_up_alt_rounded,
                            label: 'Total Support',
                            value: '$totalSupport',
                            color: Colors.green.shade700,
                          ),
                        ),
                      ],
                    ),

                    // Seksyen Tempahan Aktif Pantas (jika ada pelanggan sedang order)
                    if (activeOrderDocs.isNotEmpty) ...[
                      const SizedBox(height: 22),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'Orders Needing Action',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w900,
                              color: AppColors.burntOrange,
                            ),
                          ),
                          TextButton(
                            onPressed: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => const InboxScreen(),
                                ),
                              );
                            },
                            child: const Text(
                              'View Inbox',
                              style: TextStyle(
                                color: AppColors.vibrantOrange,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      ...activeOrderDocs.map((orderDoc) {
                        final oData =
                        orderDoc.data() as Map<String, dynamic>;
                        final status =
                        (oData['orderStatus'] ?? 'pending') as String;
                        final customerName =
                        (oData['customerName'] ?? 'Customer')
                        as String;
                        final stallName =
                        (oData['stallName'] ?? 'Stall') as String;

                        String statusLabel;
                        Color statusColor;
                        if (status == 'cooking') {
                          statusLabel = 'COOKING';
                          statusColor = Colors.orange.shade800;
                        } else if (status == 'ready') {
                          statusLabel = 'READY';
                          statusColor = Colors.green.shade700;
                        } else {
                          statusLabel = 'NEW ORDER';
                          statusColor = AppColors.burntOrange;
                        }

                        return Card(
                          margin: const EdgeInsets.only(bottom: 10),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                            side: BorderSide(
                              color: statusColor.withValues(alpha: 0.4),
                              width: 1.2,
                            ),
                          ),
                          child: ListTile(
                            leading: CircleAvatar(
                              backgroundColor:
                              statusColor.withValues(alpha: 0.15),
                              child: Icon(
                                Icons.lunch_dining_rounded,
                                color: statusColor,
                              ),
                            ),
                            title: Text(
                              customerName,
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                color: AppColors.burntOrange,
                              ),
                            ),
                            subtitle: Text(
                              '$stallName • Tap to update status',
                              style: const TextStyle(fontSize: 12),
                            ),
                            trailing: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: statusColor,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                statusLabel,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                            onTap: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => ChatScreen(
                                    chatId: orderDoc.id,
                                    stallId: oData['stallId'] ?? '',
                                    stallName: stallName,
                                    vendorId: currentUid,
                                    customerId:
                                    oData['customerId'] ?? '',
                                    customerName: customerName,
                                  ),
                                ),
                              );
                            },
                          ),
                        );
                      }),
                    ],

                    const SizedBox(height: 22),

                    // Tajuk Senarai Gerai Saya
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'My Stalls',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w900,
                            color: AppColors.burntOrange,
                          ),
                        ),
                        TextButton.icon(
                          onPressed: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => const AddStallScreen(),
                              ),
                            );
                          },
                          icon: const Icon(Icons.add_circle_outline,
                              size: 18),
                          label: const Text('Add New'),
                          style: TextButton.styleFrom(
                            foregroundColor: AppColors.vibrantOrange,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),

                    if (docs.isEmpty)
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(24),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Column(
                          children: [
                            Icon(
                              Icons.store_mall_directory_outlined,
                              size: 56,
                              color: AppColors.vibrantOrange
                                  .withValues(alpha: 0.5),
                            ),
                            const SizedBox(height: 10),
                            const Text(
                              "You haven't registered any stalls yet.",
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                color: AppColors.burntOrange,
                              ),
                            ),
                            const SizedBox(height: 6),
                            const Text(
                              'Tap the button below to start promoting your burger stall.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 13,
                                color: Colors.black54,
                              ),
                            ),
                          ],
                        ),
                      )
                    else
                      ListView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: docs.length,
                        itemBuilder: (context, index) {
                          final doc = docs[index];
                          final data =
                          doc.data() as Map<String, dynamic>;
                          final stallObj = BurgerStall.fromFirestore(doc);
                          final name =
                              data['name'] ?? 'Unnamed Stall';
                          final location = data['location'] ?? '-';
                          final priceRange = data['priceRange'] ?? '-';
                          final supportCount = data['supportCount'] ?? 0;
                          final imageBase64 =
                          data['imageBase64'] as String?;
                          final isOpen = data['isOpen'] == true;

                          return Card(
                            margin: const EdgeInsets.only(bottom: 14),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                              side: BorderSide(
                                color: isOpen
                                    ? Colors.green.shade300
                                    : Colors.grey.shade300,
                              ),
                            ),
                            child: Padding(
                              padding: const EdgeInsets.all(12),
                              child: Column(
                                children: [
                                  InkWell(
                                    borderRadius:
                                    BorderRadius.circular(12),
                                    onTap: () {
                                      Navigator.push(
                                        context,
                                        MaterialPageRoute(
                                          builder: (_) => StallDetailScreen(
                                            stall: stallObj,
                                            currentUserName: vendorName,
                                          ),
                                        ),
                                      );
                                    },
                                    child: Row(
                                      children: [
                                        ClipRRect(
                                          borderRadius:
                                          BorderRadius.circular(12),
                                          child: (imageBase64 != null &&
                                              imageBase64.isNotEmpty)
                                              ? Image.memory(
                                            base64Decode(
                                                imageBase64),
                                            width: 68,
                                            height: 68,
                                            fit: BoxFit.cover,
                                          )
                                              : Container(
                                            width: 68,
                                            height: 68,
                                            color: AppColors
                                                .vibrantOrange
                                                .withValues(
                                                alpha: 0.15),
                                            child: const Icon(
                                              Icons
                                                  .lunch_dining_rounded,
                                              color: AppColors
                                                  .burntOrange,
                                              size: 32,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 12),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                name,
                                                style: const TextStyle(
                                                  fontSize: 16,
                                                  fontWeight:
                                                  FontWeight.w900,
                                                  color: AppColors
                                                      .burntOrange,
                                                ),
                                                maxLines: 1,
                                                overflow:
                                                TextOverflow.ellipsis,
                                              ),
                                              const SizedBox(height: 3),
                                              Text(
                                                location,
                                                maxLines: 1,
                                                overflow:
                                                TextOverflow.ellipsis,
                                                style: const TextStyle(
                                                  fontSize: 12,
                                                  color: Colors.black54,
                                                ),
                                              ),
                                              const SizedBox(height: 4),
                                              Text(
                                                '$priceRange • $supportCount supporters',
                                                style: const TextStyle(
                                                  fontSize: 12,
                                                  fontWeight:
                                                  FontWeight.w700,
                                                  color: AppColors
                                                      .vibrantOrange,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        // Suis Buka / Tutup Pantas
                                        Column(
                                          children: [
                                            Switch(
                                              value: isOpen,
                                              activeThumbColor:
                                              Colors.green.shade700,
                                              onChanged: (_) async {
                                                await Provider.of<
                                                    StallProvider>(
                                                  context,
                                                  listen: false,
                                                ).toggleStallStatus(
                                                    doc.id, isOpen);
                                              },
                                            ),
                                            Text(
                                              isOpen ? 'OPEN' : 'CLOSED',
                                              style: TextStyle(
                                                fontSize: 10,
                                                fontWeight:
                                                FontWeight.w900,
                                                color: isOpen
                                                    ? Colors
                                                    .green.shade700
                                                    : Colors.red.shade700,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                  const Divider(height: 18),
                                  // Bar Tindakan Pantas Gerai
                                  Row(
                                    mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                    children: [
                                      TextButton.icon(
                                        onPressed: () {
                                          Navigator.push(
                                            context,
                                            MaterialPageRoute(
                                              builder: (_) =>
                                                  StallDetailScreen(
                                                    stall: stallObj,
                                                    currentUserName:
                                                    vendorName,
                                                  ),
                                            ),
                                          );
                                        },
                                        icon: const Icon(
                                          Icons.restaurant_menu_rounded,
                                          size: 16,
                                        ),
                                        label: const Text(
                                          'Manage Menu',
                                          style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                        style: TextButton.styleFrom(
                                          foregroundColor:
                                          AppColors.burntOrange,
                                        ),
                                      ),
                                      TextButton.icon(
                                        onPressed: () {
                                          Navigator.push(
                                            context,
                                            MaterialPageRoute(
                                              builder: (_) => AddStallScreen(
                                                existingStall: stallObj,
                                              ),
                                            ),
                                          );
                                        },
                                        icon: const Icon(
                                          Icons.edit_rounded,
                                          size: 16,
                                        ),
                                        label: const Text(
                                          'Edit Info',
                                          style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                        style: TextButton.styleFrom(
                                          foregroundColor:
                                          Colors.blue.shade700,
                                        ),
                                      ),
                                      TextButton.icon(
                                        onPressed: () =>
                                            _confirmDeleteStall(
                                              context,
                                              doc.id,
                                              name,
                                            ),
                                        icon: const Icon(
                                          Icons.delete_outline_rounded,
                                          size: 16,
                                        ),
                                        label: const Text(
                                          'Delete',
                                          style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                        style: TextButton.styleFrom(
                                          foregroundColor: Colors.red,
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                  ],
                ),
              );
            },
          );
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const AddStallScreen()),
          );
        },
        backgroundColor: AppColors.burntOrange,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add_business_rounded),
        label: const Text(
          'Add Stall',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
      ),
    );
  }

  Widget _buildStatCard({
    required IconData icon,
    required String label,
    required String value,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 26),
          const SizedBox(height: 8),
          Text(
            value,
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w900,
              color: color,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: const TextStyle(
              fontSize: 12,
              color: Colors.black54,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}