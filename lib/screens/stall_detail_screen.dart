import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:provider/provider.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:image_picker/image_picker.dart';
import '../models/burger_stall.dart';
import '../providers/stall_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/floating_bottom_nav.dart';
import 'add_stall_screen.dart';
import 'chat_screen.dart';

class StallDetailScreen extends StatefulWidget {
  final BurgerStall stall;
  final String currentUserName;

  const StallDetailScreen({
    super.key,
    required this.stall,
    required this.currentUserName,
  });

  @override
  State<StallDetailScreen> createState() => _StallDetailScreenState();
}

class _StallDetailScreenState extends State<StallDetailScreen> {
  final _commentController = TextEditingController();
  final _orderRequestController = TextEditingController();
  int _selectedRating = 5;
  bool _isSubmittingReview = false;
  bool _isSendingOrder = false;
  late BurgerStall _stall;
  late bool _isOpen;

  Uint8List? _decodedStallImage;
  final Map<String, Uint8List> _decodedMenuImages = {};
  final Map<String, int> _cartQuantities = {};
  final Map<String, Map<String, dynamic>> _menuItemsCache = {};

  final List<String> _quickRequests = [
    'No veggies',
    'Extra sauce',
    'Less spicy',
    'Pack separately',
  ];

  @override
  void initState() {
    super.initState();
    _stall = widget.stall;
    _isOpen = _stall.isOpen;
    _decodeStallImage();
  }

  void _decodeStallImage() {
    if (_stall.imageBase64 != null && _stall.imageBase64!.isNotEmpty) {
      try {
        _decodedStallImage = base64Decode(_stall.imageBase64!);
      } catch (e) {
        debugPrint('Error decoding stall image: $e');
      }
    } else {
      _decodedStallImage = null;
    }
  }

  Uint8List? _getMenuImageBytes(String menuId, String? base64Str) {
    if (base64Str == null || base64Str.isEmpty) return null;
    if (_decodedMenuImages.containsKey(menuId)) {
      return _decodedMenuImages[menuId];
    }
    try {
      final bytes = base64Decode(base64Str);
      _decodedMenuImages[menuId] = bytes;
      return bytes;
    } catch (e) {
      return null;
    }
  }

  @override
  void dispose() {
    _commentController.dispose();
    _orderRequestController.dispose();
    super.dispose();
  }

  double _parsePrice(String rawPrice) {
    final cleaned = rawPrice.replaceAll(RegExp(r'[^0-9.]'), '');
    return double.tryParse(cleaned) ?? 0.0;
  }

  int get _totalItemsInCart {
    int total = 0;
    for (final qty in _cartQuantities.values) {
      total += qty;
    }
    return total;
  }

  double get _totalEstimatedPrice {
    double total = 0.0;
    _cartQuantities.forEach((menuId, qty) {
      if (qty > 0 && _menuItemsCache.containsKey(menuId)) {
        final priceStr = _menuItemsCache[menuId]!['price']?.toString() ?? '0';
        total += _parsePrice(priceStr) * qty;
      }
    });
    return total;
  }

  void _appendQuickRequest(String tag) {
    final current = _orderRequestController.text.trim();
    if (current.isEmpty) {
      _orderRequestController.text = tag;
    } else if (!current.toLowerCase().contains(tag.toLowerCase())) {
      _orderRequestController.text = '$current, $tag';
    }
    _orderRequestController.selection = TextSelection.fromPosition(
      TextPosition(offset: _orderRequestController.text.length),
    );
  }

  Future<void> _sendOrderToSeller(String currentUid, bool liveIsOpen) async {
    if (!liveIsOpen) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content:
          Text('Sorry, this stall is currently CLOSED and not accepting orders.'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    if (_totalItemsInCart == 0) return;

    setState(() => _isSendingOrder = true);

    try {
      final buffer = StringBuffer();
      buffer.writeln('🍔 *NEW ORDER*');
      buffer.writeln('Customer: ${widget.currentUserName}');
      buffer.writeln('------------------------');

      _cartQuantities.forEach((menuId, qty) {
        if (qty > 0 && _menuItemsCache.containsKey(menuId)) {
          final item = _menuItemsCache[menuId]!;
          final name = item['name'] ?? 'Burger';
          final price = item['price'] ?? '';
          buffer.writeln('• ${qty}x $name ($price)');
        }
      });

      buffer.writeln('------------------------');

      final specialRequest = _orderRequestController.text.trim();
      if (specialRequest.isNotEmpty) {
        buffer.writeln('📝 Special Request: $specialRequest');
      }

      if (_totalEstimatedPrice > 0) {
        buffer.writeln(
            'Estimated Total: RM ${_totalEstimatedPrice.toStringAsFixed(2)}');
      }
      buffer.write('Can you prepare this order?');

      final orderText = buffer.toString();
      final chatId = '${_stall.id}_$currentUid';
      final chatDocRef =
      FirebaseFirestore.instance.collection('chats').doc(chatId);

      await chatDocRef.set({
        'stallId': _stall.id,
        'stallName': _stall.name,
        'vendorId': _stall.vendorId,
        'customerId': currentUid,
        'customerName': widget.currentUserName,
        'participants': [_stall.vendorId, currentUid],
        'lastMessage': orderText,
        'lastSenderId': currentUid,
        'hasUnread': true,
        'orderStatus': 'pending',
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

      await chatDocRef.collection('messages').add({
        'senderId': currentUid,
        'text': orderText,
        'createdAt': FieldValue.serverTimestamp(),
      });

      setState(() {
        _cartQuantities.clear();
        _orderRequestController.clear();
      });

      if (!mounted) return;
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => ChatScreen(
            chatId: chatId,
            stallId: _stall.id,
            stallName: _stall.name,
            vendorId: _stall.vendorId,
            customerId: currentUid,
            customerName: widget.currentUserName,
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to send order: $e'),
          backgroundColor: AppColors.burntOrange,
        ),
      );
    } finally {
      if (mounted) setState(() => _isSendingOrder = false);
    }
  }

  Future<void> _openDirections() async {
    final lat = _stall.latitude;
    final lng = _stall.longitude;
    final uri = Uri.parse(
      'https://www.google.com/maps/search/?api=1&query=$lat,$lng',
    );

    if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Unable to open maps app.'),
          backgroundColor: AppColors.burntOrange,
        ),
      );
    }
  }

  Future<void> _confirmDeleteMenuItem(String menuId, String menuName) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Menu Item?'),
        content: Text(
          'Are you sure you want to delete "$menuName" from the menu?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red.shade700,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirm != true || !mounted) return;

    await Provider.of<StallProvider>(
      context,
      listen: false,
    ).deleteMenuItem(
      stallId: _stall.id,
      menuId: menuId,
    );

    _decodedMenuImages.remove(menuId);
    _menuItemsCache.remove(menuId);

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Item "$menuName" has been deleted.'),
        backgroundColor: AppColors.burntOrange,
      ),
    );
  }

  Future<void> _confirmDeleteReview(String reviewId) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Review?'),
        content: const Text('Are you sure you want to delete your review?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red.shade700,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirm != true || !mounted) return;

    try {
      await Provider.of<StallProvider>(context, listen: false).deleteReview(
        stallId: _stall.id,
        reviewId: reviewId,
      );

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Your review has been deleted.'),
          backgroundColor: AppColors.burntOrange,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to delete review: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  void _showAddMenuDialog() {
    final nameCtrl = TextEditingController();
    final priceCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    String? menuImageBase64;
    Uint8List? previewBytes;
    bool isSavingMenu = false;
    final picker = ImagePicker();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.warmCream,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            Future<void> pickMenuPhoto() async {
              final XFile? picked = await picker.pickImage(
                source: ImageSource.gallery,
                maxWidth: 600,
                maxHeight: 600,
                imageQuality: 65,
              );
              if (picked == null) return;
              final bytes = await picked.readAsBytes();
              setModalState(() {
                previewBytes = bytes;
                menuImageBase64 = base64Encode(bytes);
              });
            }

            return Padding(
              padding: EdgeInsets.fromLTRB(
                20,
                20,
                20,
                MediaQuery.of(ctx).viewInsets.bottom + 24,
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      'Add New Menu Item',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w900,
                        color: AppColors.burntOrange,
                      ),
                    ),
                    const SizedBox(height: 14),
                    GestureDetector(
                      onTap: pickMenuPhoto,
                      child: Container(
                        height: 160,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: AppColors.burntOrange,
                            width: 1.5,
                          ),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: previewBytes != null
                            ? Image.memory(
                          previewBytes!,
                          fit: BoxFit.cover,
                          gaplessPlayback: true,
                        )
                            : const Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.add_a_photo_rounded,
                              size: 38,
                              color: AppColors.vibrantOrange,
                            ),
                            SizedBox(height: 6),
                            Text(
                              'Tap to choose burger photo',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                color: AppColors.burntOrange,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: nameCtrl,
                      decoration: InputDecoration(
                        labelText: 'Burger / Menu Name',
                        hintText: 'e.g., Special Cheese Beef Burger',
                        filled: true,
                        fillColor: Colors.white,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: priceCtrl,
                      decoration: InputDecoration(
                        labelText: 'Price',
                        hintText: 'e.g., RM 6.50',
                        filled: true,
                        fillColor: Colors.white,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: descCtrl,
                      decoration: InputDecoration(
                        labelText: 'Short Description (Optional)',
                        hintText:
                        'e.g., Oblong patty with black pepper sauce & cheese',
                        filled: true,
                        fillColor: Colors.white,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                    const SizedBox(height: 18),
                    SizedBox(
                      height: 50,
                      child: ElevatedButton(
                        onPressed: isSavingMenu
                            ? null
                            : () async {
                          if (nameCtrl.text.trim().isEmpty ||
                              priceCtrl.text.trim().isEmpty) {
                            return;
                          }
                          setModalState(() => isSavingMenu = true);
                          await Provider.of<StallProvider>(
                            context,
                            listen: false,
                          ).addMenuItem(
                            stallId: _stall.id,
                            name: nameCtrl.text.trim(),
                            price: priceCtrl.text.trim(),
                            description: descCtrl.text.trim(),
                            imageBase64: menuImageBase64,
                          );
                          if (!ctx.mounted) return;
                          Navigator.pop(ctx);
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content:
                              Text('Menu item added successfully!'),
                              backgroundColor: Colors.green,
                            ),
                          );
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.vibrantOrange,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: isSavingMenu
                            ? const CircularProgressIndicator(
                            color: Colors.white)
                            : const Text(
                          'SAVE MENU ITEM',
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _submitReview() async {
    final currentUid = FirebaseAuth.instance.currentUser?.uid;
    if (currentUid == null) return;

    if (currentUid == _stall.vendorId) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Vendors cannot review their own stall.'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    if (_commentController.text.trim().isEmpty) return;

    setState(() => _isSubmittingReview = true);

    try {
      await Provider.of<StallProvider>(context, listen: false).addReview(
        stallId: _stall.id,
        userId: currentUid,
        userName: widget.currentUserName,
        comment: _commentController.text.trim(),
        rating: _selectedRating,
      );

      _commentController.clear();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Your review has been submitted! Thank you for supporting.'),
          backgroundColor: Colors.green,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to submit review: $e'),
          backgroundColor: AppColors.burntOrange,
        ),
      );
    } finally {
      if (mounted) setState(() => _isSubmittingReview = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final currentUid = FirebaseAuth.instance.currentUser?.uid;
    final isOwner = currentUid != null && currentUid == _stall.vendorId;
    final stallPoint = LatLng(_stall.latitude, _stall.longitude);

    return StreamBuilder<DocumentSnapshot>(
      stream: FirebaseFirestore.instance
          .collection('stalls')
          .doc(_stall.id)
          .snapshots(),
      builder: (context, stallSnapshot) {
        bool liveIsOpen = _isOpen;
        if (stallSnapshot.hasData && stallSnapshot.data!.exists) {
          final liveData =
          stallSnapshot.data!.data() as Map<String, dynamic>?;
          if (liveData != null && liveData.containsKey('isOpen')) {
            liveIsOpen = liveData['isOpen'] == true;
            _isOpen = liveIsOpen;
          }
        }

        return Scaffold(
          backgroundColor: AppColors.warmCream,
          extendBody: true,
          bottomNavigationBar: FloatingBottomNav(
            currentRoute: 'detail',
            currentUserName: widget.currentUserName,
          ),
          appBar: AppBar(
            backgroundColor: AppColors.burntOrange,
            foregroundColor: Colors.white,
            title: Text(
              _stall.name,
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            actions: [
              if (!isOwner && currentUid != null)
                IconButton(
                  icon: const Icon(Icons.chat_bubble_rounded),
                  tooltip: 'Chat with Vendor',
                  onPressed: () {
                    final chatId = '${_stall.id}_$currentUid';
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => ChatScreen(
                          chatId: chatId,
                          stallId: _stall.id,
                          stallName: _stall.name,
                          vendorId: _stall.vendorId,
                          customerId: currentUid,
                          customerName: widget.currentUserName,
                        ),
                      ),
                    );
                  },
                ),
              if (isOwner)
                IconButton(
                  icon: const Icon(Icons.edit_rounded),
                  tooltip: 'Edit Stall',
                  onPressed: () async {
                    final updated = await Navigator.push<BurgerStall>(
                      context,
                      MaterialPageRoute(
                        builder: (_) => AddStallScreen(existingStall: _stall),
                      ),
                    );
                    if (updated != null && mounted) {
                      setState(() {
                        _stall = updated;
                        _decodeStallImage();
                      });
                    }
                  },
                ),
            ],
          ),
          body: SingleChildScrollView(
            padding: const EdgeInsets.only(bottom: 100),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_decodedStallImage != null)
                  Stack(
                    children: [
                      SizedBox(
                        height: 300,
                        width: double.infinity,
                        child: ColorFiltered(
                          colorFilter: liveIsOpen
                              ? const ColorFilter.mode(
                            Colors.transparent,
                            BlendMode.multiply,
                          )
                              : ColorFilter.mode(
                            Colors.black.withValues(alpha: 0.45),
                            BlendMode.darken,
                          ),
                          child: Image.memory(
                            _decodedStallImage!,
                            fit: BoxFit.cover,
                            gaplessPlayback: true,
                          ),
                        ),
                      ),
                      if (!liveIsOpen)
                        Positioned.fill(
                          child: Center(
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 22,
                                vertical: 10,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.red.shade800,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: Colors.white,
                                  width: 2,
                                ),
                              ),
                              child: const Text(
                                'CLOSED',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w900,
                                  fontSize: 20,
                                  letterSpacing: 1.5,
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                Container(
                  padding: const EdgeInsets.all(24),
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
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: liveIsOpen
                                  ? Colors.green.shade700
                                  : Colors.red.shade800,
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  liveIsOpen
                                      ? Icons.check_circle_rounded
                                      : Icons.cancel_rounded,
                                  color: Colors.white,
                                  size: 14,
                                ),
                                const SizedBox(width: 5),
                                Text(
                                  liveIsOpen ? 'OPEN NOW' : 'CLOSED',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.25),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              _stall.priceRange,
                              style: const TextStyle(
                                color: AppColors.brightYellow,
                                fontWeight: FontWeight.bold,
                                fontSize: 13,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Text(
                        _stall.name,
                        style: const TextStyle(
                          fontSize: 26,
                          fontWeight: FontWeight.w900,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Must Try: ${_stall.specialty}',
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: AppColors.brightYellow,
                        ),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(20.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (isOwner) ...[
                        Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: AppColors.burntOrange,
                              width: 1.5,
                            ),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Stall Operating Status',
                                      style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        color: AppColors.burntOrange,
                                      ),
                                    ),
                                    Text(
                                      'Toggle status so customers know when the stall is open',
                                      style: TextStyle(
                                          fontSize: 12, color: Colors.black54),
                                    ),
                                  ],
                                ),
                              ),
                              Switch(
                                value: liveIsOpen,
                                activeColor: AppColors.vibrantOrange,
                                onChanged: (val) async {
                                  await Provider.of<StallProvider>(
                                    context,
                                    listen: false,
                                  ).toggleStallStatus(_stall.id, liveIsOpen);
                                  setState(() => _isOpen = val);
                                },
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 22),
                      ],

                      if (!isOwner && !liveIsOpen) ...[
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(14),
                          margin: const EdgeInsets.only(bottom: 18),
                          decoration: BoxDecoration(
                            color: Colors.red.shade50,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: Colors.red.shade400,
                              width: 1.5,
                            ),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                Icons.store_mall_directory_outlined,
                                color: Colors.red.shade800,
                                size: 28,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  'This stall is currently CLOSED. Menu ordering is unavailable at the moment.',
                                  style: TextStyle(
                                    color: Colors.red.shade900,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 13,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],

                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'Burger Menu',
                            style: TextStyle(
                              fontSize: 19,
                              fontWeight: FontWeight.w900,
                              color: AppColors.burntOrange,
                            ),
                          ),
                          if (isOwner)
                            ElevatedButton.icon(
                              onPressed: _showAddMenuDialog,
                              icon: const Icon(Icons.add_rounded, size: 18),
                              label: const Text('Add Menu'),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.burntOrange,
                                foregroundColor: Colors.white,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                              ),
                            ),
                        ],
                      ),
                      if (!isOwner)
                        Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text(
                            liveIsOpen
                                ? 'Select item quantities below and add a special request if needed.'
                                : 'Menu is shown for reference only while the stall is closed.',
                            style: const TextStyle(
                              fontSize: 12,
                              color: Colors.black54,
                            ),
                          ),
                        ),
                      const SizedBox(height: 10),
                      StreamBuilder<QuerySnapshot>(
                        stream: FirebaseFirestore.instance
                            .collection('stalls')
                            .doc(_stall.id)
                            .collection('menu')
                            .orderBy('createdAt', descending: false)
                            .snapshots(),
                        builder: (context, snapshot) {
                          if (!snapshot.hasData) {
                            return const Center(
                              child: CircularProgressIndicator(
                                color: AppColors.vibrantOrange,
                              ),
                            );
                          }

                          final menuDocs = snapshot.data!.docs;
                          if (menuDocs.isEmpty) {
                            return Card(
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: Padding(
                                padding: const EdgeInsets.all(16),
                                child: Text(
                                  isOwner
                                      ? 'No menu items added yet. Tap "+ Add Menu" to upload photos and prices!'
                                      : 'The vendor has not listed detailed menu items yet.',
                                  style: const TextStyle(color: Colors.black54),
                                ),
                              ),
                            );
                          }

                          return Column(
                            children: [
                              ListView.builder(
                                shrinkWrap: true,
                                physics: const NeverScrollableScrollPhysics(),
                                itemCount: menuDocs.length,
                                itemBuilder: (context, index) {
                                  final doc = menuDocs[index];
                                  final item =
                                  doc.data() as Map<String, dynamic>;
                                  _menuItemsCache[doc.id] = item;
                                  final imgBytes = _getMenuImageBytes(
                                    doc.id,
                                    item['imageBase64'] as String?,
                                  );
                                  final qty = liveIsOpen
                                      ? (_cartQuantities[doc.id] ?? 0)
                                      : 0;

                                  return Card(
                                    margin: const EdgeInsets.only(bottom: 12),
                                    clipBehavior: Clip.antiAlias,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(14),
                                      side: BorderSide(
                                        color: qty > 0
                                            ? AppColors.vibrantOrange
                                            : AppColors.amberGold
                                            .withValues(alpha: 0.5),
                                        width: qty > 0 ? 2 : 1,
                                      ),
                                    ),
                                    child: Row(
                                      children: [
                                        if (imgBytes != null)
                                          SizedBox(
                                            width: 105,
                                            height: 110,
                                            child: Image.memory(
                                              imgBytes,
                                              fit: BoxFit.cover,
                                              gaplessPlayback: true,
                                            ),
                                          )
                                        else
                                          Container(
                                            width: 105,
                                            height: 110,
                                            color: AppColors.vibrantOrange
                                                .withValues(alpha: 0.15),
                                            child: const Icon(
                                              Icons.lunch_dining_rounded,
                                              size: 40,
                                              color: AppColors.burntOrange,
                                            ),
                                          ),
                                        Expanded(
                                          child: Padding(
                                            padding: const EdgeInsets.all(12),
                                            child: Column(
                                              crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  item['name'] ?? 'Burger',
                                                  style: const TextStyle(
                                                    fontSize: 16,
                                                    fontWeight: FontWeight.w900,
                                                    color:
                                                    AppColors.burntOrange,
                                                  ),
                                                ),
                                                const SizedBox(height: 4),
                                                Text(
                                                  item['price'] ?? '',
                                                  style: const TextStyle(
                                                    fontSize: 14,
                                                    fontWeight: FontWeight.bold,
                                                    color:
                                                    AppColors.vibrantOrange,
                                                  ),
                                                ),
                                                if ((item['description'] ?? '')
                                                    .toString()
                                                    .isNotEmpty) ...[
                                                  const SizedBox(height: 4),
                                                  Text(
                                                    item['description'],
                                                    maxLines: 2,
                                                    overflow:
                                                    TextOverflow.ellipsis,
                                                    style: const TextStyle(
                                                      fontSize: 12,
                                                      color: Colors.black54,
                                                    ),
                                                  ),
                                                ],
                                              ],
                                            ),
                                          ),
                                        ),
                                        if (isOwner)
                                          IconButton(
                                            icon: Icon(
                                              Icons.delete_outline,
                                              color: Colors.red.shade700,
                                            ),
                                            tooltip: 'Delete Menu Item',
                                            onPressed: () =>
                                                _confirmDeleteMenuItem(
                                                  doc.id,
                                                  item['name']?.toString() ??
                                                      'Menu',
                                                ),
                                          )
                                        else if (!liveIsOpen)
                                          Padding(
                                            padding: const EdgeInsets.only(
                                                right: 12),
                                            child: Container(
                                              padding:
                                              const EdgeInsets.symmetric(
                                                horizontal: 8,
                                                vertical: 4,
                                              ),
                                              decoration: BoxDecoration(
                                                color: Colors.grey.shade200,
                                                borderRadius:
                                                BorderRadius.circular(8),
                                              ),
                                              child: Text(
                                                'CLOSED',
                                                style: TextStyle(
                                                  fontSize: 11,
                                                  fontWeight: FontWeight.bold,
                                                  color: Colors.grey.shade600,
                                                ),
                                              ),
                                            ),
                                          )
                                        else
                                          Padding(
                                            padding:
                                            const EdgeInsets.only(right: 8),
                                            child: Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                if (qty > 0)
                                                  IconButton(
                                                    icon: const Icon(
                                                      Icons
                                                          .remove_circle_outline,
                                                      color:
                                                      AppColors.burntOrange,
                                                    ),
                                                    onPressed: () {
                                                      setState(() {
                                                        if (qty > 1) {
                                                          _cartQuantities[
                                                          doc.id] = qty - 1;
                                                        } else {
                                                          _cartQuantities
                                                              .remove(doc.id);
                                                        }
                                                      });
                                                    },
                                                  ),
                                                if (qty > 0)
                                                  Text(
                                                    '$qty',
                                                    style: const TextStyle(
                                                      fontWeight:
                                                      FontWeight.w900,
                                                      fontSize: 16,
                                                      color:
                                                      AppColors.burntOrange,
                                                    ),
                                                  ),
                                                IconButton(
                                                  icon: const Icon(
                                                    Icons.add_circle_rounded,
                                                    color:
                                                    AppColors.vibrantOrange,
                                                  ),
                                                  onPressed: () {
                                                    setState(() {
                                                      _cartQuantities[doc.id] =
                                                          qty + 1;
                                                    });
                                                  },
                                                ),
                                              ],
                                            ),
                                          ),
                                      ],
                                    ),
                                  );
                                },
                              ),
                              if (!isOwner &&
                                  !liveIsOpen &&
                                  currentUid != null) ...[
                                const SizedBox(height: 8),
                                SizedBox(
                                  width: double.infinity,
                                  height: 50,
                                  child: ElevatedButton.icon(
                                    onPressed: null,
                                    icon: const Icon(Icons.lock_clock_rounded),
                                    label: const Text(
                                      'STALL CLOSED — UNABLE TO ORDER',
                                      style: TextStyle(
                                          fontWeight: FontWeight.bold),
                                    ),
                                    style: ElevatedButton.styleFrom(
                                      disabledBackgroundColor:
                                      Colors.grey.shade300,
                                      disabledForegroundColor:
                                      Colors.grey.shade700,
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(14),
                                      ),
                                    ),
                                  ),
                                ),
                              ] else if (!isOwner &&
                                  liveIsOpen &&
                                  _totalItemsInCart > 0 &&
                                  currentUid != null) ...[
                                const SizedBox(height: 8),
                                Container(
                                  padding: const EdgeInsets.all(14),
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(16),
                                    border: Border.all(
                                      color: AppColors.vibrantOrange
                                          .withValues(alpha: 0.6),
                                      width: 1.5,
                                    ),
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                    CrossAxisAlignment.start,
                                    children: [
                                      const Row(
                                        children: [
                                          Icon(
                                            Icons.edit_note_rounded,
                                            color: AppColors.burntOrange,
                                            size: 20,
                                          ),
                                          SizedBox(width: 6),
                                          Text(
                                            'Special Request / Notes (Optional)',
                                            style: TextStyle(
                                              fontWeight: FontWeight.bold,
                                              fontSize: 13,
                                              color: AppColors.burntOrange,
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 8),
                                      Wrap(
                                        spacing: 6,
                                        runSpacing: 6,
                                        children: _quickRequests.map((tag) {
                                          return InkWell(
                                            onTap: () =>
                                                _appendQuickRequest(tag),
                                            borderRadius:
                                            BorderRadius.circular(20),
                                            child: Container(
                                              padding:
                                              const EdgeInsets.symmetric(
                                                horizontal: 10,
                                                vertical: 5,
                                              ),
                                              decoration: BoxDecoration(
                                                color: AppColors.vibrantOrange
                                                    .withValues(alpha: 0.12),
                                                borderRadius:
                                                BorderRadius.circular(20),
                                                border: Border.all(
                                                  color: AppColors.vibrantOrange
                                                      .withValues(alpha: 0.4),
                                                ),
                                              ),
                                              child: Text(
                                                '+ $tag',
                                                style: const TextStyle(
                                                  fontSize: 11,
                                                  fontWeight: FontWeight.w700,
                                                  color: AppColors.burntOrange,
                                                ),
                                              ),
                                            ),
                                          );
                                        }).toList(),
                                      ),
                                      const SizedBox(height: 10),
                                      TextField(
                                        controller: _orderRequestController,
                                        maxLines: 2,
                                        decoration: InputDecoration(
                                          hintText:
                                          'e.g., No veggies, extra black pepper sauce, crispy patty...',
                                          hintStyle:
                                          const TextStyle(fontSize: 12),
                                          filled: true,
                                          fillColor: AppColors.warmCream,
                                          contentPadding:
                                          const EdgeInsets.symmetric(
                                            horizontal: 12,
                                            vertical: 10,
                                          ),
                                          border: OutlineInputBorder(
                                            borderRadius:
                                            BorderRadius.circular(12),
                                            borderSide: BorderSide.none,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(height: 12),
                                      SizedBox(
                                        width: double.infinity,
                                        height: 50,
                                        child: ElevatedButton.icon(
                                          onPressed: _isSendingOrder
                                              ? null
                                              : () => _sendOrderToSeller(
                                              currentUid, liveIsOpen),
                                          icon: _isSendingOrder
                                              ? const SizedBox(
                                            width: 18,
                                            height: 18,
                                            child:
                                            CircularProgressIndicator(
                                              color: Colors.white,
                                              strokeWidth: 2,
                                            ),
                                          )
                                              : const Icon(Icons.send_rounded),
                                          label: Text(
                                            _totalEstimatedPrice > 0
                                                ? 'Send Order ($_totalItemsInCart items • RM ${_totalEstimatedPrice.toStringAsFixed(2)})'
                                                : 'Send Order ($_totalItemsInCart items)',
                                            style: const TextStyle(
                                                fontWeight: FontWeight.bold),
                                          ),
                                          style: ElevatedButton.styleFrom(
                                            backgroundColor:
                                            AppColors.burntOrange,
                                            foregroundColor: Colors.white,
                                            shape: RoundedRectangleBorder(
                                              borderRadius:
                                              BorderRadius.circular(14),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ],
                          );
                        },
                      ),

                      const SizedBox(height: 24),

                      const Text(
                        'Location & Operating Hours',
                        style: TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.w900,
                          color: AppColors.burntOrange,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Card(
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            SizedBox(
                              height: 180,
                              child: FlutterMap(
                                options: MapOptions(
                                  initialCenter: stallPoint,
                                  initialZoom: 15.5,
                                ),
                                children: [
                                  TileLayer(
                                    urlTemplate:
                                    'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                                    userAgentPackageName:
                                    'com.example.burger_hunting',
                                  ),
                                  MarkerLayer(
                                    markers: [
                                      Marker(
                                        point: stallPoint,
                                        width: 44,
                                        height: 44,
                                        child: const Icon(
                                          Icons.location_on_rounded,
                                          color: AppColors.burntOrange,
                                          size: 42,
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.all(14),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      const Icon(
                                        Icons.location_on_outlined,
                                        size: 18,
                                        color: AppColors.vibrantOrange,
                                      ),
                                      const SizedBox(width: 6),
                                      Expanded(child: Text(_stall.location)),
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
                                      Text(_stall.operatingHours),
                                    ],
                                  ),
                                  const SizedBox(height: 12),
                                  SizedBox(
                                    width: double.infinity,
                                    child: OutlinedButton.icon(
                                      onPressed: _openDirections,
                                      icon:
                                      const Icon(Icons.directions_rounded),
                                      label: const Text(
                                        'Open Directions in Google Maps',
                                        style: TextStyle(
                                            fontWeight: FontWeight.bold),
                                      ),
                                      style: OutlinedButton.styleFrom(
                                        foregroundColor: AppColors.burntOrange,
                                        side: const BorderSide(
                                            color: AppColors.burntOrange),
                                        shape: RoundedRectangleBorder(
                                          borderRadius:
                                          BorderRadius.circular(12),
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 24),

                      const Text(
                        'Community Reviews',
                        style: TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.w900,
                          color: AppColors.burntOrange,
                        ),
                      ),
                      const SizedBox(height: 10),

                      if (!isOwner) ...[
                        Card(
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(14),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Row(
                                  children: [
                                    const Text(
                                      'Rating:',
                                      style: TextStyle(
                                          fontWeight: FontWeight.bold),
                                    ),
                                    const SizedBox(width: 8),
                                    ...List.generate(5, (index) {
                                      final starValue = index + 1;
                                      return IconButton(
                                        padding: EdgeInsets.zero,
                                        constraints: const BoxConstraints(),
                                        icon: Icon(
                                          starValue <= _selectedRating
                                              ? Icons.star_rounded
                                              : Icons.star_border_rounded,
                                          color: AppColors.amberGold,
                                          size: 28,
                                        ),
                                        onPressed: () {
                                          setState(() =>
                                          _selectedRating = starValue);
                                        },
                                      );
                                    }),
                                  ],
                                ),
                                const SizedBox(height: 10),
                                TextField(
                                  controller: _commentController,
                                  maxLines: 2,
                                  decoration: InputDecoration(
                                    hintText:
                                    'Share your review about the burgers at this stall...',
                                    border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 10),
                                ElevatedButton(
                                  onPressed: _isSubmittingReview
                                      ? null
                                      : _submitReview,
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: AppColors.vibrantOrange,
                                    foregroundColor: Colors.white,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                  ),
                                  child: _isSubmittingReview
                                      ? const SizedBox(
                                    height: 18,
                                    width: 18,
                                    child: CircularProgressIndicator(
                                      color: Colors.white,
                                      strokeWidth: 2,
                                    ),
                                  )
                                      : const Text(
                                    'Submit Review',
                                    style: TextStyle(
                                        fontWeight: FontWeight.bold),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),
                      ],

                      StreamBuilder<QuerySnapshot>(
                        stream: FirebaseFirestore.instance
                            .collection('stalls')
                            .doc(_stall.id)
                            .collection('reviews')
                            .orderBy('createdAt', descending: true)
                            .snapshots(),
                        builder: (context, snapshot) {
                          final reviews = snapshot.data?.docs ?? [];
                          if (reviews.isEmpty) {
                            return const Text(
                              'No reviews yet.',
                              style: TextStyle(color: Colors.black54),
                            );
                          }

                          return ListView.builder(
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            itemCount: reviews.length,
                            itemBuilder: (context, index) {
                              final reviewDoc = reviews[index];
                              final r =
                              reviewDoc.data() as Map<String, dynamic>;
                              final rating = r['rating'] ?? 5;
                              final reviewUserId = r['userId'] as String?;

                              final isMyReview = currentUid != null &&
                                  (reviewUserId == currentUid ||
                                      (reviewUserId == null &&
                                          r['userName'] ==
                                              widget.currentUserName));

                              return Card(
                                margin: const EdgeInsets.only(bottom: 10),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                child: ListTile(
                                  title: Row(
                                    mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                    children: [
                                      Expanded(
                                        child: Text(
                                          r['userName'] ?? 'Burger Hunter',
                                          style: const TextStyle(
                                              fontWeight: FontWeight.bold),
                                        ),
                                      ),
                                      Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: List.generate(
                                          rating is int ? rating : 5,
                                              (_) => const Icon(
                                            Icons.star_rounded,
                                            size: 16,
                                            color: AppColors.amberGold,
                                          ),
                                        ),
                                      ),
                                      if (isMyReview) ...[
                                        const SizedBox(width: 6),
                                        IconButton(
                                          padding: EdgeInsets.zero,
                                          constraints: const BoxConstraints(),
                                          icon: Icon(
                                            Icons.delete_outline_rounded,
                                            size: 20,
                                            color: Colors.red.shade700,
                                          ),
                                          tooltip: 'Delete My Review',
                                          onPressed: () =>
                                              _confirmDeleteReview(
                                                  reviewDoc.id),
                                        ),
                                      ],
                                    ],
                                  ),
                                  subtitle: Padding(
                                    padding: const EdgeInsets.only(top: 4),
                                    child: Text(r['comment'] ?? ''),
                                  ),
                                ),
                              );
                            },
                          );
                        },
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
  }
}