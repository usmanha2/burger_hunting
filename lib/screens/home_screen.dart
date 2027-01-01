import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:provider/provider.dart';
import '../providers/stall_provider.dart';
import '../services/notification_service.dart';
import '../theme/app_theme.dart';
import '../widgets/floating_bottom_nav.dart';
import 'about_us_screen.dart';
import 'chat_screen.dart';
import 'profile_screen.dart';
import 'stall_detail_screen.dart';
import 'supported_stalls_screen.dart';
import 'vendor_dashboard_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  String _userName = 'Burger Hunter';
  String _userRole = 'hunter';
  bool _isFaceVerified = true;
  StreamSubscription<QuerySnapshot>? _chatSub;
  bool _isInitialChatLoad = true;
  final Map<String, String> _lastSeenMessageMap = {};

  @override
  void initState() {
    super.initState();
    _loadUserProfile();
    _listenIncomingMessages();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Provider.of<StallProvider>(context, listen: false).fetchStalls();
    });
  }

  @override
  void dispose() {
    _chatSub?.cancel();
    super.dispose();
  }

  void _listenIncomingMessages() {
    final currentUid = FirebaseAuth.instance.currentUser?.uid;
    if (currentUid == null) return;

    _chatSub = FirebaseFirestore.instance
        .collection('chats')
        .where('participants', arrayContains: currentUid)
        .snapshots()
        .listen((snapshot) {
      if (_isInitialChatLoad) {
        for (final doc in snapshot.docs) {
          final data = doc.data();
          _lastSeenMessageMap[doc.id] = data['lastMessage'] ?? '';
        }
        _isInitialChatLoad = false;
        return;
      }

      for (final change in snapshot.docChanges) {
        if (change.type == DocumentChangeType.added ||
            change.type == DocumentChangeType.modified) {
          final data = change.doc.data();
          if (data == null) continue;

          final lastSenderId = data['lastSenderId'] ?? '';
          final lastMessage = data['lastMessage'] ?? '';
          final prevMessage = _lastSeenMessageMap[change.doc.id];

          if (lastSenderId != currentUid &&
              lastMessage.isNotEmpty &&
              lastMessage != prevMessage) {
            _lastSeenMessageMap[change.doc.id] = lastMessage;
            if (mounted) {
              _showIncomingChatPopup(change.doc.id, data, currentUid);
            }
          }
        }
      }
    });
  }

  void _showIncomingChatPopup(
      String chatId,
      Map<String, dynamic> data,
      String currentUid,
      ) {
    final isVendor = currentUid == data['vendorId'];
    final senderTitle = isVendor
        ? '${data['customerName']} (${data['stallName']})'
        : (data['stallName'] ?? 'Stall Vendor');
    final messageBody = data['lastMessage'] ?? '';

    NotificationService.showMessageNotification(
      id: chatId.hashCode,
      title: 'New Message • $senderTitle',
      body: messageBody,
    );

    ScaffoldMessenger.of(context).clearSnackBars();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.fromLTRB(16, 16, 16, 92),
        backgroundColor: AppColors.burntOrange,
        duration: const Duration(seconds: 5),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: AppColors.brightYellow, width: 1.5),
        ),
        content: Row(
          children: [
            const Icon(
              Icons.notifications_active_rounded,
              color: AppColors.brightYellow,
              size: 28,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'New Message • $senderTitle',
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      color: AppColors.brightYellow,
                      fontSize: 13,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    messageBody,
                    style: const TextStyle(color: Colors.white, fontSize: 13),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ],
        ),
        action: SnackBarAction(
          label: 'REPLY',
          textColor: AppColors.brightYellow,
          onPressed: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => ChatScreen(
                  chatId: chatId,
                  stallId: data['stallId'] ?? '',
                  stallName: data['stallName'] ?? '',
                  vendorId: data['vendorId'] ?? '',
                  customerId: data['customerId'] ?? '',
                  customerName: data['customerName'] ?? 'Customer',
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Future<void> _loadUserProfile() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    try {
      final doc = await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .get();
      if (doc.exists && mounted) {
        setState(() {
          _userName = doc.data()?['name'] ?? 'Burger Hunter';
          _userRole = doc.data()?['role'] ?? 'hunter';
          _isFaceVerified = doc.data()?['isFaceVerified'] == true;
        });
      }
    } catch (e) {
      debugPrint('Error loading user profile: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final currentUid = FirebaseAuth.instance.currentUser?.uid;

    return Scaffold(
      backgroundColor: AppColors.warmCream,
      extendBody: true,
      bottomNavigationBar: FloatingBottomNav(
        currentRoute: 'home',
        currentUserName: _userName,
      ),
      body: Column(
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(20, 48, 20, 20),
            decoration: const BoxDecoration(
              gradient: AppColors.heroGradient,
              borderRadius: BorderRadius.only(
                bottomLeft: Radius.circular(28),
                bottomRight: Radius.circular(28),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Hi, $_userName!',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 22,
                              fontWeight: FontWeight.w900,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 4),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.2),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              _userRole == 'vendor'
                                  ? 'VENDOR ACCOUNT • UN SDG 8'
                                  : 'BURGER HUNTER • UN SDG 8',
                              style: const TextStyle(
                                color: AppColors.brightYellow,
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      padding: const EdgeInsets.only(left: 6),
                      constraints: const BoxConstraints(),
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const AboutUsScreen(),
                          ),
                        );
                      },
                      icon: const Icon(
                        Icons.info_outline_rounded,
                        color: Colors.white,
                        size: 24,
                      ),
                      tooltip: 'About Us',
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                TextField(
                  onChanged: (value) {
                    Provider.of<StallProvider>(context, listen: false)
                        .setSearchQuery(value);
                  },
                  decoration: InputDecoration(
                    hintText: 'Search stall name, location, or menu...',
                    prefixIcon: const Icon(
                      Icons.search,
                      color: AppColors.burntOrange,
                    ),
                    filled: true,
                    fillColor: Colors.white,
                    contentPadding: const EdgeInsets.symmetric(vertical: 0),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Consumer<StallProvider>(
                  builder: (context, provider, _) {
                    final mySupportedCount = currentUid == null
                        ? 0
                        : provider.stalls
                        .where((s) => s.supportedBy.contains(currentUid))
                        .length;

                    return InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => SupportedStallsScreen(
                              currentUserName: _userName,
                            ),
                          ),
                        );
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.18),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color:
                            AppColors.brightYellow.withValues(alpha: 0.6),
                          ),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Row(
                              children: [
                                const Icon(
                                  Icons.thumb_up_alt_rounded,
                                  color: AppColors.brightYellow,
                                  size: 18,
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  'Supported Stalls ($mySupportedCount)',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 13,
                                  ),
                                ),
                              ],
                            ),
                            const Icon(
                              Icons.arrow_forward_ios_rounded,
                              color: AppColors.brightYellow,
                              size: 14,
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),

          // BANNER PERINGATAN PENGESAHAN SWAFOTO UNTUK PENGGUNA LAMA
          if (_userRole == 'hunter' && !_isFaceVerified)
            GestureDetector(
              onTap: () async {
                await Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const ProfileScreen()),
                );
                _loadUserProfile();
              },
              child: Container(
                width: double.infinity,
                margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                padding:
                const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: Colors.amber.shade100,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.orange.shade700, width: 1.2),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.face_retouching_natural_rounded,
                      color: Colors.orange.shade900,
                      size: 24,
                    ),
                    const SizedBox(width: 10),
                    const Expanded(
                      child: Text(
                        'Your account is not verified yet. Tap here to take a verification selfie.',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: Colors.black87,
                        ),
                      ),
                    ),
                    Icon(
                      Icons.arrow_forward_ios_rounded,
                      size: 14,
                      color: Colors.orange.shade900,
                    ),
                  ],
                ),
              ),
            ),

          Expanded(
            child: Consumer<StallProvider>(
              builder: (context, provider, _) {
                if (provider.isLoading) {
                  return const Center(
                    child: CircularProgressIndicator(
                      color: AppColors.vibrantOrange,
                    ),
                  );
                }

                if (provider.stalls.isEmpty) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24.0),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.lunch_dining_outlined,
                            size: 72,
                            color: AppColors.vibrantOrange.withValues(alpha: 0.5),
                          ),
                          const SizedBox(height: 12),
                          const Text(
                            'No burger stalls listed yet.',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: AppColors.burntOrange,
                            ),
                          ),
                          const SizedBox(height: 6),
                          const Text(
                            'Vendors can tap the Vendor Dashboard button below to register the first stall!',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: Colors.black54),
                          ),
                        ],
                      ),
                    ),
                  );
                }

                return RefreshIndicator(
                  color: AppColors.vibrantOrange,
                  onRefresh: () => provider.fetchStalls(),
                  child: ListView.builder(
                    padding: EdgeInsets.fromLTRB(
                      16,
                      16,
                      16,
                      _userRole == 'vendor' ? 148 : 100,
                    ),
                    itemCount: provider.stalls.length,
                    itemBuilder: (context, index) {
                      final stall = provider.stalls[index];

                      return StreamBuilder<DocumentSnapshot>(
                        stream: FirebaseFirestore.instance
                            .collection('stalls')
                            .doc(stall.id)
                            .snapshots(),
                        builder: (context, liveSnap) {
                          bool isOpen = stall.isOpen;
                          if (liveSnap.hasData && liveSnap.data!.exists) {
                            final d =
                            liveSnap.data!.data() as Map<String, dynamic>?;
                            if (d != null && d.containsKey('isOpen')) {
                              isOpen = d['isOpen'] == true;
                            }
                          }

                          return InkWell(
                            borderRadius: BorderRadius.circular(16),
                            onTap: () async {
                              await Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => StallDetailScreen(
                                    stall: stall,
                                    currentUserName: _userName,
                                  ),
                                ),
                              );
                              if (context.mounted) {
                                provider.fetchStalls();
                              }
                            },
                            child: Card(
                              elevation: 3,
                              margin: const EdgeInsets.only(bottom: 14),
                              clipBehavior: Clip.antiAlias,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16),
                                side: BorderSide(
                                  color: isOpen
                                      ? AppColors.amberGold
                                      .withValues(alpha: 0.4)
                                      : Colors.red.shade300,
                                ),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  if (stall.imageBase64 != null &&
                                      stall.imageBase64!.isNotEmpty)
                                    Stack(
                                      children: [
                                        SizedBox(
                                          height: 230,
                                          width: double.infinity,
                                          child: ColorFiltered(
                                            colorFilter: isOpen
                                                ? const ColorFilter.mode(
                                              Colors.transparent,
                                              BlendMode.multiply,
                                            )
                                                : ColorFilter.mode(
                                              Colors.black
                                                  .withValues(alpha: 0.45),
                                              BlendMode.darken,
                                            ),
                                            child: Image.memory(
                                              base64Decode(stall.imageBase64!),
                                              fit: BoxFit.cover,
                                              gaplessPlayback: true,
                                            ),
                                          ),
                                        ),
                                        Positioned(
                                          top: 12,
                                          left: 12,
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 10,
                                              vertical: 5,
                                            ),
                                            decoration: BoxDecoration(
                                              color: isOpen
                                                  ? Colors.green.shade700
                                                  : Colors.red.shade800,
                                              borderRadius:
                                              BorderRadius.circular(20),
                                            ),
                                            child: Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                Icon(
                                                  isOpen
                                                      ? Icons.check_circle_rounded
                                                      : Icons.cancel_rounded,
                                                  color: Colors.white,
                                                  size: 13,
                                                ),
                                                const SizedBox(width: 4),
                                                Text(
                                                  isOpen ? 'OPEN' : 'CLOSED',
                                                  style: const TextStyle(
                                                    color: Colors.white,
                                                    fontWeight: FontWeight.bold,
                                                    fontSize: 11,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                        if (!isOpen)
                                          Positioned.fill(
                                            child: Center(
                                              child: Container(
                                                padding:
                                                const EdgeInsets.symmetric(
                                                  horizontal: 18,
                                                  vertical: 8,
                                                ),
                                                decoration: BoxDecoration(
                                                  color: Colors.red.shade800,
                                                  borderRadius:
                                                  BorderRadius.circular(10),
                                                  border: Border.all(
                                                    color: Colors.white,
                                                    width: 1.5,
                                                  ),
                                                ),
                                                child: const Text(
                                                  'CLOSED',
                                                  style: TextStyle(
                                                    color: Colors.white,
                                                    fontWeight: FontWeight.w900,
                                                    fontSize: 16,
                                                    letterSpacing: 1.2,
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ),
                                      ],
                                    ),
                                  Padding(
                                    padding: const EdgeInsets.all(16.0),
                                    child: Column(
                                      crossAxisAlignment:
                                      CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                          children: [
                                            Expanded(
                                              child: Text(
                                                stall.name,
                                                style: const TextStyle(
                                                  fontSize: 18,
                                                  fontWeight: FontWeight.w900,
                                                  color: AppColors.burntOrange,
                                                ),
                                              ),
                                            ),
                                            const SizedBox(width: 8),
                                            Container(
                                              padding:
                                              const EdgeInsets.symmetric(
                                                horizontal: 9,
                                                vertical: 4,
                                              ),
                                              decoration: BoxDecoration(
                                                color: isOpen
                                                    ? Colors.green.shade100
                                                    : Colors.red.shade100,
                                                borderRadius:
                                                BorderRadius.circular(8),
                                              ),
                                              child: Text(
                                                isOpen ? 'OPEN' : 'CLOSED',
                                                style: TextStyle(
                                                  color: isOpen
                                                      ? Colors.green.shade800
                                                      : Colors.red.shade800,
                                                  fontWeight: FontWeight.bold,
                                                  fontSize: 11,
                                                ),
                                              ),
                                            ),
                                            const SizedBox(width: 6),
                                            Container(
                                              padding:
                                              const EdgeInsets.symmetric(
                                                horizontal: 10,
                                                vertical: 4,
                                              ),
                                              decoration: BoxDecoration(
                                                color: AppColors.vibrantOrange
                                                    .withValues(alpha: 0.15),
                                                borderRadius:
                                                BorderRadius.circular(8),
                                              ),
                                              child: Text(
                                                stall.priceRange,
                                                style: const TextStyle(
                                                  color: AppColors.burntOrange,
                                                  fontWeight: FontWeight.bold,
                                                  fontSize: 12,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 8),
                                        Row(
                                          children: [
                                            const Icon(
                                              Icons.star_rounded,
                                              size: 18,
                                              color: AppColors.amberGold,
                                            ),
                                            const SizedBox(width: 6),
                                            Expanded(
                                              child: Text(
                                                'Must Try: ${stall.specialty}',
                                                style: const TextStyle(
                                                  fontWeight: FontWeight.w600,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 6),
                                        Row(
                                          children: [
                                            const Icon(
                                              Icons.location_on_outlined,
                                              size: 18,
                                              color: AppColors.vibrantOrange,
                                            ),
                                            const SizedBox(width: 6),
                                            Expanded(
                                              child: Text(
                                                stall.location,
                                                style: const TextStyle(
                                                    color: Colors.black87),
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 6),
                                        Row(
                                          children: [
                                            const Icon(
                                              Icons.access_time,
                                              size: 18,
                                              color: Colors.grey,
                                            ),
                                            const SizedBox(width: 6),
                                            Text(
                                              stall.operatingHours,
                                              style: const TextStyle(
                                                color: Colors.black54,
                                                fontSize: 13,
                                              ),
                                            ),
                                          ],
                                        ),
                                        const Divider(height: 20),
                                        Row(
                                          mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                          children: [
                                            Text(
                                              '${stall.supportCount} community supporters',
                                              style: const TextStyle(
                                                fontSize: 12,
                                                fontWeight: FontWeight.w600,
                                                color: Colors.black54,
                                              ),
                                            ),
                                            Builder(
                                              builder: (context) {
                                                final isSupported =
                                                    currentUid != null &&
                                                        stall.supportedBy
                                                            .contains(
                                                            currentUid);

                                                return ElevatedButton.icon(
                                                  onPressed: () async {
                                                    if (currentUid == null) {
                                                      return;
                                                    }
                                                    final nowSupported =
                                                    await provider
                                                        .toggleSupportStall(
                                                      stall.id,
                                                      currentUid,
                                                    );
                                                    if (!context.mounted) {
                                                      return;
                                                    }
                                                    ScaffoldMessenger.of(
                                                        context)
                                                        .showSnackBar(
                                                      SnackBar(
                                                        content: Text(
                                                          nowSupported
                                                              ? 'You supported ${stall.name}!'
                                                              : 'Support for ${stall.name} removed.',
                                                        ),
                                                        backgroundColor:
                                                        nowSupported
                                                            ? Colors.green
                                                            .shade700
                                                            : AppColors
                                                            .burntOrange,
                                                        duration:
                                                        const Duration(
                                                            seconds: 1),
                                                      ),
                                                    );
                                                  },
                                                  icon: Icon(
                                                    isSupported
                                                        ? Icons
                                                        .check_circle_rounded
                                                        : Icons
                                                        .thumb_up_alt_rounded,
                                                    size: 16,
                                                  ),
                                                  label: Text(
                                                    isSupported
                                                        ? 'Supported'
                                                        : 'Support Stall',
                                                  ),
                                                  style:
                                                  ElevatedButton.styleFrom(
                                                    backgroundColor: isSupported
                                                        ? Colors.green.shade700
                                                        : AppColors
                                                        .vibrantOrange,
                                                    foregroundColor:
                                                    Colors.white,
                                                    padding: const EdgeInsets
                                                        .symmetric(
                                                      horizontal: 14,
                                                      vertical: 8,
                                                    ),
                                                    shape:
                                                    RoundedRectangleBorder(
                                                      borderRadius:
                                                      BorderRadius.circular(
                                                          10),
                                                    ),
                                                  ),
                                                );
                                              },
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      );
                    },
                  ),
                );
              },
            ),
          ),
        ],
      ),
      floatingActionButton: _userRole == 'vendor'
          ? FloatingActionButton.extended(
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => VendorDashboardScreen(
                      vendorName: _userName,
                    ),
                  ),
                );
              },
              backgroundColor: AppColors.burntOrange,
              foregroundColor: Colors.white,
              icon: const Icon(Icons.dashboard_rounded),
              label: const Text(
                'Vendor Dashboard',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
            )
          : null,
    );
  }
}