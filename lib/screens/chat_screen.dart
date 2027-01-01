import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../theme/app_theme.dart';

class ChatScreen extends StatefulWidget {
  final String chatId;
  final String stallId;
  final String stallName;
  final String vendorId;
  final String customerId;
  final String customerName;

  const ChatScreen({
    super.key,
    required this.chatId,
    required this.stallId,
    required this.stallName,
    required this.vendorId,
    required this.customerId,
    required this.customerName,
  });

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final _messageController = TextEditingController();
  final _scrollController = ScrollController();

  Uint8List? _customerSelfieBytes;
  bool _isCustomerFaceVerified = false;
  bool _loadedCustomerProfile = false;
  bool _isUpdatingStatus = false;
  Timer? _hideCompletedTimer;

  @override
  void initState() {
    super.initState();
    _markChatAsRead();
    _loadCustomerVerification();
  }

  @override
  void dispose() {
    _hideCompletedTimer?.cancel();
    _messageController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _markChatAsRead() async {
    final currentUid = FirebaseAuth.instance.currentUser?.uid;
    if (currentUid == null) return;

    try {
      final docRef =
      FirebaseFirestore.instance.collection('chats').doc(widget.chatId);
      final snap = await docRef.get();
      if (snap.exists) {
        final data = snap.data();
        if (data != null &&
            data['hasUnread'] == true &&
            data['lastSenderId'] != currentUid) {
          await docRef.update({'hasUnread': false});
        }
      }
    } catch (e) {
      debugPrint('Error updating read status: $e');
    }
  }

  Future<void> _loadCustomerVerification() async {
    if (widget.customerId.isEmpty) return;

    try {
      final doc = await FirebaseFirestore.instance
          .collection('users')
          .doc(widget.customerId)
          .get();

      if (doc.exists && mounted) {
        final data = doc.data();
        final selfieBase64 = data?['selfieBase64'] as String?;
        Uint8List? decoded;
        if (selfieBase64 != null && selfieBase64.isNotEmpty) {
          try {
            decoded = base64Decode(selfieBase64);
          } catch (_) {}
        }

        setState(() {
          _customerSelfieBytes = decoded;
          _isCustomerFaceVerified = data?['isFaceVerified'] == true;
          _loadedCustomerProfile = true;
        });
      }
    } catch (e) {
      debugPrint('Error loading buyer profile: $e');
    }
  }

  Future<void> _clearOrderStatus() async {
    try {
      await FirebaseFirestore.instance
          .collection('chats')
          .doc(widget.chatId)
          .update({'orderStatus': FieldValue.delete()});
    } catch (e) {
      debugPrint('Error clearing order status: $e');
    }
  }

  Future<void> _updateOrderStatus(String newStatus, String systemNote) async {
    final currentUser = FirebaseAuth.instance.currentUser;
    if (currentUser == null || _isUpdatingStatus) return;

    setState(() => _isUpdatingStatus = true);
    try {
      final chatRef =
      FirebaseFirestore.instance.collection('chats').doc(widget.chatId);

      await chatRef.set({
        'orderStatus': newStatus,
        'lastMessage': systemNote,
        'lastSenderId': currentUser.uid,
        'hasUnread': true,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

      await chatRef.collection('messages').add({
        'senderId': currentUser.uid,
        'text': systemNote,
        'isSystemStatus': true,
        'createdAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to update status: $e'),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      if (mounted) setState(() => _isUpdatingStatus = false);
    }
  }

  Future<void> _sendMessage() async {
    final text = _messageController.text.trim();
    final currentUser = FirebaseAuth.instance.currentUser;
    if (text.isEmpty || currentUser == null) return;

    _messageController.clear();

    final chatRef =
    FirebaseFirestore.instance.collection('chats').doc(widget.chatId);

    await chatRef.set({
      'stallId': widget.stallId,
      'stallName': widget.stallName,
      'vendorId': widget.vendorId,
      'customerId': widget.customerId,
      'customerName': widget.customerName,
      'participants': [widget.vendorId, widget.customerId],
      'lastMessage': text,
      'lastSenderId': currentUser.uid,
      'hasUnread': true,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));

    await chatRef.collection('messages').add({
      'senderId': currentUser.uid,
      'text': text,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  void _showCustomerSelfieDialog() {
    if (_customerSelfieBytes == null) return;
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.verified_user_rounded,
                      color: Colors.green, size: 20),
                  const SizedBox(width: 6),
                  Text(
                    widget.customerName,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                      color: AppColors.burntOrange,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: Image.memory(
                  _customerSelfieBytes!,
                  height: 260,
                  width: 260,
                  fit: BoxFit.cover,
                ),
              ),
              const SizedBox(height: 10),
              const Text(
                'Registered buyer face verification selfie.',
                style: TextStyle(fontSize: 12, color: Colors.black54),
              ),
              const SizedBox(height: 8),
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Close'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildOrderTrackerBanner(bool isVendorViewing) {
    return StreamBuilder<DocumentSnapshot>(
      stream: FirebaseFirestore.instance
          .collection('chats')
          .doc(widget.chatId)
          .snapshots(),
      builder: (context, snapshot) {
        if (!snapshot.hasData || !snapshot.data!.exists) {
          return const SizedBox.shrink();
        }

        final data = snapshot.data!.data() as Map<String, dynamic>?;
        final status = data?['orderStatus'] as String?;

        // Sorokkan banner jika tiada tempahan aktif
        if (status == null || status.isEmpty) {
          _hideCompletedTimer?.cancel();
          return const SizedBox.shrink();
        }

        // Jika tempahan selesai, hilangkan banner biru secara automatik selepas 5 saat
        if (status == 'completed') {
          if (_hideCompletedTimer == null || !_hideCompletedTimer!.isActive) {
            _hideCompletedTimer = Timer(const Duration(seconds: 5), () {
              if (mounted) _clearOrderStatus();
            });
          }
        } else {
          _hideCompletedTimer?.cancel();
        }

        String title;
        String subtitle;
        IconData icon;
        Color badgeColor;
        Color bgColor;
        int currentStep;

        switch (status) {
          case 'cooking':
            title = 'Cooking Now';
            subtitle = 'The vendor is preparing your burger.';
            icon = Icons.outdoor_grill_rounded;
            badgeColor = Colors.orange.shade800;
            bgColor = Colors.orange.shade50;
            currentStep = 2;
            break;
          case 'ready':
            title = 'Ready for Pickup!';
            subtitle = 'Your order is ready. Please pick it up at the stall.';
            icon = Icons.takeout_dining_rounded;
            badgeColor = Colors.green.shade700;
            bgColor = Colors.green.shade50;
            currentStep = 3;
            break;
          case 'completed':
            title = 'Order Completed';
            subtitle = 'Thank you for supporting local vendors!';
            icon = Icons.check_circle_rounded;
            badgeColor = Colors.blueGrey.shade700;
            bgColor = Colors.blueGrey.shade50;
            currentStep = 4;
            break;
          case 'pending':
          default:
            title = 'Waiting for Vendor Confirmation';
            subtitle = 'Your order has been sent to the vendor.';
            icon = Icons.hourglass_top_rounded;
            badgeColor = AppColors.burntOrange;
            bgColor = Colors.amber.shade50;
            currentStep = 1;
            break;
        }

        return Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
          decoration: BoxDecoration(
            color: bgColor,
            border: Border(
              bottom: BorderSide(
                color: badgeColor.withValues(alpha: 0.35),
                width: 1.2,
              ),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(7),
                    decoration: BoxDecoration(
                      color: badgeColor,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(icon, color: Colors.white, size: 18),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: TextStyle(
                            fontWeight: FontWeight.w900,
                            fontSize: 14,
                            color: badgeColor,
                          ),
                        ),
                        Text(
                          subtitle,
                          style: const TextStyle(
                            fontSize: 12,
                            color: Colors.black87,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (status == 'completed')
                    IconButton(
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                      icon: Icon(
                        Icons.close_rounded,
                        color: badgeColor,
                        size: 20,
                      ),
                      tooltip: 'Close',
                      onPressed: () {
                        _hideCompletedTimer?.cancel();
                        _clearOrderStatus();
                      },
                    ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: List.generate(4, (index) {
                  final active = (index + 1) <= currentStep;
                  return Expanded(
                    child: Container(
                      height: 5,
                      margin: EdgeInsets.only(right: index < 3 ? 5 : 0),
                      decoration: BoxDecoration(
                        color: active ? badgeColor : Colors.black12,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                  );
                }),
              ),
              if (isVendorViewing && status != 'completed') ...[
                const SizedBox(height: 10),
                Row(
                  children: [
                    if (status == 'pending')
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: _isUpdatingStatus
                              ? null
                              : () => _updateOrderStatus(
                            'cooking',
                            '👨‍🍳 [ORDER STATUS] The vendor has accepted your order and is cooking your burger now!',
                          ),
                          icon: const Icon(Icons.outdoor_grill_rounded, size: 16),
                          label: const Text(
                            'Accept & Start Cooking',
                            style: TextStyle(
                                fontWeight: FontWeight.bold, fontSize: 12),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.orange.shade800,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                        ),
                      ),
                    if (status == 'cooking')
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: _isUpdatingStatus
                              ? null
                              : () => _updateOrderStatus(
                            'ready',
                            '🍔 [ORDER STATUS] Your burger is READY! Please pick it up at ${widget.stallName}.',
                          ),
                          icon: const Icon(Icons.notifications_active_rounded,
                              size: 16),
                          label: const Text(
                            'Mark Ready for Pickup',
                            style: TextStyle(
                                fontWeight: FontWeight.bold, fontSize: 12),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.green.shade700,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                        ),
                      ),
                    if (status == 'ready')
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: _isUpdatingStatus
                              ? null
                              : () => _updateOrderStatus(
                            'completed',
                            '✅ [ORDER STATUS] Order picked up & completed. Thank you!',
                          ),
                          icon: const Icon(Icons.check_circle_rounded, size: 16),
                          label: const Text(
                            'Mark Completed',
                            style: TextStyle(
                                fontWeight: FontWeight.bold, fontSize: 12),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.burntOrange,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final currentUid = FirebaseAuth.instance.currentUser?.uid;
    final isVendorViewing = currentUid == widget.vendorId;

    return Scaffold(
      backgroundColor: AppColors.warmCream,
      appBar: AppBar(
        backgroundColor: AppColors.burntOrange,
        foregroundColor: Colors.white,
        titleSpacing: 0,
        title: Row(
          children: [
            if (isVendorViewing) ...[
              GestureDetector(
                onTap: _customerSelfieBytes != null
                    ? _showCustomerSelfieDialog
                    : null,
                child: CircleAvatar(
                  radius: 19,
                  backgroundColor: Colors.white24,
                  backgroundImage: _customerSelfieBytes != null
                      ? MemoryImage(_customerSelfieBytes!)
                      : null,
                  child: _customerSelfieBytes == null
                      ? const Icon(Icons.person, color: Colors.white, size: 20)
                      : null,
                ),
              ),
              const SizedBox(width: 10),
            ],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    isVendorViewing ? widget.customerName : widget.stallName,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (isVendorViewing && _loadedCustomerProfile)
                    Row(
                      children: [
                        Icon(
                          _isCustomerFaceVerified
                              ? Icons.verified_rounded
                              : Icons.info_outline_rounded,
                          size: 13,
                          color: _isCustomerFaceVerified
                              ? AppColors.brightYellow
                              : Colors.white70,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          _isCustomerFaceVerified
                              ? 'Verified Buyer • Tap photo to enlarge'
                              : widget.stallName,
                          style: const TextStyle(
                            fontSize: 11,
                            color: AppColors.brightYellow,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    )
                  else
                    Text(
                      widget.stallName,
                      style: const TextStyle(
                        fontSize: 11,
                        color: Colors.white70,
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
      body: Column(
        children: [
          if (isVendorViewing && _loadedCustomerProfile && _isCustomerFaceVerified)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              color: Colors.green.shade50,
              child: Row(
                children: [
                  Icon(Icons.verified_user_rounded,
                      color: Colors.green.shade700, size: 18),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'This buyer account has been verified with a face selfie.',
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.green.shade900,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  if (_customerSelfieBytes != null)
                    GestureDetector(
                      onTap: _showCustomerSelfieDialog,
                      child: Text(
                        'View Photo',
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.green.shade800,
                          fontWeight: FontWeight.bold,
                          decoration: TextDecoration.underline,
                        ),
                      ),
                    ),
                ],
              ),
            ),

          _buildOrderTrackerBanner(isVendorViewing),

          Expanded(
            child: StreamBuilder<QuerySnapshot>(
              stream: FirebaseFirestore.instance
                  .collection('chats')
                  .doc(widget.chatId)
                  .collection('messages')
                  .orderBy('createdAt', descending: true)
                  .snapshots(),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(
                    child: CircularProgressIndicator(
                      color: AppColors.vibrantOrange,
                    ),
                  );
                }

                final docs = snapshot.data?.docs ?? [];
                if (docs.isEmpty) {
                  return const Center(
                    child: Text(
                      'Start your order conversation here!',
                      style: TextStyle(color: Colors.black54),
                    ),
                  );
                }

                return ListView.builder(
                  controller: _scrollController,
                  reverse: true,
                  padding: const EdgeInsets.all(16),
                  itemCount: docs.length,
                  itemBuilder: (context, index) {
                    final data = docs[index].data() as Map<String, dynamic>;
                    final isMe = data['senderId'] == currentUid;
                    final text = data['text'] ?? '';
                    final isSystemStatus = data['isSystemStatus'] == true;

                    if (isSystemStatus) {
                      return Center(
                        child: Container(
                          margin: const EdgeInsets.only(bottom: 10),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.amber.shade100,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: AppColors.burntOrange.withValues(alpha: 0.3),
                            ),
                          ),
                          child: Text(
                            text,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: AppColors.burntOrange,
                            ),
                          ),
                        ),
                      );
                    }

                    return Align(
                      alignment:
                      isMe ? Alignment.centerRight : Alignment.centerLeft,
                      child: Container(
                        margin: const EdgeInsets.only(bottom: 10),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        constraints: BoxConstraints(
                          maxWidth: MediaQuery.of(context).size.width * 0.78,
                        ),
                        decoration: BoxDecoration(
                          color: isMe ? AppColors.burntOrange : Colors.white,
                          borderRadius: BorderRadius.only(
                            topLeft: const Radius.circular(16),
                            topRight: const Radius.circular(16),
                            bottomLeft: Radius.circular(isMe ? 16 : 4),
                            bottomRight: Radius.circular(isMe ? 4 : 16),
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.05),
                              blurRadius: 4,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: Text(
                          text,
                          style: TextStyle(
                            color: isMe ? Colors.white : Colors.black87,
                            fontSize: 14,
                            height: 1.4,
                          ),
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),

          Container(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 16),
            decoration: BoxDecoration(
              color: Colors.white,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.06),
                  blurRadius: 6,
                  offset: const Offset(0, -2),
                ),
              ],
            ),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _messageController,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: InputDecoration(
                      hintText: 'Write a message...',
                      filled: true,
                      fillColor: AppColors.warmCream,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 10,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(24),
                        borderSide: BorderSide.none,
                      ),
                    ),
                    onSubmitted: (_) => _sendMessage(),
                  ),
                ),
                const SizedBox(width: 8),
                CircleAvatar(
                  backgroundColor: AppColors.vibrantOrange,
                  radius: 23,
                  child: IconButton(
                    icon: const Icon(Icons.send_rounded, color: Colors.white),
                    onPressed: _sendMessage,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}