import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/burger_stall.dart';

class StallProvider extends ChangeNotifier {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  List<BurgerStall> _stalls = [];
  String _searchQuery = '';
  bool _isLoading = false;

  List<BurgerStall> get stalls {
    if (_searchQuery.isEmpty) return _stalls;
    return _stalls.where((stall) {
      final query = _searchQuery.toLowerCase();
      return stall.name.toLowerCase().contains(query) ||
          stall.location.toLowerCase().contains(query) ||
          stall.specialty.toLowerCase().contains(query);
    }).toList();
  }

  bool get isLoading => _isLoading;

  void setSearchQuery(String query) {
    _searchQuery = query;
    notifyListeners();
  }

  Future<void> fetchStalls() async {
    _isLoading = true;
    notifyListeners();

    try {
      final snapshot = await _firestore
          .collection('stalls')
          .orderBy('createdAt', descending: true)
          .get();

      _stalls = snapshot.docs
          .map((doc) => BurgerStall.fromFirestore(doc))
          .toList();
    } catch (e) {
      debugPrint('Error loading stalls list: $e');
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> updateStall(BurgerStall stall) async {
    await _firestore.collection('stalls').doc(stall.id).update({
      'name': stall.name,
      'location': stall.location,
      'specialty': stall.specialty,
      'priceRange': stall.priceRange,
      'operatingHours': stall.operatingHours,
      'latitude': stall.latitude,
      'longitude': stall.longitude,
      'imageBase64': stall.imageBase64,
    });
    await fetchStalls();
  }

  Future<void> addStall(BurgerStall stall) async {
    await _firestore.collection('stalls').add(stall.toMap());
    await fetchStalls();
  }

  Future<void> deleteStall(String stallId) async {
    await _firestore.collection('stalls').doc(stallId).delete();
    await fetchStalls();
  }

  Future<bool> toggleSupportStall(String stallId, String userId) async {
    final docRef = _firestore.collection('stalls').doc(stallId);
    final doc = await docRef.get();
    if (!doc.exists) return false;

    final data = doc.data() as Map<String, dynamic>;
    final supportedBy = List<String>.from(data['supportedBy'] ?? []);
    final alreadySupported = supportedBy.contains(userId);

    if (alreadySupported) {
      supportedBy.remove(userId);
    } else {
      supportedBy.add(userId);
    }

    await docRef.update({
      'supportedBy': supportedBy,
      'supportCount': supportedBy.length,
    });

    await fetchStalls();
    return !alreadySupported; // pulangkan true jika baru disokong, false jika dibatalkan
  }

  Future<void> toggleStallStatus(String stallId, bool currentStatus) async {
    await _firestore.collection('stalls').doc(stallId).update({
      'isOpen': !currentStatus,
    });
    await fetchStalls();
  }

  Future<void> addReview({
    required String stallId,
    required String userId,
    required String userName,
    required String comment,
    required int rating,
  }) async {
    await _firestore
        .collection('stalls')
        .doc(stallId)
        .collection('reviews')
        .add({
      'userId': userId,
      'userName': userName,
      'comment': comment,
      'rating': rating,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> deleteReview({
    required String stallId,
    required String reviewId,
  }) async {
    await _firestore
        .collection('stalls')
        .doc(stallId)
        .collection('reviews')
        .doc(reviewId)
        .delete();
  }

  Future<void> addMenuItem({
    required String stallId,
    required String name,
    required String price,
    required String description,
    String? imageBase64,
  }) async {
    await _firestore
        .collection('stalls')
        .doc(stallId)
        .collection('menu')
        .add({
      'name': name,
      'price': price,
      'description': description,
      'imageBase64': imageBase64,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> deleteMenuItem({
    required String stallId,
    required String menuId,
  }) async {
    await _firestore
        .collection('stalls')
        .doc(stallId)
        .collection('menu')
        .doc(menuId)
        .delete();
  }
}